local slides = FORMAT:match("revealjs") ~= nil
local word = FORMAT:match("docx") ~= nil
local html = slides or FORMAT:match("html") ~= nil
local str = pandoc.utils.stringify
local NBSP = "\u{a0}"

local function raw(text) return pandoc.RawBlock(html and "html" or "typst", text) end
local function inline(text) return pandoc.RawInline(html and "html" or "typst", text) end
local function esc(text) return (text:gsub("&", "&amp;"):gsub('"', "&quot;"):gsub("<", "&lt;")) end
local function join(...)
  local out = pandoc.Blocks({})
  for _, part in ipairs({ ... }) do
    if pandoc.utils.type(part) == "Blocks" then out:extend(part) else out:insert(part) end
  end
  return out
end

local deep

local count = { fig = 0, tab = 0, eq = 0 }
local names = { fig = "Figure", tab = "Table", eq = "Equation" }
local style = { fig = "fig", tab = "tbl" }
local known = {}

local function remember(id, entry)
  known[id] = entry
  local kind, rest = id:match("^(%a+)[:%-](.+)$")
  if not kind then return end
  if rest:match("^" .. kind .. "%-") or rest:match("^tbl%-") then known[rest] = entry end
  local short = rest:gsub("^fig%-", ""):gsub("^tbl%-", ""):gsub("^tab%-", ""):gsub("^eq%-", "")
  for _, k in ipairs(kind == "tab" and { "tab:", "tbl-", "tbl:" } or kind == "tbl" and { "tab:", "tbl:" } or { kind .. ":", kind .. "-" }) do
    known[k .. short] = known[k .. short] or entry
  end
end

local function number(kind, id)
  count[kind] = count[kind] + 1
  local entry = { kind = kind, no = tostring(count[kind]), id = id }
  if id ~= "" then remember(id, entry) end
  return entry.no
end

local function unmark(inlines)
  local first = inlines[1]
  if not first or first.t ~= "Str" then return nil end
  local id, rest = first.text:match("^%(\\?#([^ \t\r\n%)]+)%)(.*)$")
  if not id then return nil end
  if rest == "" then
    inlines:remove(1)
    if inlines[1] and inlines[1].t == "Space" then inlines:remove(1) end
  else
    inlines[1] = pandoc.Str(rest)
  end
  return id
end

local function has_number(inlines)
  local text = str(inlines)
  return text:match("^Fig[%a.]*[ \t\r\n]*%d") or text:match("^Table[ \t\r\n]*%d")
end

local captions = 0
local function side_in(content)
  local side
  pandoc.Blocks(content):walk({ Image = function(i) side = side or i.attributes["fig-align"] end })
  return ({ left = "left", center = "center", right = "right" })[side or ""]
