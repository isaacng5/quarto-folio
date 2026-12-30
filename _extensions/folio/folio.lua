local allowed = { light = true, dark = true, paper = true, auto = true }

local function wanted(meta)
  if meta["folio-mode"] then return meta["folio-mode"] end
  local own = type(meta.extensions) == "table" and meta.extensions.folio
  return type(own) == "table" and own["folio-mode"] or nil
end
local function mode_of(meta)
  if not wanted(meta) then return "light" end
  local m = pandoc.utils.stringify(wanted(meta)):lower()
  if allowed[m] then return m end
  quarto.log.warning('folio-mode: "' .. m .. '" is not one of light, dark, paper or auto. Using light.')
  return "light"
end

local function web(meta)
  quarto.doc.include_text("in-header", string.format([[
<script>(function(){var m="%s";try{var s=localStorage.getItem("folio-mode");if(s==="light"||s==="dark"||s==="paper")m=s;}catch(e){}if(m==="auto")m=matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light";document.documentElement.dataset.mode=m;})();</script>
]], mode_of(meta)))
  quarto.doc.add_html_dependency({
    name = "folio-literata",
    version = "3.103",
    stylesheets = { "literata/literata.css" },
    resources = { { name = "Literata-Italic.woff2", path = "literata/Literata-Italic.woff2" } },
  })
  return nil
end

local function described(f)
  local content, picture = quarto.utils.as_blocks(f.content), true
  if f.type ~= "Figure" then content:walk({ Table = function() picture = false end }) end
  if not picture then return nil end
  local words = f.attributes["fig-alt"]
  if not words and f.caption_long then words = pandoc.utils.stringify(f.caption_long) end
  if not words or words == "" then return nil end
  f.content = content:walk({
    Image = function(i)
      if i.attributes.alt or i.attributes["fig-alt"] or #i.caption > 0 then return nil end
      i.attributes.alt = words
      return i
    end,
  })
  return f
end

local function typst(text) return pandoc.RawInline("typst", text) end
local function quoted(text)
  return '"' .. text:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end

local line, dark = "#E2E2E2", false
local function paper(meta)
  local m = mode_of(meta)
  if m == "auto" then m = "light" end
  dark = m == "dark"
  line = ({ light = "#E2E2E2", paper = "#D8D4CD", dark = "#313330" })[m]
  meta["folio-mode"] = m
  meta["folio-dark"] = dark
  return meta
end

local alphabets = {
  { "Han", "Hiragino Sans GB", { 0x3400, 0x4DBF }, { 0x4E00, 0x9FFF }, { 0xF900, 0xFAFF } },
  { "Hiragana", "Hiragino Sans", { 0x3040, 0x309F } },
  { "Katakana", "Hiragino Sans", { 0x30A0, 0x30FF } },
  { "Hangul", "Apple SD Gothic Neo", { 0x1100, 0x11FF }, { 0x3130, 0x318F }, { 0xAC00, 0xD7AF } },
  { "Devanagari", "Kohinoor Devanagari", { 0x0900, 0x097F } },
  { "Gurmukhi", "Gurmukhi Sangam MN", { 0x0A00, 0x0A7F } },
  { "Gujarati", "Kohinoor Gujarati", { 0x0A80, 0x0AFF } },
  { "Kannada", "Noto Sans Kannada", { 0x0C80, 0x0CFF } },
  { "Malayalam", "Malayalam Sangam MN", { 0x0D00, 0x0D7F } },
  { "Sinhala", "Sinhala Sangam MN", { 0x0D80, 0x0DFF } },
  { "Myanmar", "Noto Sans Myanmar", { 0x1000, 0x109F } },
}
local function letters(doc)
  if pandoc.system.os ~= "darwin" or doc.meta.mainfont then return nil end
  local found, faces = {}, pandoc.List({})
  local function look(text)
    if not text:find("[\xE0-\xED]") or not utf8.len(text) then return end
    for _, code in utf8.codes(text) do
      if code > 0x08FF then
        for i, a in ipairs(alphabets) do
          for n = 3, #a do if code >= a[n][1] and code <= a[n][2] then found[i] = true end end
        end
      end
    end
  end
  local function each(el) look(el.text) end
  local all = { Str = each, Code = each, CodeBlock = each, RawBlock = each, RawInline = each }
  doc.blocks:walk(all)
  for _, value in pairs(doc.meta) do look(pandoc.utils.stringify(value)) end
  local lang = doc.meta.lang and pandoc.utils.stringify(doc.meta.lang) or ""
  if found[2] or found[3] or lang:match("^ja") then found[1], found[2], found[3] = true, true, true end
  for i, a in ipairs(alphabets) do
    if found[i] then faces:insert({ letters = pandoc.MetaString(a[1]), font = pandoc.MetaString(alphabets[found[2] and math.max(i, 2) or i][2]) }) end
  end
  if #faces == 0 then return nil end
  doc.meta["folio-faces"] = faces
  return doc
end

local signs = { "<", ">", "≤", "≥", "~", "±", "+", "-", "−" }
local function numeric(text)
  for _, s in ipairs(signs) do
    if text:sub(1, #s) == s then text = text:sub(#s + 1):gsub("^[ \t\r\n]+", "") break end
  end
  text = text:gsub("[ \t\r\n]*%%$", ""):gsub("[eE][+-]?%d+$", ""):gsub("[eE]−%d+$", "")
  return text:match("^%d[%d.,]*$") ~= nil or text:match("^%.%d+$") ~= nil
end

local thin, fat = "[ijlftrI.,:;'|!()%[%]]", "[mwMW@%%]"
local function size(text)
  local all, longest, word = 0, 0, 0
  for _, code in utf8.codes(text) do
    local c = utf8.char(code)
    local w = code >= 0x2E80 and 1 or c:match(fat) and .88 or c:match(thin) and .33 or c:match("%d") and .64 or c:match("^[A-Z]") and .7 or .57
    if c == " " then w, word = .28, 0 else word = word + w end
    all, longest = all + w, math.max(longest, word)
  end
  return all, longest
end

local function captioned(caption, blocks)
  local out = pandoc.Blocks({ pandoc.RawBlock("typst", "#folio-bare([") })
  out:extend(caption)
  out:insert(pandoc.RawBlock("typst", "], ["))
  out:extend(blocks)
  out:insert(pandoc.RawBlock("typst", "])"))
  return pandoc.Div(out)
end

local function ungt(el)
  local style = el.attributes.style
  if style then
    el.attributes.style = style:gsub("font%-family:[^;]*;?", ""):gsub("font%-size:[ \t\r\n]*16px;?", "")
      :gsub("([%w%-]*)color:[ \t\r\n]*#333333;?", function(p) if p ~= "" then return nil end return "" end)
      :gsub("background%-color:[ \t\r\n]*#FFFFFF;?", ""):gsub("#D3D3D3", line)
    local r, g, b = style:match("background%-color:[ \t\r\n]*#(%x%x)(%x%x)(%x%x)")
    if dark and r and r .. g .. b ~= "FFFFFF" and .3 * tonumber(r, 16) + .59 * tonumber(g, 16) + .11 * tonumber(b, 16) > 140
      and not el.attributes.style:match("^[ \t\r\n]*color:") and not el.attributes.style:match("[^%-]color:") then
      el.attributes.style = el.attributes.style .. "; color: #0E0E0C;"
    end
  end
  for class, side in pairs({ gt_left = "AlignLeft", gt_right = "AlignRight", gt_center = "AlignCenter" }) do
    if el.alignment and el.classes:includes(class) then el.alignment = side end
  end
end

local ROOM, PAD = 50, 1.9
local FULL, SLIM = ROOM / .7, 5

local function slice(t, columns)
  local part = t:clone()
  local function only(list)
    local out = pandoc.List({})
    for _, i in ipairs(columns) do out:insert(list[i]) end
    return out
  end
  local function each(rows)
    for _, r in ipairs(rows) do r.cells = only(r.cells) end
    return rows
  end
  part.colspecs = only(t.colspecs)
  part.head.rows = each(part.head.rows)
  for _, b in ipairs(part.bodies) do b.head, b.body = each(b.head), each(b.body) end
  part.foot.rows = each(part.foot.rows)
  return part
end

local tidy
function tidy(t, shared)
  local rows, simple, spans = {}, true, false
  if t.classes:includes("gt_table") then
    local function each(r) ungt(r) for _, cell in ipairs(r.cells) do ungt(cell) end end
    ungt(t)
    for _, r in ipairs(t.head.rows) do each(r) end
    for _, b in ipairs(t.bodies) do for _, r in ipairs(b.head) do each(r) end for _, r in ipairs(b.body) do each(r) end end
    for _, r in ipairs(t.foot.rows) do each(r) end
  end
  local function add(row, is_body)
    local col, out = 1, { body = is_body, cells = {} }
    for _, cell in ipairs(row.cells) do
      if cell.row_span > 1 then simple = false end
      spans = spans or cell.col_span > 1
      if cell.col_span == 1 then
        out[col] = pandoc.utils.stringify(cell.contents):gsub("[ \t\r\n]+", " "):gsub("^ ", ""):gsub(" $", "")
        out.cells[col] = cell
      end
      col = col + cell.col_span
    end
    rows[#rows + 1] = out
  end
  for _, r in ipairs(t.head.rows) do add(r, false) end
  for _, b in ipairs(t.bodies) do for _, r in ipairs(b.body) do add(r, true) end end

  local function embolden()
    for _, r in ipairs(t.head.rows) do
      for _, cell in ipairs(r.cells) do
        for _, b in ipairs(cell.contents) do
          if (b.t == "Plain" or b.t == "Para") and #b.content > 0 then
            b.content:insert(1, typst("#folio-th["))
            b.content:insert(typst("]"))
          end
        end
      end
    end
  end
  local caption = #t.caption.long > 0 and t.caption.long
  t.caption.long = {}
  local function finish(blocks)
    if caption then return captioned(caption, blocks) end
    return pandoc.Div(blocks)
  end
  if not simple then
    embolden()
    return finish({ t })
  end

  local want, least, hard, total, floor, set = {}, {}, {}, 0, 0, false
  for i, spec in ipairs(t.colspecs) do
    local seen, numbers = 0, true
    for _, r in ipairs(rows) do
      local text = r.body and r[i]
      if text and text ~= "" and text ~= "NA" and text ~= "—" then
        seen, numbers = seen + 1, numbers and numeric(text)
      end
    end
    numbers = numbers and seen > 0
    want[i], least[i], hard[i] = 1, 1, 0
    for _, r in ipairs(rows) do
      if r[i] then
        local w, l = size(r[i])
        if numbers and r.body then
          l, hard[i] = w, math.max(hard[i], w)
          r.cells[i].contents = r.cells[i].contents:walk({ Space = function() return pandoc.Str("\u{a0}") end })
        end
        want[i], least[i] = math.max(want[i], w), math.max(least[i], l)
      end
    end
    if numbers then spec[1] = pandoc.AlignCenter elseif spec[1] == pandoc.AlignDefault then spec[1] = pandoc.AlignLeft end
    want[i], least[i] = want[i] + PAD, least[i] + PAD
    total, floor = total + want[i], floor + least[i]
    hard[i] = numbers and hard[i] or nil
    set = set or type(spec[2]) == "number" and spec[2] > 0
    t.colspecs[i] = spec
  end
  for i, spec in ipairs(t.colspecs) do
    if set and hard[i] and (hard[i] + PAD) / spec[2] > FULL then set = false end
  end
  local most = 999
  local function at(cap, i) return math.max(hard[i] or 0, math.min(least[i] - PAD, cap)) + PAD end
  local function sum(cap)
    local all = 0
    for i = 1, #t.colspecs do all = all + at(cap, i) end
    return all
  end
  if not set and floor > FULL then
    if sum(SLIM) > FULL and not spans and #t.colspecs > 3 then
      local keep, parts, sets = not hard[1], pandoc.Blocks({}), {}
      local first, stub = keep and 2 or 1, keep and at(SLIM, 1) or 0
      local count = #t.colspecs - first + 1
      local many = math.max(2, math.ceil((sum(SLIM) - stub) / (FULL - stub)))
      while true do
        sets = {}
        local fits, from = true, first
        for n = 1, many do
          local to = first - 1 + math.floor(count * n / many + .5)
          local columns, wide = pandoc.List(keep and { 1 } or {}), stub
          for i = from, to do
            columns:insert(i)
            wide = wide + at(SLIM, i)
          end
          if wide > FULL then fits = false end
          sets[n], from = columns, to + 1
        end
        if fits or many >= count then break end
        many = many + 1
      end
      local shared = 0
      for _, columns in ipairs(sets) do
        local wide = 0
        for _, i in ipairs(columns) do wide = wide + least[i] end
        shared = math.max(shared, math.min(wide, FULL))
      end
      for _, columns in ipairs(sets) do parts:insert(tidy(slice(t, columns), shared)) end
      return finish(parts)
    end
    local low, high = SLIM, FULL
    for _ = 1, 12 do
      most = (low + high) / 2
      if sum(most) > FULL then high = most else low = most end
    end
    most, floor = low, 0
    for i = 1, #t.colspecs do
      least[i] = at(most, i)
      floor = floor + least[i]
    end
  end
  embolden()
  if not set then
    for i, spec in ipairs(t.colspecs) do
      if total <= ROOM then spec[2] = want[i] / total
      elseif floor >= ROOM then spec[2] = least[i] / floor
      else spec[2] = (least[i] + (want[i] - least[i]) * (ROOM - floor) / (total - floor)) / ROOM end
      t.colspecs[i] = spec
    end
  end
  local need = shared or 0
  for i, spec in ipairs(t.colspecs) do
    local asks = least[i] / spec[2]
    if asks > FULL + .1 and not hard[i] then
      most = math.min(most, math.max(3, spec[2] * FULL - PAD))
      asks = FULL
    end
    need = math.max(need, asks)
  end
  return finish({ pandoc.RawBlock("typst", string.format("#folio-table(%d, %.1f, %.1f)[", #rows, need, most * .96)), t, pandoc.RawBlock("typst", "]") })
end

local function chunk(d)
  local caption = d.attributes["tbl-cap"]
  if not caption or not d.classes:includes("cell") then return nil end
  d.attributes["tbl-cap"] = nil
  local out, done = pandoc.Blocks({}), false
  for _, b in ipairs(d.content) do
    if not done and b.t == "Div" and b.classes:includes("cell-output-display") then
      done = true
      out:insert(captioned(pandoc.read(caption, "markdown").blocks, { b }))
    else
      out:insert(b)
    end
  end
  d.content = out
  return d
end

local function joined(f)
  f.content = quarto.utils.as_blocks(f.content):walk({
    Figure = function(part) part.classes:insert("folio-part") return part end,
  })
  return f
end
local function figure(f)
  if f.identifier ~= "" or #f.caption.long == 0 or f.classes:includes("folio-part") then return nil end
  local out = pandoc.Inlines({ typst("#figure([") })
  out:extend(pandoc.utils.blocks_to_inlines(f.content))
  out:insert(typst("], caption: ["))
  out:extend(pandoc.utils.blocks_to_inlines(f.caption.long))
  out:insert(typst('], kind: "quarto-float-fig", supplement: "Figure", numbering: none)'))
  return pandoc.Plain(out)
end

local function untab(t)
  local out = pandoc.Blocks({})
  for _, tab in ipairs(t.tabs) do
    out:insert(pandoc.Plain({ typst("#folio-tab["), pandoc.Span(quarto.utils.as_inlines(tab.title)), typst("]") }))
    out:extend(quarto.utils.as_blocks(tab.content))
  end
  return out
end

local levels, shift = { "4.31em", "3.15em", "2.24em" }, 1
local function keep_headings(blocks)
  local out, i = pandoc.Blocks({}), 1
  while i <= #blocks do
    local last = i
    while blocks[i].t == "Header" and blocks[last + 1] and blocks[last + 1].t == "Header" do last = last + 1 end
    local after = blocks[i].t == "Header" and blocks[last + 1]
    local callout = after and after.t == "Div" and after.attributes.__quarto_custom_type == "Callout"
    local whole = after and #pandoc.utils.stringify(after) < 1500 and (last > i and after.t == "Para" or callout)
    if whole then
      out:insert(pandoc.RawBlock("typst", "#folio-together(" .. (levels[blocks[i].level - shift] or "2em") .. ")["))
      last = last + 1
    end
    for n = i, last do out:insert(blocks[n]) end
    if whole then out:insert(pandoc.RawBlock("typst", "]"))
    elseif after and after.t:match("List$") then out:insert(pandoc.RawBlock("typst", "#parbreak()")) end
    i = last + 1
  end
  return out
end

local picture_only
function picture_only(b)
  if b.t == "Figure" then return true end
  if b.t == "Para" or b.t == "Plain" then return #b.content == 1 and b.content[1].t == "Image" end
  if b.t ~= "Div" then return false end
  if b.classes:includes("cell") or b.classes:includes("cell-output-display") then
    local any = false
    for _, x in ipairs(b.content) do
      if picture_only(x) then any = true elseif x.t ~= "RawBlock" and x.t ~= "Null" then return false end
    end
    return any
  end
  if b.attributes.__quarto_custom_type ~= "FloatRefTarget" then return false end
  local images, others = 0, 0
  b:walk({ Image = function() images = images + 1 end, Table = function() others = others + 1 end, CodeBlock = function() others = others + 1 end })
  return images > 0 and others == 0
end
local function figure_end(blocks, i)
  local b = blocks[i]
  if not b then return nil end
  if picture_only(b) then return i end
  if b.t ~= "RawBlock" or b.text ~= "#figure([" then return nil end
  for k = i + 1, #blocks do
    local x = blocks[k]
    if x.t == "RawBlock" and x.text:match('kind: "quarto%-float%-') then
      return x.text:match('kind: "quarto%-float%-fig"') and k or nil
    end
  end
end
local function keep_figures(blocks)
  local out, i, touched = pandoc.Blocks({}), 1, false
  while i <= #blocks do
    out:insert(blocks[i])
    if blocks[i].t == "Header" then
      local last, count = i, 0
      while true do
        local stop = figure_end(blocks, last + 1)
        if not stop then break end
        last, count = stop, count + 1
      end
      if count > 0 and (count > 2 or not blocks[last + 1] or blocks[last + 1].t == "Header") then
        touched = true
        out:insert(pandoc.RawBlock("typst", "#folio-still.update(n => n + 1)"))
        for k = i + 1, last do out:insert(blocks[k]) end
        out:insert(pandoc.RawBlock("typst", "#folio-still.update(n => n - 1)"))
        i = last
      end
    end
    i = i + 1
  end
  if touched then return out end
end

local function plain(el)
  for _ in pairs(el.attributes) do return false end
  return el.identifier == "" and #el.classes == 0
end

local function picture(i)
  if not i.src:match("^%a+:") then
    i.src = i.src:gsub("%%(%x%x)", function(x) return string.char(tonumber(x, 16)) end)
  end
  for _, side in ipairs({ "width", "height" }) do
    local px = (i.attributes[side] or ""):match("^([%d.]+)px$")
    if px then i.attributes[side] = string.format("%.3fin", px / 96) end
  end
  return i
end

local boxes = { ["☐"] = "#folio-tick(false)", ["☒"] = "#folio-tick(true)" }
local function words(s)
  if boxes[s.text] then return typst(boxes[s.text]) end
  if not s.text:match("“") and not s.text:match("”") then return nil end
  local out, rest = pandoc.Inlines({}), s.text
  while rest ~= "" do
    local a, b = rest:find("“", 1, true)
    local c, d = rest:find("”", 1, true)
    if not a or c and c < a then a, b = c, d end
    if not a then out:insert(pandoc.Str(rest)) break end
    if a > 1 then out:insert(pandoc.Str(rest:sub(1, a - 1))) end
    out:insert(typst('#"' .. rest:sub(a, b) .. '";'))
    rest = rest:sub(b + 1)
  end
  return out
end

local version = quarto and quarto.version or { 1, 99 }
local old = version[1] == 1 and version[2] < 7
local pdf = {
  { Meta = paper },
  { Pandoc = letters },
  { Blocks = keep_figures },
  { Header = old and function(h) if h.level == 1 then shift = 0 end end or nil },
  { Blocks = old and keep_headings or nil },
  { FloatRefTarget = joined },
  {
    Image = picture,
    Tabset = untab,
    Table = function(t) return tidy(t) end,
    Figure = figure,
    Div = chunk,
    Str = words,
    Code = function(c) return typst("#folio-code(" .. quoted(c.text) .. ");") end,
    CodeBlock = function(c)
      if plain(c) then return pandoc.RawBlock("typst", "#folio-output(" .. quoted(c.text) .. ")") end
    end,
  },
}

if FORMAT:match("typst") then
  if version[1] == 1 and version[2] < 5 then
    io.stderr:write("\n\nfolio-typst needs Quarto 1.5 or newer. This is Quarto " .. version[1] .. "." .. version[2] ..
      ".\nThe web page, folio-html, works with this version.\n\n")
    os.exit(1)
  end
  return pdf
end
if quarto.doc.is_format("html") then return { { Meta = web }, { FloatRefTarget = described } } end
return {}
