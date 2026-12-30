local allowed = { light = true, dark = true, paper = true, auto = true }
local function warn(text)
  if quarto then quarto.log.warning(text) else io.stderr:write("folio: " .. text .. "\n") end
end

local function wanted(meta, key)
  if meta[key] ~= nil then return meta[key] end
  local own = type(meta.extensions) == "table" and meta.extensions.folio
  if type(own) == "table" then return own[key] end
end
local function mode_of(meta)
  if not wanted(meta, "folio-mode") then return "light" end
  local m = pandoc.utils.stringify(wanted(meta, "folio-mode")):lower()
  if allowed[m] then return m end
  warn('folio-mode: "' .. m .. '" is not one of light, dark, paper or auto. Using light.')
  return "light"
end

local function literata()
  quarto.doc.add_html_dependency({
    name = "folio-literata",
    version = "3.103",
    stylesheets = { "literata/literata.css" },
    resources = { { name = "Literata-Italic.woff2", path = "literata/Literata-Italic.woff2" } },
  })
end
local function web(meta)
  quarto.doc.include_text("in-header", string.format([[
<script>(function(){var m="%s";try{var s=localStorage.getItem("folio-mode");if(s==="light"||s==="dark"||s==="paper")m=s;}catch(e){}if(m==="auto")m=matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light";document.documentElement.dataset.mode=m;})();</script>
]], mode_of(meta)))
  if wanted(meta, "folio-fold") == false then
    quarto.doc.include_text("in-header", '<script>document.documentElement.classList.add("folio-no-fold");</script>')
  end
  literata()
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

local OWN = { fig = true, tbl = true, lst = true, eq = true, sec = true }
local function anchored(f)
  if f.identifier == "" or OWN[f.identifier:match("^(%a+)%-") or ""] then return nil end
  local id = f.identifier
  f.identifier = ""
  return pandoc.Div({ f }, pandoc.Attr(id))
end

local function typst(text) return pandoc.RawInline("typst", text) end
local function quoted(text)
  return '"' .. text:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end

local function inlines(x)
  local kind = pandoc.utils.type(x)
  if x == nil then return pandoc.Inlines({}) end
  if kind == "Inlines" then return x end
  if kind == "Blocks" then return pandoc.utils.blocks_to_inlines(x) end
  return pandoc.Inlines(pandoc.utils.stringify(x))
end
local function rows_of(x)
  local out, now = pandoc.List({}), pandoc.Inlines({})
  if not x then return out end
  if pandoc.utils.type(x) == "List" then
    for _, one in ipairs(x) do out:insert(inlines(one)) end
    return out
  end
  local flat = pandoc.utils.type(x) == "Blocks" and pandoc.utils.blocks_to_inlines(x, { pandoc.LineBreak() }) or inlines(x)
  for _, i in ipairs(flat) do
    if i.t == "LineBreak" or i.t == "SoftBreak" then
      if #now > 0 then out:insert(now) end
      now = pandoc.Inlines({})
    else now:insert(i) end
  end
  if #now > 0 then out:insert(now) end
  return out
end
local function front(path)
  local file = path and io.open(path, "r")
  if not file then return nil end
  local text = file:read("a"):gsub("\r\n", "\n")
  file:close()
  local yaml = text:match("^%-%-%-\n(.-)\n%-%-%-") or text:match("^%-%-%-\n(.-)\n%.%.%.")
  local ok, read = pcall(pandoc.read, "---\n" .. (yaml or "") .. "\n---\n", "markdown")
  return ok and yaml and read.meta or nil
end
local function listed(x)
  if x == nil then return {} end
  if pandoc.utils.type(x) == "List" then return x end
  return { x }
end
local function letter(meta)
  local own = meta.letter
  local about = own.about and front(pandoc.utils.stringify(own.about))
  if own.about and not about then warn("letter: could not read the details of " .. pandoc.utils.stringify(own.about) .. ".") end
  local from = rows_of(own.from)
  if about then
    if not meta.title then meta.title = about.title and inlines(about.title) end
    local people, writer = listed(about.author), nil
    for _, p in ipairs(people) do
      local main = type(p) == "table" and (p.corresponding or type(p.attributes) == "table" and p.attributes.corresponding)
      if main and not writer then writer = p end
    end
    writer = writer or people[1]
    local plain = writer and (type(writer) ~= "table" or pandoc.utils.type(writer) == "Inlines")
    local name = writer and (plain and writer or writer.name)
    if type(name) == "table" and pandoc.utils.type(name) ~= "Inlines" then
      name = name.literal or pandoc.utils.stringify(name.given or "") .. " " .. pandoc.utils.stringify(name.family or "")
    end
    if name and not meta.author then
      meta.author = pandoc.MetaList({ pandoc.MetaInlines(inlines(name)) })
      meta["by-author"] = pandoc.MetaList({ pandoc.MetaMap({ name = pandoc.MetaMap({ literal = pandoc.MetaInlines(inlines(name)) }) }) })
    end
    if #from == 0 and writer and not plain then
      local where = writer.affiliation or writer.affiliations
      where = where and pandoc.utils.type(where) == "List" and where[1] or where
      if type(where) == "table" and pandoc.utils.type(where) ~= "Inlines" then
        if where.ref then
          for _, a in ipairs(listed(about.affiliations)) do
            if type(a) == "table" and a.id and pandoc.utils.stringify(a.id) == pandoc.utils.stringify(where.ref) then where = a break end
          end
        end
        for _, k in ipairs({ "department", "name", "address", "city", "region", "postal-code", "country" }) do
          if where[k] then from:insert(inlines(where[k])) end
        end
      elseif where then from:insert(inlines(where)) end
      if writer.email then from:insert(inlines(writer.email)) end
    end
  end
  meta["folio-letter"] = true
  meta["folio-from"], meta["folio-to"] = from, rows_of(own.to)
  meta["folio-plain"] = own.card == false
  meta.toc = false
  for _, k in ipairs({ "abstract", "keywords", "categories", "subtitle", "date-modified" }) do meta[k] = nil end
end

local line, dark = "#E2E2E2", false
local function paper(meta)
  local m = mode_of(meta)
  if m == "auto" then m = "light" end
  dark = m == "dark"
  line = ({ light = "#E2E2E2", paper = "#D8D4CD", dark = "#313330" })[m]
  meta["folio-mode"] = m
  meta["folio-dark"] = dark
  if type(meta.letter) == "table" then letter(meta) end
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
local function scripts(doc)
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

local function interval(text)
  if #text > 40 or not text:match("%d") then return false end
  for _, s in ipairs({ "≤", "≥", "±", "–", "−", "×", "\u{a0}" }) do text = text:gsub(s, "") end
  return text:gsub(" to ", ""):gsub("[%d .,;:%%()%[%]<>=~+*/-]", "") == ""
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
  return pandoc.Div(out, pandoc.Attr("", {}, { ["typst:above"] = "1.7em", ["typst:below"] = "2em" }))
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
local FULL, SLIM, WORD, BOLD = ROOM / .7, 5, 8, 1.06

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
    local seen, numbers, spans_too = 0, true, true
    for _, r in ipairs(rows) do
      local text = r.body and r[i]
      if text and text ~= "" and text ~= "NA" and text ~= "—" then
        seen, numbers, spans_too = seen + 1, numbers and numeric(text), spans_too and (numeric(text) or interval(text))
      end
    end
    numbers = numbers and seen > 0
    want[i], least[i], hard[i] = 1, 1, 0
    for _, r in ipairs(rows) do
      if r[i] then
        local w, l = size(r[i])
        if not r.body then w, l = w * BOLD, l * BOLD end
        if numbers and r.body then
          l, hard[i] = w, math.max(hard[i], w)
          r.cells[i].contents = r.cells[i].contents:walk({ Space = function() return pandoc.Str("\u{a0}") end })
        end
        if spans_too and seen > 0 and r.body and w < 14 then l = w end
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
    if set and (type(spec[2]) ~= "number" or spec[2] <= 0 or least[i] / spec[2] > ROOM) then set = false end
  end
  local most = 999
  local function at(cap, i) return math.max(hard[i] or 0, math.min(least[i] - PAD, cap)) + PAD end
  local function sum(cap)
    local all = 0
    for i = 1, #t.colspecs do all = all + at(cap, i) end
    return all
  end
  if not set and floor > FULL then
    if sum(WORD) > FULL and not spans and #t.colspecs > 3 then
      local keep, parts, sets = not hard[1], pandoc.Blocks({}), {}
      local first, stub = keep and 2 or 1, keep and at(WORD, 1) or 0
      local count = #t.colspecs - first + 1
      local many = math.max(2, math.ceil((sum(WORD) - stub) / (FULL - stub)))
      while true do
        sets = {}
        local fits, from = true, first
        for n = 1, many do
          local to = first - 1 + math.floor(count * n / many + .5)
          local columns, wide = pandoc.List(keep and { 1 } or {}), stub
          for i = from, to do
            columns:insert(i)
            wide = wide + at(WORD, i)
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
  local lines = 1
  for _, r in ipairs(rows) do
    for i, spec in ipairs(t.colspecs) do
      if r[i] then lines = math.max(lines, (size(r[i])) / math.max(1, spec[2] * math.max(need, ROOM) - PAD)) end
    end
  end
  return finish({ pandoc.RawBlock("typst", string.format("#folio-table(%d, %.1f, %.1f, %s)[", #rows, need, most * .96, tostring(lines > 12))), t, pandoc.RawBlock("typst", "]") })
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

local asked
local function side_of(el)
  if asked == nil then
    local given = quarto and quarto.base64 and os.getenv("QUARTO_FILTER_PARAMS") or ""
    asked = given ~= "" and quarto.base64.decode(given):match('"fig%-align":[ \t\r\n]*"(%a+)"') or false
  end
  local side = el and el.attributes["fig-align"] or nil
  if not side or side == "default" then side = asked end
  return (side == "center" or side == "right") and side or nil
end
local function side_in(el, content)
  if el.attributes["fig-align"] then return side_of(el) end
  local first
  content:walk({ Image = function(i) first = first or i end })
  return first and side_of(first) or nil
end
local function on_side(side)
  return "block(width: 100%, align(" .. (side or "left") .. ")[" .. (side and "#metadata((folio-side: " .. side .. "))" or "")
end
local function joined(f)
  local content = pandoc.Blocks(quarto.utils.as_blocks(f.content))
  local side, pictures = f.type == "Figure" and side_in(f, content), 0
  content:walk({ Image = function() pictures = pictures + 1 end })
  content = content:walk({
    Figure = function(part) part.classes:insert("folio-part") return part end,
  })
  if side or f.type == "Figure" and pictures == 1 then
    content:insert(1, pandoc.RawBlock("typst", "#" .. on_side(side)))
    content:insert(pandoc.RawBlock("typst", "])"))
  end
  f.content = content
  return f
end
local function figure(f)
  if #f.caption.long == 0 or f.classes:includes("folio-part") then return nil end
  local out = pandoc.Inlines({ typst("#figure(" .. on_side(side_in(f, f.content))) })
  out:extend(pandoc.utils.blocks_to_inlines(f.content))
  out:insert(typst("]), caption: ["))
  out:extend(pandoc.utils.blocks_to_inlines(f.caption.long))
  local id = f.identifier
  id = id == "" and "" or id:match("^[%w_][%w_.:-]*$") and " <" .. id .. ">" or " #label(" .. quoted(id) .. ")"
  out:insert(typst('], kind: "quarto-float-fig", supplement: "Figure", numbering: none)' .. id))
  return pandoc.Plain(out)
end
local LOOSE = { "cell", "cell-output-display", "cell-output" }
local function settle(d)
  if d.attributes.__quarto_custom or d.attributes.__quarto_custom_type then return nil end
  for _, class in ipairs(LOOSE) do if d.classes:includes(class) then return nil end end
  local found = false
  d:walk({ Figure = function() found = true end, Div = function(x) if x.attributes.__quarto_custom_type == "FloatRefTarget" then found = true end end })
  if not found then return nil end
  d.content:insert(1, pandoc.RawBlock("typst", "#folio-still.update(n => n + 1)"))
  d.content:insert(pandoc.RawBlock("typst", "#folio-still.update(n => n - 1)"))
  return d
end
local function alone(p)
  if #p.content ~= 1 or p.content[1].t ~= "Image" then return nil end
  local side = side_of(p.content[1])
  if side then return { pandoc.RawBlock("typst", "#align(" .. side .. ")["), p, pandoc.RawBlock("typst", "]") }, false end
end

local function untab(t)
  local out = pandoc.Blocks({})
  for _, tab in ipairs(t.tabs) do
    out:insert(pandoc.Plain({ typst("#folio-tab["), pandoc.Span(quarto.utils.as_inlines(tab.title)), typst("]") }))
    out:extend(quarto.utils.as_blocks(tab.content))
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
local function small_table(b)
  if b.t == "Div" and b.attributes.__quarto_custom_type and b.attributes.__quarto_custom_type ~= "FloatRefTarget" then return false end
  local tables, rows, others = 0, 0, false
  local function look(t)
    tables = tables + 1
    for _, body in ipairs(t.bodies) do rows = rows + #body.body end
  end
  if b.t == "Table" then look(b) elseif b.t == "Div" then b:walk({ Table = look, Figure = function() others = true end, Image = function() others = true end }) end
  return tables == 1 and not others and rows <= 16
end
local levels, shift = { "4.31em", "3.15em", "2.24em" }, 1
local function keep_headings(blocks)
  local out, i = pandoc.Blocks({}), 1
  while i <= #blocks do
    local last = i
    while blocks[i].t == "Header" and blocks[last + 1] and blocks[last + 1].t == "Header" do last = last + 1 end
    local after, past = blocks[i].t == "Header" and blocks[last + 1], last + 1
    while after and blocks[past] and picture_only(blocks[past]) do past = past + 1 end
    local charts = past > last + 1 and blocks[past] and blocks[past].t == "Para" and #pandoc.utils.stringify(blocks[past]) < 1500 and pandoc.Blocks({}) or nil
    if charts then
      for n = last + 1, past - 1 do charts:insert(blocks[n]) end
      after = blocks[past]
    end
    local callout = after and after.t == "Div" and after.attributes.__quarto_custom_type == "Callout"
    local long = after and #pandoc.utils.stringify(after) or 0
    local whole = after and (long < 1500 and ((last > i or charts) and after.t == "Para" or callout or after.t == "BlockQuote") or long < 900 and small_table(after))
    if whole then
      out:insert(pandoc.RawBlock("typst", "#folio-together(" .. (levels[blocks[i].level - shift] or "2em") .. ")["))
      last = last + 1
    end
    for n = i, last do out:insert(charts and whole and n == last and after or blocks[n]) end
    if whole then
      out:insert(pandoc.RawBlock("typst", "]"))
      if charts then
        out:extend(charts)
        last = past
      end
      if blocks[last + 1] and blocks[last + 1].t:match("List$") then out:insert(pandoc.RawBlock("typst", "#parbreak()")) end
    elseif after and after.t:match("List$") then out:insert(pandoc.RawBlock("typst", "#parbreak()")) end
    i = last + 1
  end
  return out
end

local function bare_heading(h)
  local plain, hidden = h.classes:includes("unnumbered"), h.classes:includes("unlisted")
  if not plain and not hidden then return nil end
  local id = h.identifier:match("^[%w_][%w_.:-]*$")
  local open = "#heading(level: " .. math.max(1, h.level - shift) .. (plain and ", numbering: none" or "") .. (hidden and ", outlined: false" or "") .. ")["
  local out = pandoc.Inlines({ typst(open) })
  out:extend(h.content)
  out:insert(typst("]" .. (id and " <" .. id .. ">" or "")))
  return pandoc.Plain(out)
end
local function figure_end(blocks, i)
  local b = blocks[i]
  if not b then return nil end
  if picture_only(b) then return i end
  if b.t ~= "RawBlock" or not b.text:match("^#figure%(") then return nil end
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
    if blocks[i].t == "Table" and #blocks[i].caption.long > 0 and blocks[i + 1] and blocks[i + 1].t:match("List$") then
      touched = true
      out:insert(pandoc.RawBlock("typst", "#parbreak()"))
    end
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

local function sign(doc)
  local meta = doc.meta
  local own = meta.letter
  if type(own) ~= "table" or not own.closing then return nil end
  local by = meta["by-author"] or meta.author
  local name = by and pandoc.utils.type(by) == "List" and by[1] or by
  if type(name) == "table" and name.name then name = name.name.literal or name.name end
  local last, blocks = nil, doc.blocks
  while #blocks > 0 and (blocks[#blocks].t == "Null" or blocks[#blocks].t == "Div" and #blocks[#blocks].content == 0) do blocks:remove(#blocks) end
  if #blocks > 0 and blocks[#blocks].t == "Para" and #pandoc.utils.stringify(blocks[#blocks]) < 900 then last = blocks:remove(#blocks) end
  blocks:insert(pandoc.RawBlock("typst", "#block(breakable: false)["))
  if last then blocks:insert(last) end
  blocks:insert(pandoc.RawBlock("typst", "#v(9pt)"))
  blocks:insert(pandoc.Para(inlines(own.closing)))
  if own.signature then
    blocks:insert(pandoc.RawBlock("typst", '#block(height: 42pt, image(' .. quoted(pandoc.utils.stringify(own.signature)) .. ', height: 42pt, fit: "contain"))'))
  else blocks:insert(pandoc.RawBlock("typst", "#v(34pt)")) end
  if name then blocks:insert(pandoc.Para({ pandoc.Strong(inlines(name)) })) end
  blocks:insert(pandoc.RawBlock("typst", "]"))
  return doc
end

local PATTERNS = { Decimal = "1", LowerAlpha = "a", UpperAlpha = "A", LowerRoman = "i", UpperRoman = "I", Example = "1" }
local function numbered_list(l)
  local kind, ends, first = tostring(l.style), tostring(l.delimiter), l.start
  local mark = PATTERNS[kind]
  if not mark or kind == "Decimal" and first == 1 and (ends == "Period" or ends == "DefaultDelim") then return nil end
  mark = ends == "TwoParens" and "(" .. mark .. ")" or mark .. (ends == "OneParen" and ")" or ".")
  return { pandoc.RawBlock("typst", string.format('#[\n#set enum(numbering: "%s", start: %d)', mark, first)), pandoc.OrderedList(l.content), pandoc.RawBlock("typst", "]") }
end
local function task_list(l)
  local function start(item) return item[1] and (item[1].t == "Plain" or item[1].t == "Para") and item[1].content[1] end
  for _, item in ipairs(l.content) do
    local s = start(item)
    if not s or s.t ~= "Str" or not boxes[s.text] then return nil end
  end
  for _, item in ipairs(l.content) do
    local words = item[1].content
    words[1] = typst(words[1].text == "☒" and "#folio-task(true)" or "#folio-task(false)")
    if words[2] and words[2].t == "Space" then words:remove(2) end
  end
  return { pandoc.RawBlock("typst", "#[\n#set list(marker: none, body-indent: 0pt)\n#set par(hanging-indent: .5625em + 7pt)"), l, pandoc.RawBlock("typst", "]") }
end

local version = quarto and quarto.version or { 1, 99 }
local old = version[1] == 1 and version[2] < 7
local pdf = {
  { Meta = paper },
  { Pandoc = sign },
  { Pandoc = scripts },
  { Blocks = keep_figures },
  { Header = old and function(h) if h.level == 1 then shift = 0 end end or nil },
  { Blocks = old and keep_headings or nil },
  { Header = old and bare_heading or nil },
  { Div = settle },
  { FloatRefTarget = joined },
  { BulletList = task_list, OrderedList = numbered_list },
  {
    Image = picture,
    Tabset = untab,
    Table = function(t) return tidy(t) end,
    Figure = figure,
    Para = alone,
    Div = chunk,
    Str = words,
    Code = function(c) return typst("#folio-code(" .. quoted(c.text) .. ");") end,
    CodeBlock = function(c)
      if plain(c) then return { pandoc.RawBlock("typst", "#folio-output(" .. quoted(c.text) .. ")"), pandoc.RawBlock("typst", "#parbreak()") } end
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
local str = pandoc.utils.stringify
local decks = { revealjs = true, pptx = true, beamer = true }
local function short(meta)
  local want = meta["folio-slides"] and str(meta["folio-slides"]):lower()
  if want == "short" or want == "full" then return want == "short" end
  if want then warn('folio-slides: "' .. want .. '" is not short or full.') end
  local file = quarto and quarto.doc.input_file and io.open(quarto.doc.input_file, "r")
  if not file then return false end
  local text = file:read("a"):gsub("\r\n", "\n")
  file:close()
  local yaml = text:match("^%-%-%-\n(.-)\n%-%-%-") or text:match("^%-%-%-\n(.-)\n%.%.%.")
  if not yaml then return false end
  local ok, read = pcall(pandoc.read, "---\n" .. yaml .. "\n---\n", "markdown")
  local formats = ok and (read.meta.format or read.meta.output)
  if type(formats) ~= "table" or pandoc.utils.type(formats) == "Inlines" then return false end
  for name, value in pairs(formats) do
    name = type(name) == "number" and str(value) or name
    if not decks[name:match("([%w]+)$") or name] and not name:match("slides$") then return true end
  end
  return false
end

local shorts = {}
for w in ("e.g i.e vs cf dr mr mrs ms prof st no nos fig figs eq eqs al approx ca vol pp p ch sec inc ltd jr sr dept est"):gmatch("%S+") do shorts[w] = true end
local function closes(text)
  local bare = text:gsub('["\'”’)%]»]+$', "")
  if not bare:match("[.!?]$") then return false end
  local last = (bare:match("([^ \t\r\n(]+)%.$") or ""):lower()
  return not shorts[last] and not last:match("^%a$")
end
local function opens(el)
  if el.t == "Cite" then return true end
  local c = str(el):gsub('^["\'“‘(%[«]+', ""):sub(1, 1)
  return c == "" or c:match("[%u%d]") ~= nil or c:byte() > 127
end
local gaps = { Space = true, SoftBreak = true, LineBreak = true }
local function sentences(inlines)
  local flat = pandoc.Inlines({})
  for _, el in ipairs(inlines) do
    if el.t == "Str" and el.text:find("[\227\239][\128\188][\130\129\159]") then
      local rest = el.text
      while true do
        local stop = nil
        for _, m in ipairs({ "。", "！", "？" }) do
          local _, e = rest:find(m, 1, true)
          if e and (not stop or e < stop) then stop = e end
        end
        if not stop or stop == #rest then break end
        flat:insert(pandoc.Str(rest:sub(1, stop)))
        flat:insert(pandoc.Str(""))
        rest = rest:sub(stop + 1)
      end
      flat:insert(pandoc.Str(rest))
    elseif el.t ~= "Note" then flat:insert(el) end
  end
  local out, now = {}, pandoc.Inlines({})
  for i, el in ipairs(flat) do
    if #now > 0 or not gaps[el.t] then
      local wide = el.t == "Str" and el.text == ""
      if not wide then now:insert(el) end
      local after, start = flat[i + 1], flat[i + 2]
      if #now > 0 and (wide or not after or gaps[after.t] and closes(str(el)) and (not start or opens(start))) then
        out[#out + 1] = now
        now = pandoc.Inlines({})
      end
    end
  end
  if #now > 0 then out[#out + 1] = now end
  return out
end

local kinds = { fig = true, tbl = true, tab = true, lst = true, eq = true, sec = true }
local function norm(id)
  local kind, rest = id:match("^(%a+):(.+)$")
  if not kind then return id end
  if rest:match("^fig%-") or rest:match("^tbl%-") or rest:match("^lst%-") then return rest end
  return (kind == "tab" and "tbl" or kind) .. "-" .. rest
end
local function floating(el)
  if el.t ~= "Cite" then return nil end
  for _, c in ipairs(el.citations) do if not kinds[c.id:match("^(%a+)[%-:]") or ""] then return nil end end
  return norm(el.citations[1].id)
end
local function bare(sentence)
  local out, i, aside = pandoc.Inlines({}), 1, {}
  while i <= #sentence do
    local el, last = sentence[i], nil
    if el.t == "Str" and el.text:match("%($") and sentence[i + 1] and floating(sentence[i + 1]) then
      for k = i + 1, #sentence do
        local x = sentence[k]
        if x.t == "Str" and x.text:match("^%)") then last = k break end
        if not floating(x) and not gaps[x.t] and not (x.t == "Str" and (x.text:match("^[,;]$") or x.text == "and" or x.text == "&")) then break end
      end
    end
    if last then
      for k = i + 1, last - 1 do if floating(sentence[k]) then for _, c in ipairs(sentence[k].citations) do aside[norm(c.id)] = true end end end
      local before = el.text:gsub("%($", "")
      if before == "" and #out > 0 and gaps[out[#out].t] then out:remove(#out) elseif before ~= "" then out:insert(pandoc.Str(before)) end
      local after = sentence[last].text:gsub("^%)", "")
      if after ~= "" then out:insert(pandoc.Str(after)) end
      i = last + 1
    else
      out:insert(el)
      i = i + 1
    end
  end
  return out, aside
end
local function points_at(sentence)
  local found = nil
  for _, el in ipairs(sentence) do found = found or floating(el) end
  return found and not found:match("^sec") and found or nil
end
local function count(x)
  local _, n = str(x):gsub("%S+", "")
  return n
end
local leans = {}
for w in ("this these that those it they its their he she here there such both one some none however but and so also then still yet instead together holding"):gmatch("%S+") do leans[w] = true end
local function stands(sentence)
  local text = str(sentence)
  local first = (text:match("^%a+") or ""):lower()
  local second = (text:match("^%a+[ \t\r\n]+(%a+)") or ""):lower()
  if (first == "every" or first == "each" or first == "all" or first == "most" or first == "many") and (second == "one" or second == "of" or second == "were" or second == "are" or second == "had" or second == "have") then return false end
  for _, el in ipairs(sentence) do if el.t == "Cite" and not floating(el) then return false end end
  return #text <= 130 and count(sentence) > 3 and not leans[first] and not text:match(":$") and not points_at(sentence)
end
local function headed(sentence)
  local out = pandoc.Inlines({})
  for _, el in ipairs(sentence) do out:insert(el) end
  local last = out[#out]
  if last and last.t == "Str" then out[#out] = pandoc.Str((last.text:gsub("%.$", ""))) end
  return out
end

local function read(para)
  local all = {}
  for _, one in ipairs(sentences(para.content)) do
    local clean, aside = bare(one)
    all[#all + 1] = { words = clean, aside = aside, pointer = points_at(clean) }
  end
  return all
end
local function key(all)
  for i, s in ipairs(all) do
    local text = str(s.words)
    if not s.pointer and not text:match(":$") then
      local after = all[i + 1]
      if count(s.words) < 6 and after and not after.pointer and not str(after.words):match(":$") then
        if count(after.words) > 30 then return i + 1, after.words end
        local both = pandoc.Inlines({})
        both:extend(s.words)
        both:insert(pandoc.Space())
        both:extend(after.words)
        return i, both
      end
      return i, s.words
    end
  end
  return nil
end
local function headline(id, paras)
  for _, p in ipairs(paras) do
    for i, s in ipairs(p.all) do
      if s.aside[id] and stands(s.words) then return s.words, p, i end
      if s.pointer == id then
        local other = i == 1 and 2 or i - 1
        local near = p.all[other]
        if near and stands(near.words) then return near.words, p, other end
      end
    end
  end
  return nil
end

local function kind(b)
  local custom = b.attributes and b.attributes.__quarto_custom_type
  if custom == "FloatRefTarget" or b.t == "Div" and (b.classes:includes("folio-figure") or b.classes:includes("folio-table") or b.classes:includes("kable-table")) then return "float" end
  if b.t == "Table" or b.t == "Figure" then return "float" end
  if b.t == "Para" or b.t == "Plain" then
    if #b.content == 1 and b.content[1].t == "Image" then return "float" end
    for _, el in ipairs(b.content) do if el.t == "Math" and el.mathtype == "DisplayMath" then return "keep" end end
    return "text"
  end
  if b.t == "BulletList" or b.t == "OrderedList" then return "list" end
  if b.t == "HorizontalRule" or b.t == "Null" then return "drop" end
  if b.t == "Div" then
    if b.classes:includes("notes") then return "notes" end
    if b.classes:includes("cell") then
      local shows = false
      for _, c in ipairs(b.content) do if not (c.t == "CodeBlock" and c.classes:includes("cell-code")) then shows = true end end
      if #b.content == 0 then return "drop" end
      return shows and "cell" or "keep"
    end
  end
  return "keep"
end
local function names_of(block)
  local ids, table_too = {}, false
  local function look(b)
    if b.identifier and kinds[b.identifier:match("^(%a+)[%-:]") or ""] then ids[#ids + 1] = b.identifier end
    return nil
  end
  pandoc.Blocks({ block }):walk({ Div = look, Figure = look, Table = function(t) table_too = true return look(t) end, Image = look })
  return ids, table_too
end

local floats = {}
local CAPTION = 24
local function trimmed(all, from)
  local kept, used = pandoc.Inlines({}), 0
  for i = from, #all do
    local n = count(all[i])
    if used > 0 and used + n > CAPTION then return kept, true end
    if used > 0 then kept:insert(pandoc.Space()) end
    kept:extend(all[i])
    used = used + n
  end
  return kept, false
end
local function knitted(block)
  local found = nil
  pandoc.Blocks({ block }):walk({ Div = function(d)
    if found or not (d.classes:includes("folio-figure") or d.classes:includes("folio-table")) then return nil end
    found = { id = norm(d.identifier), title = "", kind = d.classes:includes("folio-table") and "Table" or "Figure" }
    for _, c in ipairs(d.content) do if c.t == "Div" and c.classes:includes("folio-caption") then found.title = str(c) found.words = c.content[1] and c.content[1].content end end
    return nil
  end, Table = function(t)
    if not found and #t.caption.long > 0 then
      local id, rest = str(t.caption.long):match("^%(\\?#(%a+:[^ \t\r\n%)]+)%)[ \t\r\n]*(.*)$")
      found = { id = norm(id or t.identifier), title = rest or str(t.caption.long), kind = "Table", words = pandoc.utils.blocks_to_inlines(t.caption.long) }
    end
    return nil
  end })
  return found
end
local function shortened(block, told)
  local function cut(blocks)
    local first = blocks[1]
    if not first or not first.content then return nil end
    local mark, words = pandoc.Inlines({}), pandoc.Inlines(first.content)
    local label, rest = nil, nil
    if words[1] and words[1].t == "Str" then label, rest = words[1].text:match("^(%(\\?#%a+:[^ \t\r\n%)]+%))(.*)$") end
    if label then
      mark:extend({ pandoc.Str(label), pandoc.Space() })
      if rest == "" then words:remove(1) else words[1] = pandoc.Str(rest) end
      if words[1] and gaps[words[1].t] then words:remove(1) end
    end
    local all = sentences(words)
    if #all < 2 then return nil end
    mark:extend((trimmed(all, told and 2 or 1)))
    blocks[1] = pandoc.Plain(mark)
    return blocks
  end
  return pandoc.Blocks({ block }):walk({
    Div = function(d) if d.classes:includes("folio-caption") then d.content = cut(d.content) or d.content return d end end,
    Table = function(t) if #t.caption.long > 0 then t.caption.long = cut(t.caption.long) or t.caption.long return t end end,
  })[1]
end
local function remember(f)
  floats[#floats + 1] = { id = f.identifier, title = f.caption_long and str(f.caption_long) or "", kind = f.type, words = f.caption_long and f.caption_long.content }
  return nil
end

local function slides(part, out, seen)
  local paras, items, lists, notes = {}, {}, {}, pandoc.Blocks({})
  for i, b in ipairs(part.blocks) do
    local k, before = kind(b), i > 1 and kind(part.blocks[i - 1])
    if k == "text" and (before == "float" or before == "cell") and str(b):match("^Notes?[.:]") then k = "remark" end
    if k == "remark" then notes:insert(b)
    elseif k == "text" then
      local p = { block = b, all = read(b) }
      local after = part.blocks[i + 1]
      p.leads = after and kind(after) == "list" and #p.all > 0 and p.all[#p.all].words or nil
      paras[#paras + 1] = p
      items[#items + 1] = { para = p }
    elseif k == "list" then items[#items + 1] = { list = b }
    elseif k == "notes" then notes:extend(b.content)
    elseif k == "cell" then
      local kept = b:clone()
      kept.content = b.content:filter(function(c) return not (c.t == "CodeBlock" and c.classes:includes("cell-code")) end)
      items[#items + 1] = { show = kept }
    elseif k == "float" then items[#items + 1] = { show = b }
    elseif k ~= "drop" then items[#items + 1] = { keep = b } end
  end

  local shows, used, said_too = {}, {}, {}
  for _, it in ipairs(items) do
    if it.show then
      seen.n = seen.n + 1
      local f = nil
      local ids, table_too = names_of(it.show)
      if not quarto then f = knitted(it.show)
      elseif it.show.t == "Div" and pandoc.utils.stringify(it.show) ~= "" or #ids > 0 then
        local nested = 0
        it.show:walk({ Div = function(d) if d.attributes.__quarto_custom_type == "FloatRefTarget" then nested = nested + 1 end return nil end })
        if it.show.attributes and it.show.attributes.__quarto_custom_type == "FloatRefTarget" then nested = 1 end
        if nested > 0 then
          f = floats[seen.float + 1]
          seen.float = seen.float + nested
        end
      end
      local title, from, at = nil, nil, nil
      local id = f and f.id or ids[1] and norm(ids[1])
      if id then title, from, at = headline(id, paras) end
      if from then used[from] = used[from] or {} used[from][at] = true end
      if not title and f and f.title ~= "" then
        local one = sentences(pandoc.Inlines(f.title))[1]
        if one and #str(one) <= 130 then
          title = one
          f.told = true
        end
      end
      if f and f.title ~= "" then
        if not quarto then it.show = shortened(it.show, f.told) end
        local words = f.words and pandoc.Inlines(f.words) or pandoc.Inlines(f.title)
        local all = sentences(words)
        local _, more = trimmed(all, f.told and #all > 1 and 2 or 1)
        if more then
          local whole = pandoc.Inlines({})
          for n, s in ipairs(all) do
            if n > 1 then whole:insert(pandoc.Space()) end
            whole:extend(s)
          end
          said_too[#said_too + 1] = { block = it.show, words = pandoc.Para(whole) }
        end
      end
      shows[#shows + 1] = { block = it.show, title = title and headed(title), id = id, table_too = table_too or f and f.kind == "Table", from = from }
    end
  end

  local body, bullets, total = pandoc.Blocks({}), pandoc.List({}), 0
  local function flush()
    if #bullets == 0 then return end
    if #bullets == 1 then body:insert(pandoc.Para(bullets[1]))
    else body:insert(pandoc.BulletList(bullets:map(function(x) return { pandoc.Plain(x) } end))) end
    bullets = pandoc.List({})
  end
  for _, it in ipairs(items) do
    if it.para then
      local at, words = key(it.para.all)
      if at and not (used[it.para] and used[it.para][at]) then bullets:insert(words) total = total + count(words) end
    elseif it.list then
      local lead = nil
      for i, o in ipairs(items) do if o == it and items[i - 1] and items[i - 1].para then lead = items[i - 1].para.leads end end
      flush()
      if lead and str(lead):match(":$") and not points_at(lead) then body:insert(pandoc.Para(lead)) end
      local list = it.list:clone()
      list.content = it.list.content:map(function(item)
        if count(item) <= 14 then return item end
        local first = item[1]
        if not first or not (first.t == "Para" or first.t == "Plain") then return item end
        local one = bare(sentences(first.content)[1])
        if #one == 1 and one[1].t == "Strong" and count(one) < 7 then one = headed(one[1].content) end
        return { pandoc.Plain(one) }
      end)
      body:insert(list)
      total = total + count(list)
    elseif it.keep then
      flush()
      body:insert(it.keep)
      total = total + 40
    end
  end
  flush()

  local said = {}
  local function speak(blocks) if #blocks > 0 then return pandoc.Div(blocks, pandoc.Attr("", { "notes" })) end end
  local function talk_of(show)
    local all = pandoc.Blocks({})
    for _, p in ipairs(paras) do
      local about = show == nil or p == show.from
      if show and show.id then for _, s in ipairs(p.all) do if s.aside[show.id] or s.pointer == show.id then about = true end end end
      if about and not said[p] then said[p] = true all:insert(p.block) end
    end
    return all
  end

  local only = #shows == 1 and #body > 0 and total <= (shows[1].table_too and 30 or 60)
  for _, b in ipairs(body) do if b.t ~= "Para" and b.t ~= "BulletList" then only = false end end
  for _, s in ipairs(shows) do
    s.notes = talk_of(s)
    for _, x in ipairs(said_too) do if x.block == s.block then s.notes:insert(x.words) end end
  end
  local lists_too = pandoc.Blocks({})
  for _, it in ipairs(items) do if it.list and count(it.list) > 40 then lists_too:insert(it.list) end end
  local rest = talk_of(nil)
  rest:extend(lists_too)
  rest:extend(notes)

  local head = part.head
  if part.level == 1 then
    out:insert(pandoc.Header(1, head.content, head.attr))
    if #body > 0 and not only and total <= 75 and #body <= 2 then
      local clean = true
      for _, b in ipairs(body) do if b.t ~= "Para" and b.t ~= "BulletList" then clean = false end end
      if clean then
        out:extend(body)
        local n = speak(rest)
        if n then out:insert(n) end
        body, rest = pandoc.Blocks({}), pandoc.Blocks({})
      end
    end
    head = pandoc.Header(2, head.content)
  else head = pandoc.Header(2, head.content, head.attr) end

  if #body > 0 and not only then
    out:insert(head)
    out:extend(body)
    local n = speak(rest)
    if n then out:insert(n) end
    rest = pandoc.Blocks({})
    head = pandoc.Header(2, head.content)
  elseif #body == 0 and #shows == 0 and part.level ~= 1 then
    out:insert(head)
    local n = speak(rest)
    if n then out:insert(n) end
  end
  for i, s in ipairs(shows) do
    local h = pandoc.Header(2, s.title or part.head.content, i == 1 and head.attr or pandoc.Attr(""))
    out:insert(h)
    if only then out:extend(body) end
    out:insert(s.block)
    if i == 1 then s.notes:extend(rest) end
    local n = speak(s.notes)
    if n then out:insert(n) end
  end
end

local talking = false
local function untold(f)
  if not talking or not f.caption_long or not f.caption_long.content then return nil end
  for _, x in ipairs(floats) do
    if x.id == f.identifier then
      local all = sentences(f.caption_long.content)
      if #all < 2 then return nil end
      f.caption_long.content = (trimmed(all, x.told and 2 or 1))
      return f
    end
  end
  return nil
end
local function talk(doc)
  if not short(doc.meta) then return nil end
  talking = true
  local least, tops = 9, 0
  for _, b in ipairs(doc.blocks) do if b.t == "Header" then least = math.min(least, b.level) end end
  for _, b in ipairs(doc.blocks) do if b.t == "Header" and b.level == least then tops = tops + 1 end end
  local deeper = 9
  for _, b in ipairs(doc.blocks) do if b.t == "Header" and b.level > least then deeper = math.min(deeper, b.level) end end
  local first = nil
  for _, b in ipairs(doc.blocks) do if not first and kind(b) ~= "drop" then first = b end end
  local again = first and first.t == "Header" and first.level == least and (not doc.meta.title or str(first) == str(doc.meta.title))
  if tops == 1 and deeper < 9 and again then
    least = deeper
    for i, b in ipairs(doc.blocks) do if b == first then doc.blocks:remove(i) break end end
  end
  local parts, now = {}, nil
  local function open(level, head) now = { level = level, head = head, blocks = {} } parts[#parts + 1] = now end
  for _, b in ipairs(doc.blocks) do
    if b.t == "Header" then
      if b.level < least then open(2, b) else open(b.level == least and 1 or 2, b) end
    else
      if not now then
        if kind(b) ~= "drop" then open(2, pandoc.Header(2, doc.meta.title and pandoc.Inlines(str(doc.meta.title)) or "")) end
      end
      if now then now.blocks[#now.blocks + 1] = b end
    end
  end
  local out, seen, plain = pandoc.Blocks({}), { n = 0, float = 0 }, true
  for _, p in ipairs(parts) do if p.level == 2 then plain = false end end
  for _, p in ipairs(parts) do
    local refs = false
    for _, b in ipairs(p.blocks) do if b.t == "Div" and b.identifier == "refs" then refs = true end end
    if refs then
      out:insert(pandoc.Header(2, p.head.content, p.head.attr))
      for _, b in ipairs(p.blocks) do out:insert(b) end
    else slides(p, out, seen) end
  end
  doc.blocks = out
  return doc
end

local function deck(meta)
  quarto.doc.include_text("in-header", string.format([[
<script>(function(){var m="%s";if(m==="auto")m=matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light";document.documentElement.dataset.mode=m;})();</script>
]], mode_of(meta)))
  literata()
end
local numbered = { nte = true, tip = true, wrn = true, imp = true, cau = true }
local word_ids = pandoc.List({})
local function word_note(c)
  local id, title = c.attr and c.attr.identifier or "", c.title and quarto.utils.as_inlines(c.title)
  if numbered[id:match("^(%a+)%-") or ""] then
    word_ids:insert(id)
    return nil
  end
  if not title or #title == 0 then
    local name = param and param("callout-" .. c.type .. "-title") or c.type:sub(1, 1):upper() .. c.type:sub(2)
    title = pandoc.Inlines({ pandoc.Str(name) })
  end
  local body = pandoc.Blocks({ pandoc.Plain(title) })
  body:extend(quarto.utils.as_blocks(c.content))
  return pandoc.Div(body, pandoc.Attr(id, { "folio-note" }, { kind = c.type, icon = tostring(c.icon ~= false) }))
end
if FORMAT:match("docx") then
  local own = tostring(PANDOC_WRITER_OPTIONS.reference_doc or ""):gsub("\\", "/")
  if not own:match("folio/folio%.docx$") then return {} end
  local function pass_side(f)
    local own = f.attributes["fig-align"]
    if not own then return nil end
    local content = f.t == "Figure" and f.content or pandoc.Blocks(quarto.utils.as_blocks(f.content))
    f.content = content:walk({ Image = function(i)
      if i.attributes["fig-align"] then return nil end
      i.attributes["fig-align"] = own
      return i
    end })
    return f
  end
  local function tell_side(i)
    i.attributes["folio-side"] = side_of(i)
    return i
  end
  return { { Callout = word_note }, { FloatRefTarget = pass_side, Figure = pass_side }, { Image = tell_side }, { Meta = function(m)
    m["folio-ids"] = word_ids
    if m["link-citations"] == nil then m["link-citations"] = true end
    return m
  end } }
end
local words_for = pandoc.List({ "figure", "fig.", "table", "tab.", "equation", "eq." })
local function cited(inlines)
  local out, touched = pandoc.Inlines({}), false
  for _, el in ipairs(inlines) do
    local head, id, tail = nil, nil, nil
    if el.t == "Str" then head, id, tail = el.text:match("^(.-)\\?@ref%((%a+:[^)]+)%)(.*)$") end
    if not id then out:insert(el)
    else
      touched = true
      local gap, word = out[#out], out[#out - 1]
      if head == "" and gap and gaps[gap.t] and word and word.t == "Str" then
        local open, name = word.text:match("^(%p*)(%a+%.?)$")
        if name and words_for:includes(name:lower()) then
          out:remove(#out)
          out:remove(#out)
          if open ~= "" then out:insert(pandoc.Str(open)) end
        end
      elseif head ~= "" then out:insert(pandoc.Str(head)) end
      out:insert(pandoc.Cite({ pandoc.Str("@" .. id) }, { pandoc.Citation(id, "AuthorInText") }))
      if tail ~= "" then out:insert(pandoc.Str(tail)) end
    end
  end
  return touched and out or nil
end
if FORMAT:match("revealjs") and not quarto then return { { Inlines = cited }, { Pandoc = talk } } end
if FORMAT:match("revealjs") then return { { Meta = deck }, { FloatRefTarget = remember }, { Pandoc = talk }, { FloatRefTarget = untold }, { FloatRefTarget = described }, { Figure = anchored } } end
if quarto and quarto.doc.is_format("html") then return { { Meta = web }, { FloatRefTarget = described }, { Figure = anchored } } end
return {}