end
local function float(kind, id, caption, body, numbered, align)
  align = align or kind == "fig" and side_in(body) or nil
  caption = caption and pandoc.Blocks(caption) or pandoc.Blocks({})
  local words = caption[1] and caption[1].content or pandoc.Inlines({})
  local mark = unmark(words)
  if mark then id, numbered = mark, true end
  if has_number(words) then numbered = false end
  local no = numbered and number(kind, id)
  if caption[1] then caption[1] = pandoc.Plain(words) end

  if word then
    if no then
      words:insert(1, pandoc.Str(names[kind] .. NBSP .. no .. ":"))
      words:insert(2, pandoc.Space())
    end
    local cap = #words > 0 and pandoc.Div({ pandoc.Plain(words) }, pandoc.Attr("", { "folio-caption" })) or pandoc.Blocks({})
    return pandoc.Blocks({ pandoc.Div(kind == "tab" and join(cap, body) or join(body, cap), pandoc.Attr(id, { "folio-float", "folio-" .. style[kind] }, align and { ["fig-align"] = align } or {})) })
  end
  if html then
    local class = "quarto-float-" .. style[kind]
    captions = captions + 1
    local cap_id = "folio-caption-" .. captions
    if no then
      words:insert(1, pandoc.Str(names[kind] .. NBSP .. no .. ":"))
      words:insert(2, pandoc.Space())
      caption[1] = pandoc.Plain(words)
    end
    local cap = #words > 0 and join(
      raw('<figcaption class="quarto-float-caption-' .. (kind == "tab" and "top" or "bottom") .. ' quarto-float-caption ' .. class .. '" id="' .. cap_id .. '">'),
      caption, raw("</figcaption>")) or pandoc.Blocks({})
    return join(
      raw('<div' .. (id ~= "" and ' id="' .. esc(id) .. '"' or "") .. ' class="quarto-float quarto-figure quarto-figure-' .. (align or "left") .. '">\n<figure class="quarto-float ' .. class .. ' figure">'),
      kind == "tab" and cap or pandoc.Blocks({}),
      raw('<div' .. (#words > 0 and ' aria-describedby="' .. cap_id .. '"' or "") .. '>'), body, raw("</div>"),
      kind == "fig" and cap or pandoc.Blocks({}),
      raw("</figure>\n</div>"))
  end
  local open, close = "#figure([", "]"
  if kind == "fig" then
    open = "#figure(block(width: 100%, align(" .. (align or "left") .. ")[" .. ((align or "left") ~= "left" and "#metadata((folio-side: " .. align .. "))" or "")
    close = "])"
  end
  return join(
    raw(open), body,
    raw(close .. ", caption: figure.caption(position: " .. (kind == "tab" and "top" or "bottom") .. ", ["), caption,
    raw(']), kind: "quarto-float-' .. style[kind] .. '", supplement: "' .. names[kind] .. '"' .. (no and "" or ", numbering: none") .. ")" .. (no and id ~= "" and " <" .. id .. ">" or "")))
end

local function other_table(d)
  local before, body, caption = pandoc.Blocks({}), pandoc.Blocks({}), nil
  for _, b in ipairs(d.content) do
    if b.t == "Div" and b.classes:includes("folio-caption") then caption = b.content
    elseif #body == 0 and b.t == "CodeBlock" then before:insert(b)
    else body:insert(b) end
  end
  return join(deep(before), #body > 0 and float("tab", d.identifier, caption, body, true) or pandoc.Blocks({}))
end

local function widget(d)
  local caption, body, inside = nil, pandoc.Blocks({}), false
  for _, b in ipairs(d.content) do
    if b.t == "RawBlock" and b.text:match('^<p class="caption"') then inside = true
    elseif inside and b.t == "RawBlock" and b.text:match("^</p>") then inside = false
    elseif inside then caption = { b }
    else body:insert(b) end
  end
  return caption and float("fig", "", caption, body, true)
end

local function plot(d)
  local caption, body = nil, pandoc.Blocks({})
  for _, b in ipairs(d.content) do
    if b.t == "Div" and b.classes:includes("folio-caption") then caption = b.content
    else body:insert(b.t == "Para" and pandoc.Plain(b.content) or b) end
  end
  return float("fig", d.identifier, caption, body, true, d.attributes.align)
end

local tabsets = 0
local function tabs(list, kind)
  if not html then
    local out = pandoc.Blocks({})
    if word then
      for _, tab in ipairs(list) do
        out:insert(pandoc.Div({ pandoc.Para(tab.title) }, pandoc.Attr("", {}, { ["custom-style"] = "Tab Title" })))
        out:extend(tab.content)
      end
      return out
    end
    for _, tab in ipairs(list) do
      out:insert(pandoc.Plain({ inline("#folio-tab["), pandoc.Span(tab.title), inline("]") }))
      out:extend(tab.content)
    end
    return out
  end
  tabsets = tabsets + 1
  if slides then
    local heads, out = pandoc.Inlines({}), pandoc.Blocks({})
    local first = 1
    for i, tab in ipairs(list) do if tab.active then first = i end end
    for i, tab in ipairs(list) do
      local id = "tabset-" .. tabsets .. "-" .. i
      heads:insert(inline('<li><a' .. (i == first and " data-tabby-default" or "") .. ' href="#' .. id .. '">'))
      heads:extend(tab.title)
      heads:insert(inline("</a></li>"))
      out:extend(join(raw('<div id="' .. id .. '">'), tab.content, raw("</div>")))
    end
    return join(raw('<div class="panel-tabset">\n<ul id="tabset-' .. tabsets .. '" class="panel-tabset-tabby">'), pandoc.Plain(heads),
      raw('</ul>\n<div class="tab-content">'), out, raw("</div>\n</div>"))
  end
  local on = 1
  for i, tab in ipairs(list) do if tab.active then on = i end end
  local heads, out = pandoc.Inlines({}), pandoc.Blocks({})
  for i, tab in ipairs(list) do
    local id, yes = "tabset-" .. tabsets .. "-" .. i, i == on
    heads:insert(inline(string.format(
      '<li class="nav-item" role="presentation"><a class="nav-link%s" id="%s-tab" data-bs-toggle="tab" data-bs-target="#%s" role="tab" aria-controls="%s" aria-selected="%s" href="#%s">',
      yes and " active" or "", id, id, id, yes and "true" or "false", id)))
    heads:extend(tab.title)
    heads:insert(inline("</a></li>"))
    out:extend(join(raw(string.format('<div id="%s" class="tab-pane%s" role="tabpanel" aria-labelledby="%s-tab">', id, yes and " active" or "", id)), tab.content, raw("</div>")))
  end
  return join(raw('<div class="panel-tabset">\n<ul class="nav nav-' .. kind .. '" role="tablist">'), pandoc.Plain(heads),
    raw('</ul>\n<div class="tab-content">'), out, raw("</div>\n</div>"))
end

local function split(blocks, level)
  local before, parts = pandoc.Blocks({}), {}
  for _, b in ipairs(blocks) do
    if b.t == "Header" and b.level == level then
      parts[#parts + 1] = { title = b.content, active = b.classes:includes("active"), content = pandoc.Blocks({}) }
    elseif #parts > 0 then parts[#parts].content:insert(b)
    else before:insert(b) end
  end
  return before, parts
end

local function find_tabsets(blocks)
  local out, i = pandoc.Blocks({}), 1
  while i <= #blocks do
    local b = blocks[i]
    out:insert(b)
    i = i + 1
    if b.t == "Header" and b.classes:includes("tabset") then
      local inside = pandoc.Blocks({})
      while blocks[i] and not (blocks[i].t == "Header" and blocks[i].level <= b.level) do
        inside:insert(blocks[i])
        i = i + 1
      end
      local before, parts = split(inside, b.level + 1)
      out:extend(before)
      if #parts > 0 then
        for _, p in ipairs(parts) do p.content = find_tabsets(p.content) end
        out:extend(tabs(parts, b.classes:includes("tabset-pills") and "pills" or "tabs"))
      end
    end
  end
  return out
end

local folded = 0
local callouts = {
  note = { "Note", "#0758E5" }, tip = { "Tip", "#00A047" }, warning = { "Warning", "#EB9113" },
  important = { "Important", "#CC1914" }, caution = { "Caution", "#FC5300" },
}
local function callout(d, kind)
  local title, body = nil, pandoc.Blocks(d.content)
  if d.attributes.title then title = pandoc.read(d.attributes.title, "markdown").blocks[1].content
  elseif body[1] and body[1].t == "Header" then title = body:remove(1).content end
  title = title or pandoc.Inlines({ pandoc.Str(callouts[kind][1]) })
  body = deep(body)
  if word then return pandoc.Div(join(pandoc.Plain(title), body), pandoc.Attr(d.identifier, { "folio-note" }, { kind = kind })) end
  if not html then
    return join(raw("#callout(title: ["), pandoc.Plain(title), raw('], icon: ' .. (d.attributes.icon == "false" and "none" or "[]") .. ', icon_color: rgb("' .. callouts[kind][2] .. '"), body: ['), body, raw("])"))
  end
  if slides then
    return join(
      raw('<div class="callout callout-' .. kind .. ' callout-titled callout-style-default"' .. (d.identifier ~= "" and ' id="' .. esc(d.identifier) .. '"' or "") .. '>\n<div class="callout-body">\n<div class="callout-title">\n<div class="callout-icon-container"><i class="callout-icon"></i></div>'),
      pandoc.Para({ pandoc.Strong(title) }), raw('</div>\n<div class="callout-content">'), body, raw("</div>\n</div>\n</div>"))
  end
  local fold, id = d.attributes.collapse, ""
  if fold then
    folded = folded + 1
    id = "callout-" .. folded
  end
  return join(
    raw('<div class="callout callout-style-default callout-' .. kind .. ' callout-titled"' .. (d.identifier ~= "" and ' id="' .. esc(d.identifier) .. '"' or "") .. '>\n<div class="callout-header d-flex align-content-center"' ..
      (fold and ' data-bs-toggle="collapse" data-bs-target=".' .. id .. '-contents" aria-controls="' .. id .. '" aria-expanded="' .. (fold == "false" and "true" or "false") .. '" aria-label="Toggle callout"' or "") ..
      '>\n<div class="callout-icon-container"><i class="callout-icon"></i></div>\n<div class="callout-title-container flex-fill">'),
    pandoc.Plain(title),
    raw("</div>" .. (fold and '<div class="callout-btn-toggle d-inline-block border-0 py-1 ps-1 pe-0 float-end"><i class="callout-toggle"></i></div>' or "") .. "\n</div>" ..
      (fold and '\n<div id="' .. id .. '" class="' .. id .. "-contents callout-collapse collapse" .. (fold == "false" and " show" or "") .. '">' or "") ..
      '\n<div class="callout-body-container callout-body">'),
    body, raw("</div>" .. (fold and "\n</div>" or "") .. "\n</div>"))
end

local function maths(m)
  local id = m.text:match("%(\\#(eq:[^ \t\r\n%)]+)%)")
  if not id then return nil end
  local no = number("eq", id)
  m.text = m.text:gsub("[ \t\r\n]*%(\\#eq:[^ \t\r\n%)]+%)", function() return html and " \\tag{" .. no .. "}" or word and " \\qquad(" .. no .. ")" or "" end)
  if html or word then return pandoc.Span({ m }, pandoc.Attr(id)) end
  return { inline('#math.equation(block: true, numbering: "(1)", ['), m, inline("])<" .. id .. ">") }
end
local function equation(r)
  local env, body = r.text:match("^[ \t\r\n]*\\begin{(%a+)%*?}(.*)\\end{%a+%*?}[ \t\r\n]*$")
  local inner = ({ equation = "%s", align = "\\begin{aligned}%s\\end{aligned}", gather = "\\begin{gathered}%s\\end{gathered}", multline = "%s" })[env or ""]
  if not inner then return nil end
  local label = body:match("%(\\#eq:[^ \t\r\n%)]+%)") or ""
  body = body:gsub("[ \t\r\n]*%(\\#eq:[^ \t\r\n%)]+%)", ""):gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", "")
  local math = pandoc.Math("DisplayMath", (inner:gsub("%%s", function() return body end)) .. (label ~= "" and " " .. label or ""))
  return maths(math) or math
end

local fold = "none"
local shape
deep = function(blocks) return pandoc.Blocks(blocks):walk(shape) end
local sources = pandoc.List({ "r", "python", "bash", "sql", "cpp", "stan", "julia", "js", "css", "foldable" })
local function image_only(p)
  for _, x in ipairs(p.content) do
    local pic = x.t == "Image" or x.t == "Link" and x.content[1] and x.content[1].t == "Image" or x.t == "RawInline" and x.text:match("^<!%-%-")
    if not pic and x.t ~= "SoftBreak" and x.t ~= "Space" then return false end
  end
  return #p.content > 0
end
shape = {
  traverse = "topdown",
  Blocks = function(blocks)
    local found = blocks:find_if(function(b) return b.t == "Header" and b.classes:includes("tabset") end)
    if found then return find_tabsets(blocks) end
  end,
  Div = function(d)
    if d.classes:includes("folio-figure") then return plot(d), false end
    if d.classes:includes("folio-table") then return other_table(d), false end
    if d.classes:includes("folio-side") then
      local side = d.attributes.align
      if html then return pandoc.Div(deep(d.content), pandoc.Attr("", {}, { style = "text-align: " .. side })), false end
      return deep(d.content:walk({ Image = function(i) i.attributes["fig-align"] = side return i end })), false
    end
    if d.classes:includes("figure") then
      local done = widget(d)
      if done then return done, false end
    end
    if d.classes:includes("panel-tabset") then
      local level = 7
      for _, b in ipairs(d.content) do if b.t == "Header" then level = math.min(level, b.level) end end
      local before, parts = split(d.content, level)
      if #parts > 0 then
        before = deep(before)
        for _, p in ipairs(parts) do p.content = deep(p.content) end
        return join(before, tabs(parts, "tabs")), false
      end
    end
    for _, class in ipairs(d.classes) do
      local kind = class:match("^callout%-(%a+)$")
      if kind and callouts[kind] then return callout(d, kind), false end
    end
  end,
  Figure = function(f)
    local id = f.identifier
    f.identifier = ""
    return float("fig", id, f.caption.long, f.content, id:match("^fig[:%-]") ~= nil), false
  end,
  Table = function(t)
    if html then
      for _, c in ipairs({ "caption-top", "table", "table-sm", "table-striped", "small" }) do t.classes:insert(c) end
    end
    local caption = pandoc.Blocks(t.caption.long)
    local id = t.identifier:match("^tbl[:%-]") and t.identifier or ""
    if id ~= "" then t.identifier = "" end
    if caption[1] then
      local last = caption[1].content[#caption[1].content]
      local label = last and last.t == "Str" and last.text:match("^{#(tbl%-[^ \t\r\n}]+)}$")
      if label then
        id = label
        caption[1].content:remove(#caption[1].content)
        while #caption[1].content > 0 and caption[1].content[#caption[1].content].t == "Space" do caption[1].content:remove(#caption[1].content) end
      end
    end
    local marked = id ~= "" or caption[1] and str(caption[1]):match("^%(\\?#")
    if #caption == 0 or (not html and not marked) then return t, false end
    t.caption.long = {}
    return float("tab", id, caption, pandoc.Blocks({ t }), id ~= ""), false
  end,
  Str = function(s)
    local kind, rest, tail = s.text:match("^%(\\?#(%a+):([^ \t\r\n%)]+)%)(.*)$")
    if not style[kind or ""] then return nil end
    local out = pandoc.Inlines({ pandoc.Span({}, pandoc.Attr(kind .. ":" .. rest)), pandoc.Str(names[kind] .. NBSP .. number(kind, kind .. ":" .. rest) .. ":") })
    if tail ~= "" then out:extend({ pandoc.Space(), pandoc.Str(tail) }) end
    return out
  end,
  RawBlock = function(r)
    if r.format == "tex" or r.format == "latex" then
      local math = equation(r)
      return math and pandoc.Para(math), false
    end
    if html and r.format == "html" and r.text:match('^[ \t\r\n]*<div [^>]*class="[^"]*html%-widget') then
      return pandoc.Div({ r }, pandoc.Attr("", { "cell-output-display" })), false
    end
    if not html or r.format ~= "html" or not r.text:find("(#", 1, true) and not r.text:find("(\\#", 1, true) then return nil end
    r.text = r.text:gsub("%(\\?#(%a+):([^ \t\r\n%)]+)%)[ \t\r\n]*", function(kind, rest)
      if style[kind] then return '<span id="' .. esc(kind .. ":" .. rest) .. '"></span>' .. names[kind] .. NBSP .. number(kind, kind .. ":" .. rest) .. ": " end
    end)
    return r
  end,
  Math = maths,
  RawInline = function(r)
    if r.format == "tex" or r.format == "latex" then return equation(r), false end
  end,
  CodeBlock = function(c)
    local source = c.classes:find_if(function(k) return sources:includes(k) end)
    if not html or slides or not source or c.classes:includes("fold-none") then return nil end
    local how = c.classes:includes("fold-show") and "show" or c.classes:includes("fold-hide") and "hide" or fold
    if how == "none" then return nil end
    return join(raw('<details class="code-fold"' .. (how == "show" and " open" or "") .. "><summary>Code</summary>"), c, raw("</details>")), false
  end,
  BlockQuote = function(b)
    if html then return join(raw('<blockquote class="blockquote">'), deep(b.content), raw("</blockquote>")), false end
  end,
  Para = function(p)
    local last = p.content[#p.content]
    local label = p.content[1] and p.content[1].t == "Math" and last.t == "Str" and last.text:match("^{#(eq%-[^ \t\r\n}]+)}$")
    if label then
      local math = p.content[1]
      math.text = math.text .. " (\\#eq:" .. label:sub(4) .. ")"
      return pandoc.Para(maths(math)), false
    end
    if html and image_only(p) then
      local side = side_in({ p })
      return pandoc.Div({ p }, pandoc.Attr("", { "folio-picture" }, side and { style = "text-align: " .. side } or {})), false
    end
  end,
}

local function number_sections(blocks, wanted)
  local top, last = 7, blocks[#blocks]
  if last and last.t == "Header" then last.classes:insert("unnumbered") end
  blocks:walk({ Header = function(h) top = math.min(top, h.level) end })
  local at = {}
  return blocks:walk({ Header = function(h)
    local entry = { kind = "sec", id = h.identifier, title = h.content }
    if wanted and not h.classes:includes("unnumbered") then
      local depth = h.level - top + 1
      for i = 1, depth do at[i] = at[i] or 0 end
      at[depth] = at[depth] + 1
      for i = depth + 1, #at do at[i] = nil end
      entry.no = table.concat(at, ".")
      if html then
        h.content:insert(1, pandoc.Span({ pandoc.Str(entry.no) }, pandoc.Attr("", { "header-section-number" })))
        h.content:insert(2, pandoc.Space())
      elseif word then
        entry.title = h.content:clone()
        h.content:insert(1, pandoc.Str(entry.no))
        h.content:insert(2, pandoc.Space())
      end
    end
    if h.identifier ~= "" then known[h.identifier] = known[h.identifier] or entry end
    return h
  end })
end

local function link(entry, words)
  return pandoc.Link(words, "#" .. entry.id, "", pandoc.Attr("", { "quarto-xref" }))
end
local function missing(id)
  io.stderr:write("folio: nothing here is labelled " .. id .. "\n")
  return pandoc.Strong({ pandoc.Str("??") })
end
local function number_of(entry)
  if entry.no then return pandoc.Inlines({ pandoc.Str(entry.kind == "eq" and "(" .. entry.no .. ")" or entry.no) }) end
  return pandoc.Inlines(entry.title)
end
local refs = {
  Inlines = function(list)
    local out, touched = pandoc.Inlines({}), false
    for _, x in ipairs(list) do
      local head, id, tail = nil, nil, nil
      if x.t == "Str" then head, id, tail = x.text:match("^(.-)\\?@ref%(([^)]+)%)(.*)$") end
      if not id then out:insert(x)
      else
        touched = true
        local entry = known[id]
        if head ~= "" then out:insert(pandoc.Str(head)) end
        if not entry then out:insert(missing(id))
        else
          local words, gap, word = number_of(entry), out[#out], out[#out - 1]
          local lead = head == "" and entry.no and word and word.t == "Str" and gap and (gap.t == "Space" or gap.t == "SoftBreak")
            and (word.text:match("%a+%.?$") or "")
          if lead and lead ~= "" and pandoc.List({ "figure", "fig.", "table", "tab.", "section", "sec.", "chapter", "equation", "eq." }):includes(lead:lower()) then
            out:remove(#out)
            out:remove(#out)
            local rest = word.text:sub(1, #word.text - #lead)
            if rest ~= "" then out:insert(pandoc.Str(rest)) end
            words = pandoc.Inlines({ pandoc.Str(lead .. NBSP .. str(words)) })
          end
          out:insert(link(entry, words))
        end
        while tail ~= "" do
          local h2, id2, t2 = tail:match("^(.-)\\?@ref%(([^)]+)%)(.*)$")
          if not id2 then out:insert(pandoc.Str(tail)) break end
          if h2 ~= "" then out:insert(pandoc.Str(h2)) end
          out:insert(known[id2] and link(known[id2], number_of(known[id2])) or missing(id2))
          tail = t2
        end
      end
    end
    if touched then return out end
  end,
  Cite = function(c)
    local out = pandoc.Inlines({})
    for i, cite in ipairs(c.citations) do
      local entry = known[cite.id]
      if not entry or not cite.id:match("^%a+[%-:]") then return nil end
      if i > 1 then out:extend({ pandoc.Str(","), pandoc.Space() }) end
      local words = number_of(entry)
      if entry.no and cite.mode ~= "SuppressAuthor" then words = pandoc.Inlines({ pandoc.Str((names[entry.kind] or "Section") .. NBSP .. str(words)) }) end
      out:insert(link(entry, words))
    end
    return out
  end,
}

local pictures = {
  Image = function(i)
    if html then i.classes:insert("img-fluid") i.classes:insert("figure-img") return i end
  end,
  RawInline = function(r)
    if not html or r.format ~= "html" or not r.text:match("^<img ") then return nil end
    if not r.text:match("^<img [^>]-class=") then r.text = r.text:gsub("^<img ", '<img class="img-fluid figure-img" ') end
    r.text = r.text:gsub("\\?@ref%(([^)]+)%)", function(id) return known[id] and str(number_of(known[id])) or "" end)
    return r
  end,
}

local function text(x) return x and (pandoc.utils.type(x) == "Inlines" and x or pandoc.Inlines(pandoc.utils.type(x) == "Blocks" and pandoc.utils.blocks_to_inlines(x) or str(x))) end
local function people(author)
  local kind = pandoc.utils.type(author)
  local list = (kind == "List" or kind == "table" and #author > 0) and author or { author }
  local out, places = pandoc.List({}), false
  for _, a in ipairs(list) do
    local one = { name = { literal = text(a) }, affiliations = pandoc.List({}) }
    if pandoc.utils.type(a) == "table" then
      one.name.literal = text(a.name or a[1] or "")
      local at = a.affiliation or a.affiliations or a.institute
      if at then
        local many = pandoc.utils.type(at) == "List" and at or { at }
        for _, p in ipairs(many) do one.affiliations:insert({ name = text(pandoc.utils.type(p) == "table" and p.name or p) }) end
        places = true
      end
    end
    out:insert(one)
  end
  return out, places
end

local function read_html(r)
  if r.format ~= "html" or not r.text:find("<table", 1, true) then return nil end
  local found = pandoc.Blocks({})
  pandoc.read(r.text, "html").blocks:walk({ Table = function(t) found:insert(t) end })
  return #found > 0 and found or nil
end

function Pandoc(doc)
  local meta = doc.meta
  fold = meta["folio-code"] and str(meta["folio-code"]) or "none"
  local own = meta["folio-mode"] and str(meta["folio-mode"]):lower() or "light"
  if not pandoc.List({ "light", "dark", "paper", "auto" }):includes(own) then
    io.stderr:write('folio: mode "' .. own .. '" is not one of light, dark, paper or auto. Using light.\n')
    own = "light"
  end
  meta["folio-mode"] = own
  if meta["folio-fold"] ~= nil and str(meta["folio-fold"]) == "false" then meta["folio-no-fold"] = true end
  if meta.author then
    local who, places = people(meta.author)
    meta["by-author"], meta["folio-places"] = who, places
    meta.labels = { authors = #who > 1 and "Authors" or "Author", affiliations = "Affiliations", published = "Published", abstract = "Abstract" }
  else
    meta.labels = { published = "Published", abstract = "Abstract" }
  end

  if meta.keywords then
    local all = pandoc.utils.type(meta.keywords) == "List" and meta.keywords or { meta.keywords }
    local names_only = pandoc.List({})
    for _, k in ipairs(all) do names_only:insert(str(k)) end
    meta["folio-keywords"] = table.concat(names_only, ", ")
  end

  local wanted = meta["folio-number"] and str(meta["folio-number"]) == "true"
  local blocks = html and doc.blocks or doc.blocks:walk({ RawBlock = read_html })
  blocks = blocks:walk(shape)
  blocks = number_sections(blocks, wanted)
  blocks = blocks:walk(refs):walk(pictures)
  return pandoc.Pandoc(blocks, meta)
end
