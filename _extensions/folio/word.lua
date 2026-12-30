local options = PANDOC_WRITER_OPTIONS or {}
local from = tostring(options.reference_doc or ""):gsub("\\", "/")
if not FORMAT:match("docx") or not from:match("folio/folio%.docx$") then return {} end

local str, List = pandoc.utils.stringify, pandoc.List
local NBSP = "\u{a0}"
local WIDE, PAGE = 9070, 9.72

local function squash(text) return (text:gsub("[ \t\r\n]+", " "):gsub("^ ", ""):gsub(" $", "")) end
local function ending(text, last) return text:sub(-#last) == last and text:sub(1, -#last - 1) or nil end
local function esc(text)
  if not utf8.len(text) then text = text:gsub("[\128-\255]+", function(bytes) return utf8.len(bytes) and bytes or "" end) end
  text = text:gsub("[%z\1-\8\11\12\14-\31\127]", ""):gsub("\u{fffe}", ""):gsub("\u{ffff}", "")
  return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end
local function raw(text) return pandoc.RawBlock("openxml", text) end
local function inline(text) return pandoc.RawInline("openxml", text) end
local function named(style) return pandoc.Attr("", {}, { ["custom-style"] = style }) end
local function styled(style, content) return pandoc.Div(content, named(style)) end
local function marked(style, content) return pandoc.Span(content, named(style)) end
local function run(text, style)
  return inline("<w:r>" .. (style and '<w:rPr><w:rStyle w:val="' .. style .. '"/></w:rPr>' or "") .. '<w:t xml:space="preserve">' .. esc(text) .. "</w:t></w:r>")
end
local function field(code, shown, whole)
  local function part(x) return "<w:r>" .. x .. "</w:r>" end
  local open = part('<w:fldChar w:fldCharType="begin"/>') .. part('<w:instrText xml:space="preserve"> ' .. esc(code) .. " </w:instrText>") .. part('<w:fldChar w:fldCharType="separate"/>')
  local close = part('<w:fldChar w:fldCharType="end"/>')
  if whole then return inline(open .. part("<w:t>" .. esc(shown) .. "</w:t>") .. close) end
  return open, close
end
local TAB = inline("<w:r><w:tab/></w:r>")
local function finish(style, points)
  return raw('<w:p><w:pPr><w:pStyle w:val="' .. (style or "TableEnd") .. '"/>' .. (points and string.format('<w:spacing w:line="%d" w:lineRule="exact"/>', math.floor(points * 20 + .5)) or "") .. "</w:pPr></w:p>")
end

local WORDS = { mc = "http://schemas.openxmlformats.org/markup-compatibility/2006", wps = "http://schemas.microsoft.com/office/word/2010/wordprocessingShape",
  wp = "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing", a = "http://schemas.openxmlformats.org/drawingml/2006/main", w15 = "http://schemas.microsoft.com/office/word/2012/wordml" }
local NAMES, drawn = "", 70000
for _, k in ipairs({ "mc", "wps", "wp", "a", "w15" }) do NAMES = NAMES .. " xmlns:" .. k .. '="' .. WORDS[k] .. '"' end
local LINE, CHIP, ground = "E2E2E2", "7E7E7B", "FFFFFF"
local function emu(points) return string.format("%d", math.floor(points * 12700 + .5)) end
local function solid(colour) return colour and '<a:solidFill><a:srgbClr val="' .. colour .. '"/></a:solidFill>' or "<a:noFill/>" end
local function drawing(s)
  drawn = drawn + 1
  local size = 'cx="' .. emu(s.w) .. '" cy="' .. emu(s.h) .. '"'
  local open, close = '<wp:inline distT="0" distB="0" distL="0" distR="0">', "</wp:inline>"
  if s.place then
    open = '<wp:anchor distT="0" distB="0" distL="0" distR="0" simplePos="0" relativeHeight="' .. 251660288 + drawn * 64 ..
      '" behindDoc="0" locked="1" layoutInCell="1" allowOverlap="1"><wp:simplePos x="0" y="0"/>' .. s.place
    close = "</wp:anchor>"
  end
  return "<w:drawing>" .. open .. "<wp:extent " .. size .. '/><wp:effectExtent l="0" t="0" r="0" b="0"/>' ..
    (s.place and "<wp:wrapNone/>" or "") .. '<wp:docPr id="' .. drawn .. '" name="' .. s.name .. '"/><wp:cNvGraphicFramePr/><a:graphic><a:graphicData uri="' .. WORDS.wps .. '"><wps:wsp>' ..
    (s.words and '<wps:cNvSpPr txBox="1"/>' or "<wps:cNvSpPr/>") .. "<wps:spPr><a:xfrm" .. (s.turn or "") .. '><a:off x="0" y="0"/><a:ext ' .. size ..
    "/></a:xfrm>" .. (s.round and '<a:prstGeom prst="roundRect"><a:avLst><a:gd name="adj" fmla="val ' .. math.floor(s.round / s.h * 100000) .. '"/></a:avLst></a:prstGeom>' or
    '<a:custGeom><a:avLst/><a:gdLst>' .. (s.guides or "") .. '</a:gdLst><a:ahLst/><a:cxnLst/><a:rect l="l" t="t" r="r" b="b"/><a:pathLst>' .. s.paths .. "</a:pathLst></a:custGeom>") .. solid(s.fill) .. (s.line and '<a:ln w="' .. emu(s.thick) .. '">' .. solid(s.line) .. "</a:ln>" or "<a:ln><a:noFill/></a:ln>") .. "</wps:spPr>" ..
    (s.words and "<wps:txbx><w:txbxContent>" .. s.words .. "</w:txbxContent></wps:txbx>" or "") .. (s.body or "<wps:bodyPr/>") ..
    "</wps:wsp></a:graphicData></a:graphic>" .. close .. "</w:drawing>"
end
local function shape(s, growing)
  return "<w:r><mc:AlternateContent" .. NAMES .. ">" .. (growing and '<mc:Choice Requires="wps w15">' .. drawing(growing) .. "</mc:Choice>" or "") ..
    '<mc:Choice Requires="wps">' .. drawing(s) .. "</mc:Choice>" .. (s.plain and "<mc:Fallback>" .. s.plain .. "</mc:Fallback>" or "") .. "</mc:AlternateContent></w:r>"
end
local function point(x, y) return '<a:pt x="' .. x .. '" y="' .. y .. '"/>' end
local function to(x, y) return "<a:lnTo>" .. point(x, y) .. "</a:lnTo>" end
local function bend(r, from, turn) return '<a:arcTo wR="' .. r .. '" hR="' .. r .. '" stAng="' .. from .. '" swAng="' .. turn .. '"/>' end
local function corner(top, left, c)
  local w, h, r, out, over = emu(c.r + 1), emu(c.r + 1 + c.tail), emu(c.r), emu(1), emu(1)
  local size = '<a:path w="' .. w .. '" h="' .. h .. '"'
  local paths = size .. ' stroke="0"><a:moveTo>' .. point(0, 0) .. "</a:moveTo>" .. to(w, 0) .. to(w, over) .. bend(r, 16200000, -5400000) .. to(0, emu(c.r + 1)) .. "<a:close/></a:path>"
  if c.line then paths = paths .. size .. ' fill="none"><a:moveTo>' .. point(w, over) .. "</a:moveTo>" .. bend(r, 16200000, -5400000) .. to(out, h) .. "</a:path>" end
  local across = left and '<wp:positionH relativeFrom="column"><wp:posOffset>' .. emu(-c.inset - 1.1) or
    '<wp:positionH relativeFrom="' .. (c.inset > 0 and "character" or "rightMargin") .. '"><wp:posOffset>' .. emu(-c.r + (c.shift or 0))
  local y = top and -(c.top or c.up) - 1 or c.foot + c.up - c.r - c.tail
  return shape({ name = "Corner", w = c.r + 1, h = c.r + 1 + c.tail, paths = paths, fill = ground, line = c.line, thick = .5,
    turn = (left and "" or ' flipH="1"') .. (top and "" or ' flipV="1"'),
    place = across .. '</wp:posOffset></wp:positionH><wp:positionV relativeFrom="paragraph"><wp:posOffset>' .. emu(y) .. "</wp:posOffset></wp:positionV>" })
end
local function edge(style, top, c)
  return '<w:p><w:pPr><w:pStyle w:val="' .. style .. '"/>' .. (c.own and '<w:spacing w:line="' .. string.format("%d", c.foot * 20) .. '" w:lineRule="exact"/>' or "") .. "</w:pPr>" .. corner(top, true, c) .. corner(top, false, c) .. "</w:p>"
end
local BOX_EDGE = { r = 7, inset = 13, up = .25, tail = .4, foot = 1, line = LINE }
local CODE_EDGE = { r = 4, inset = 9, up = .25, tail = .4, foot = 4, line = LINE }
local CARD_EDGE = { r = 9.5, inset = 0, up = .6, top = -.2, shift = -.3, tail = 0, foot = 18.35 }
local SHORT_EDGE = { r = 9.5, inset = 0, up = .6, top = -.2, shift = -.3, tail = 0, foot = 8.2, own = true }
local function rounded(w, h, r, more)
  local function on(x, y) return to(emu(x), emu(y)) end
  local round = emu(r)
  return '<a:path w="' .. emu(w) .. '" h="' .. emu(h) .. '"' .. (more or "") .. "><a:moveTo>" .. point(0, round) .. "</a:moveTo>" .. bend(round, 10800000, 5400000) .. on(w - r, 0) ..
    bend(round, 16200000, 5400000) .. on(w, h - r) .. bend(round, 0, 5400000) .. on(r, h) .. bend(round, 5400000, 5400000) .. "<a:close/></a:path>"
end
local function tick(done)
  local paths = rounded(8.2, 8.2, 1.8, ' fill="none"')
  if done then
    paths = paths .. '<a:path w="' .. emu(8.2) .. '" h="' .. emu(8.2) .. '" stroke="0">'
    for i, p in ipairs({ { 1.9, 4.4 }, { 2.6, 3.7 }, { 3.6, 4.7 }, { 5.7, 2.1 }, { 6.4, 2.7 }, { 3.7, 6.1 } }) do
      paths = paths .. (i == 1 and "<a:moveTo>" .. point(emu(p[1]), emu(p[2])) .. "</a:moveTo>" or to(emu(p[1]), emu(p[2])))
    end
    paths = paths .. "<a:close/></a:path>"
  end
  return (shape({ name = done and "Done" or "Not done", w = 8.2, h = 8.2, paths = paths, fill = "0E0E0C", line = "6B6B66", thick = .6, plain = "<w:t>" .. (done and "☒" or "☐") .. "</w:t>" })
    :gsub("^<w:r>", '<w:r><w:rPr><w:position w:val="-2"/></w:rPr>'))
end

local function blocks_of(x)
  local kind = pandoc.utils.type(x)
  if kind == "Blocks" then return x end
  if kind == "Inlines" then return pandoc.Blocks({ pandoc.Para(x) }) end
  if kind == "Block" then return pandoc.Blocks({ x }) end
  return pandoc.Blocks(x)
end
local function inlines_of(x)
  local kind = pandoc.utils.type(x)
  if kind == "Inlines" then return x end
  if kind == "Blocks" then return pandoc.utils.blocks_to_inlines(x) end
  return pandoc.Inlines(str(x))
end

local look
local room, small, parted = WIDE / 1440, false, false
local depth, shift, size, voice = 0, 0, 10, nil
local function deep(blocks, width)
  local held = room
  room = width or room
  local out = pandoc.Blocks(blocks):walk(look)
  room = held
  return out
end
local function within(blocks, width, points, style)
  local held = { depth, shift, size, voice }
  depth, shift, size, voice = 0, 0, points or size, style or voice
  local out = deep(blocks, width)
  depth, shift, size, voice = table.unpack(held, 1, 4)
  return out
end

local function blank(b)
  if b.t ~= "Para" then return false end
  for _, x in ipairs(b.content) do
    if x.t ~= "Space" and x.t ~= "SoftBreak" and not (x.t == "Str" and squash(x.text:gsub(NBSP, "")) == "") then return false end
  end
  return true
end
local function coded(b) return b.t == "CodeBlock" and (#b.classes > 0 or #b.attributes > 0) end
local function starts(b)
  if not b then return false end
  if b.t == "RawBlock" then return b.text:match("^[ \t\r\n]*<w:tbl[ >]") ~= nil end
  if b.t == "Table" then return #b.caption.long == 0 end
  if coded(b) then return true end
  if b.t ~= "Div" then return false end
  if b.classes:includes("folio-note") or b.classes:includes("docx-callout") or b.classes:includes("columns") then return true end
  return starts(b.content[1])
end
local function ends(b)
  if not b then return false end
  if b.t == "RawBlock" then return b.text:match("</w:tbl>[ \t\r\n]*$") ~= nil end
  if b.t == "Table" or coded(b) then return true end
  if b.t ~= "Div" then return false end
  if b.classes:includes("folio-note") or b.classes:includes("docx-callout") or b.classes:includes("columns") then return true end
  return ends(b.content[#b.content])
end
local function kind_at_end(b)
  if b.t == "Div" then
    if b.classes:includes("folio-note") or b.classes:includes("docx-callout") then return "box" end
    return b.content[#b.content] and kind_at_end(b.content[#b.content]) or ""
  end
  return coded(b) and "code" or "table"
end
local function kind_at_start(b)
  if b.t == "Div" then
    if b.classes:includes("folio-note") or b.classes:includes("docx-callout") then return "box" end
    return b.content[1] and kind_at_start(b.content[1]) or ""
  end
  return coded(b) and "code" or "table"
end
local function displayed(p)
  local one = #p.content == 1 and p.content[1]
  if one and one.t == "Span" and #one.content == 1 then one = one.content[1] end
  return one and one.t == "Math" and one.mathtype == "DisplayMath"
end
local AFTER = { box = 4, code = 10.5, table = 4.7 }
local APART = { code = { code = 2.8, box = 5.3, table = 5.8 }, box = { table = 5.5 }, table = { table = 5.3, code = 5.2 } }
local BEFORE = { 32.65, 23.5, 14.85, 12, 15, 15 }
local HIGHER = {
  Header = { 0, 3.2, 1 }, BlockQuote = { 3.3, 1.7, 2.8 }, table = { 0, 3.2, 4.6 }, box = { 0, 3, 4 }, code = { 0, 3.5, 4.5 },
  output = { 1.2, .5, 1.5 }, picture = { 5.7, 4.3, 5.3 }, float = { -1.8, -3.2, -3.2 },
}
local function closed(blocks)
  blocks = pandoc.Blocks(blocks)
  local last = blocks[#blocks]
  if not last or ends(last) or last.t == "RawBlock" and not last.text:match("</w:p>$") then blocks:insert(finish()) end
  return blocks
end

local function grid(style, widths, rows, whole, gap)
  local total, out, indent = 0, pandoc.Blocks({}), shift > 0 and math.floor(shift * 20 + .5)
  for _, w in ipairs(widths) do total = total + w end
  local open = '<w:tbl><w:tblPr><w:tblStyle w:val="' .. style .. '"/>' .. (indent and string.format('<w:tblW w:w="%d" w:type="dxa"/><w:tblInd w:w="%d" w:type="dxa"/>', math.floor(room * 1440), indent) or
    '<w:tblW w:w="5000" w:type="pct"/>') .. '<w:tblLayout w:type="fixed"/>' ..
    '<w:tblLook w:val="0000" w:firstRow="0" w:lastRow="0" w:firstColumn="0" w:lastColumn="0" w:noHBand="0" w:noVBand="0"/></w:tblPr><w:tblGrid>'
  for _, w in ipairs(widths) do open = open .. '<w:gridCol w:w="' .. math.floor(w * room * 1440 / total) .. '"/>' end
  open = open .. "</w:tblGrid>"
  for r, row in ipairs(rows) do
    open = open .. "<w:tr>" .. (whole and "<w:trPr><w:cantSplit/></w:trPr>" or "")
    for c, cell in ipairs(row) do
      local sides = gap and #row > 1 and string.format('<w:tcMar><w:left w:w="%d" w:type="dxa"/><w:right w:w="%d" w:type="dxa"/></w:tcMar>',
        gap * 1440 * (c - 1) // #row, gap * 1440 * (#row - c) // #row) or ""
      out:insert(raw(open .. '<w:tc><w:tcPr><w:tcW w:w="' .. math.floor(5000 * widths[c] / total) .. '" w:type="pct"/>' .. sides .. '</w:tcPr>'))
      out:extend(closed(cell))
      open = "</w:tc>"
    end
    open = open .. "</w:tr>"
  end
  out:insert(raw(open .. "</w:tbl>"))
  return out
end

local function size_of(src)
  local ok, _, data = pcall(pandoc.mediabag.fetch, src)
  if not ok or not data then return nil end
  local function number(at, n)
    local v = 0
    for i = at, at + n - 1 do v = v * 256 + (data:byte(i) or 0) end
    return v
  end
  if data:sub(1, 8) == "\137PNG\r\n\26\n" then
    local dpi, at = 96, data:find("pHYs", 1, true)
    if at and at < 4096 and data:byte(at + 12) == 1 and number(at + 4, 4) > 0 then dpi = number(at + 4, 4) * .0254 end
    return number(17, 4) / dpi, number(21, 4) / dpi
  end
  if data:sub(1, 3) == "\255\216\255" then
    local at, dpi = 3, 96
    while at < #data do
      local kind, length = data:byte(at + 1), number(at + 2, 2)
      if kind == 0xE0 and data:sub(at + 4, at + 7) == "JFIF" and data:byte(at + 11) == 1 and number(at + 12, 2) > 0 then dpi = number(at + 12, 2) end
      if kind and kind >= 0xC0 and kind <= 0xCF and kind ~= 0xC4 and kind ~= 0xC8 and kind ~= 0xCC then
        return number(at + 7, 2) / dpi, number(at + 5, 2) / dpi
      end
      if not kind or length < 2 then return nil end
      at = at + 2 + length
    end
  end
end
local units = { px = 1 / 96, ["in"] = 1, cm = 1 / 2.54, mm = 1 / 25.4, pt = 1 / 72, pc = 1 / 6, [""] = 1 / 96 }
local function inches(text)
  if not text then return nil end
  local n, unit = text:match("^[ \t\r\n]*([%d.]+)[ \t\r\n]*(%a*%%?)[ \t\r\n]*$")
  if unit == "%" then return tonumber(n) / 100 * room end
  return n and units[unit] and tonumber(n) * units[unit]
end
local function picture(i, alt)
  if #i.caption == 0 then
    local words = i.attributes["fig-alt"] or i.attributes.alt or alt
    if words and words ~= "" then i.caption = pandoc.Inlines({ pandoc.Str(words) }) end
  elseif i.attributes["fig-alt"] then
    i.caption = pandoc.Inlines({ pandoc.Str(i.attributes["fig-alt"]) })
  end
  local own_w, own_h = size_of(i.src)
  local w, h = inches(i.attributes.width), inches(i.attributes.height)
  if own_w and own_h > 0 and own_w > 0 then
    if w and not h then h = w * own_h / own_w elseif h and not w then w = h * own_w / own_h elseif not w then w, h = own_w, own_h end
  end
  if not w then return i end
  local share = math.min(1, room / w, h and PAGE * .8 / h or 1)
  i.attributes.width = string.format("%.3fin", w * share)
  i.attributes.height = h and string.format("%.3fin", h * share) or nil
  return i
end
local function pictures_only(content)
  local any = false
  for _, x in ipairs(content) do
    local inside = x.t == "Link" and #x.content == 1 and x.content[1] or x
    if inside.t == "Image" then any = true
    elseif x.t ~= "Space" and x.t ~= "SoftBreak" and not (x.t == "RawInline" and x.format ~= "openxml") and not (x.t == "Str" and x.text == NBSP) then return false end
  end
  return any
end

local function side_in(content)
  local side
  content:walk({ Image = function(i) side = side or i.attributes["folio-side"] or i.attributes["fig-align"] end })
  return (side == "center" or side == "right") and side or nil
end
local function put_on(side, d)
  d.attributes["folio-side"] = side
  return d
end
local function own_paragraph(style, ppr, words)
  local out = pandoc.Inlines({ inline("-->") })
  out:extend(words)
  out:insert(inline("</w:p><!--"))
  return { raw('<w:p><w:pPr><w:pStyle w:val="' .. style .. '"/>' .. ppr .. "</w:pPr><!--"), pandoc.Para(out), raw("-->") }
end

local floats = { fig = List({}), tbl = List({}) }
local ABBR = { "%.[a-z]%.$", " st%.$" }
for name in ("vs cf ca al approx dr mr mrs ms prof no nos fig figs eq vol pp p sec"):gmatch("%a+") do ABBR[#ABBR + 1] = "[ (]" .. name .. "%.$" end
local function first_sentence(text)
  local at = 1
  while true do
    local a, b = text:find("[.!?][\"')%]]* ", at)
    if not a then break end
    local head, rest = text:sub(1, b - 1), text:sub(b + 1)
    local short = rest:match("^[a-z]")
    for _, p in ipairs(ABBR) do short = short or (" " .. head:lower()):match(p) end
    if not short then return ending(head, ".") or head end
    at = b + 1
  end
  local stop = text:find("。", 1, true)
  if stop then return text:sub(1, stop - 1) end
  return ending(text, ".") or text
end
local function labelled(text)
  local a, b = text:find(NBSP, 1, true)
  if not a or a == 1 or text:sub(1, a - 1):find("[0-9]") then return nil end
  return text:sub(1, a - 1), text:sub(b + 1)
end
local listed, marks = {}, 0
local function new_mark()
  marks = marks + 1
  return string.format("_Toc%09d", 700000000 + marks)
end
local function bookmark(name, words)
  local id = tostring(100000 + tonumber(name:sub(-6)))
  local out = pandoc.Inlines({ inline('<w:bookmarkStart w:id="' .. id .. '" w:name="' .. name .. '"/>') })
  out:extend(words)
  out:insert(inline('<w:bookmarkEnd w:id="' .. id .. '"/>'))
  return out
end
local function goes_to(name, words)
  local out = pandoc.Inlines({ inline('<w:hyperlink w:anchor="' .. name .. '" w:history="1">') })
  out:extend(words)
  out:insert(inline("</w:hyperlink>"))
  return out
end

local function without_sources(content)
  local words = str(pandoc.Inlines(content):walk({ Cite = function(c) if c.citations[1] and tostring(c.citations[1].mode) ~= "AuthorInText" then return {} end end }))
  return (squash(words):gsub(" ([.,;:])", "%1"))
end
local function caption(style, content, kind)
  content = pandoc.Inlines(content)
  local text, used, entry = "", false, nil
  for i, x in ipairs(content) do
    if x.t ~= "Str" then break end
    text = text .. x.text
    local word, after = labelled(text)
    local no, tail = (after or ""):match("^([0-9]+)([:.]?)$")
    if no and (tail ~= "" or not content[i + 1] or content[i + 1].t ~= "Str") then
      used = true
      local rest = pandoc.Inlines({})
      for k = i + 1, #content do rest:insert(content[k]) end
      if kind then entry = { label = word .. NBSP .. no, title = first_sentence(without_sources(rest)) } end
      content = pandoc.Inlines({ run(word .. NBSP), word:match("^[%a\128-\255]+$") and field("SEQ " .. word .. " \\* ARABIC", no, true) or run(no), run(tail) })
      content:extend(rest)
      break
    end
  end
  if kind and not used then
    local whole = without_sources(content)
    local word, after = labelled(whole)
    local no, title = (after or ""):match("^([0-9A-Za-z.]*[0-9A-Za-z])[:.]? (.*)$")
    if not no then
      word, no, title = whole:match("^(%a+%.?) ([0-9A-Za-z.]*[0-9][0-9A-Za-z]*) ?[:.] (.*)$")
      if not ({ ["Figure"] = true, ["Table"] = true, ["Fig"] = true, ["Fig."] = true })[word or ""] then no = nil end
    end
    if no then entry = { label = word .. NBSP .. no, title = first_sentence(title), own = true }
    elseif whole ~= "" then entry = { label = kind == "tbl" and "Table" or "Figure", title = first_sentence(whole), own = true } end
  end
  if entry then
    entry.mark = new_mark()
    floats[kind]:insert(entry)
    content = bookmark(entry.mark, content)
  end
  if parted and not used and style == "Image Caption" then style = "Part Caption" end
  return styled(style, { pandoc.Para(content) })
end

local function told(p)
  local head = (p.t == "Para" or p.t == "Plain") and p.content[1]
  if not head or head.t ~= "RawInline" or not head.text:match('w:pStyle w:val="ImageCaption"') then return nil end
  local out = pandoc.Inlines(p.content)
  out:remove(1)
  return out
end
local KINDS = { fig = "fig", tbl = "tbl", tab = "tbl" }
local function float(d, part)
  local id = d.identifier
  local kind = KINDS[id:match("^(%a+)[%-:]") or ""]
  local words, body, at = nil, pandoc.Blocks({}), nil
  for _, b in ipairs(d.content) do
    local found = told(b) or b.t == "Div" and b.classes:includes("folio-caption") and inlines_of(b.content)
    if found and not words then words, at = found, #body + 1 else body:insert(b) end
  end
  local alt = d.attributes["fig-alt"]
  if not alt and words then
    alt = squash(str(words))
    local _, after = labelled(alt)
    alt = after and after:match("^[0-9A-Za-z.]*[0-9A-Za-z][:.]? (.*)$") or alt
  end
  local top = words and at == 1 and #body > 0
  if d.classes:includes("folio-tbl") then kind = "tbl" elseif d.classes:includes("folio-fig") then kind = "fig" end
  local style = part and "Part Caption" or top and "Table Caption" or "Image Caption"
  local side = d.attributes["fig-align"] or side_in(d.content)
  side = (side == "center" or side == "right") and side or nil
  local cap = words and caption(style, words:walk(look), not part and kind or nil)
  if cap and side and not top then put_on(side, cap) end
  local held = pandoc.Blocks({})
  for _, b in ipairs(body) do
    if b.t == "Plain" and pictures_only(b.content) then b = pandoc.Para(b.content) end
    held:insert(b)
  end
  if alt then held = held:walk({ Image = function(i) if #i.caption == 0 and not i.attributes["fig-alt"] and not i.attributes.alt then i.attributes.alt = alt return i end end }) end
  body = deep(held)
  if cap and not top then
    body = body:map(function(b)
      if b.t == "Div" and b.attributes["custom-style"] == "Figure" then b.attributes["custom-style"] = "Captioned Figure" end
      if side and b.t == "Div" and (b.attributes["custom-style"] or ""):match("Figure$") then put_on(side, b) end
      return b
    end)
  end
  local out = pandoc.Blocks({})
  if cap and top then out:insert(cap) end
  out:extend(body)
  if cap and not top then out:insert(cap) end
  if cap and top and not part and ends(out[#out]) then out:insert(finish(nil, 7.1)) end
  return pandoc.Div(out, pandoc.Attr(id))
end

local function lone(t)
  if #t.head.rows > 0 or #t.bodies ~= 1 or #t.bodies[1].body ~= 1 or #t.bodies[1].body[1].cells ~= 1 then return nil end
  local cell = t.bodies[1].body[1].cells[1].contents
  return #cell == 1 and cell[1].t == "Div" and cell[1] or nil
end
local function layout(t)
  if t.t ~= "Table" or #t.head.rows > 0 or #t.bodies ~= 1 then return nil end
  local cells, across = List({}), 0
  for _, r in ipairs(t.bodies[1].body) do
    across = math.max(across, #r.cells)
    for _, c in ipairs(r.cells) do
      local d = #c.contents == 1 and c.contents[1]
      if not d or d.t ~= "Div" or not (d.attributes["layout-align"] or d.attributes.width or d.classes:includes("quarto-layout-cell-subref")) then return nil end
      cells:insert(d)
    end
  end
  return #cells > 0 and cells or nil, across
end
local GAP = .22
local function side_by_side(cells, across)
  local kept, shares = List({}), List({})
  for _, d in ipairs(cells) do
    if pandoc.Blocks(d.content):find_if(function(b) return not blank(b) end) then kept:insert(d) end
  end
  if #kept == 0 then return pandoc.Blocks({}) end
  across = math.max(1, math.min(across, #kept))
  for c = 1, across do
    local share = kept[c].attributes.width and tonumber((kept[c].attributes.width:match("^([%d.]+)%%$")))
    shares:insert(share or 100 / across)
  end
  local total = 0
  for _, s in ipairs(shares) do total = total + s end
  local rows, row = {}, nil
  for i, d in ipairs(kept) do
    local c = (i - 1) % across + 1
    if c == 1 then
      row = {}
      rows[#rows + 1] = row
    end
    local width = room * shares[c] / total - (across > 1 and GAP * (across - 1) / across or 0)
    local inside, plain = pandoc.Blocks({}), pandoc.Blocks({})
    local function settle()
      local had = parted
      parted = true
      if #plain > 0 then inside:extend(within(plain, width)) end
      parted = had
      plain = pandoc.Blocks({})
    end
    for _, b in ipairs(d.content) do
      local own = b.t == "Table" and lone(b)
      if own then
        settle()
        local held = room
        room = width
        inside:insert(float(own, true))
        room = held
      else plain:insert(b) end
    end
    settle()
    row[c] = inside
  end
  while row and #row < across do row[#row + 1] = pandoc.Blocks({}) end
  return grid("Columns", shares, rows, true, GAP)
end
local function panel(d)
  local cells, across, words, rest = List({}), 0, nil, pandoc.Blocks({})
  for _, b in ipairs(d.content) do
    local found, wide = layout(b)
    if found then
      cells:extend(found)
      across = math.max(across, wide)
    elseif told(b) then words = told(b)
    elseif b.t ~= "RawBlock" and not blank(b) then rest:insert(b) end
  end
  if #cells == 0 then return nil end
  local out = side_by_side(cells, across)
  out:extend(deep(rest))
  if words then
    local kind = KINDS[d.identifier:match("^(%a+)%-") or ""]
    local top = kind == "tbl"
    out:insert(top and 1 or #out + 1, caption(top and "Table Caption" or "Image Caption", words:walk(look), kind))
  end
  return pandoc.Div(out, pandoc.Attr(d.identifier))
end

local signs = { "<", ">", "≤", "≥", "~", "±", "+", "-", "−" }
local function numeric(text)
  for _, s in ipairs(signs) do
    if text:sub(1, #s) == s then text = text:sub(#s + 1):gsub("^[ \t\r\n]+", "") break end
  end
  text = text:gsub("[ \t\r\n]*%%$", ""):gsub("[eE][+-]?%d+$", ""):gsub("[eE]−%d+$", "")
  return text:match("^%d[%d.,]*$") ~= nil or text:match("^%.%d+$") ~= nil
end
local WIDTHS = {}
for w in ("28 29 47 63 64 98 64 30 36 36 50 66 29 46 29 36 63 41 61 62 65 59 62 57 62 62 29 30 66 66 66 51 97 69 65 73 72 60 59 75 74 27 57 67 57 90 75 76 64 76 64 64 65 74 69 99 68 68 63 36 36 36 47 46 32 56 61 57 61 58 37 61 59 24 24 55 24 88 59 60 61 61 38 53 33 59 56 82 55 56 55 43 33 43 66"):gmatch("%d+") do WIDTHS[#WIDTHS + 1] = w / 100 end
local function measure(text)
  local all, longest, word = 0, 0, 0
  for _, code in utf8.codes(text) do
    if code == 32 then all, word = all + WIDTHS[1], 0
    else
      local w = WIDTHS[code - 31] or code >= 0x2E80 and 1 or .66
      all, word = all + w, word + w
    end
    longest = math.max(longest, word)
  end
  return all, longest
end
local function slice(t, columns)
  local part = t:clone()
  local function only(list)
    local out = List({})
    for _, i in ipairs(columns) do out:insert(list[i]) end
    return out
  end
  local function each(rows)
    for _, r in ipairs(rows) do r.cells = only(r.cells) end
    return rows
  end
  part.colspecs = only(t.colspecs)
  for i, spec in ipairs(part.colspecs) do part.colspecs[i] = { spec[1], nil } end
  part.head.rows = each(part.head.rows)
  for _, b in ipairs(part.bodies) do b.head, b.body = each(b.head), each(b.body) end
  part.foot.rows = each(part.foot.rows)
  return part
end

local SIZES = { { "", 9 }, { " Small", 7.5 }, { " Tiny", 6 } }
local PAD = 14.8
local function plan(t)
  local rows, p = {}, { t = t, n = #t.colspecs, want = {}, least = {}, numbers = {}, simple = true }
  local function add(row, body)
    local col, out = 1, { body = body }
    for _, cell in ipairs(row.cells) do
      if cell.row_span > 1 or cell.col_span > 1 then p.simple = false
      else out[col] = squash(str(cell.contents)) end
      col = col + cell.col_span
    end
    rows[#rows + 1] = out
  end
  for _, r in ipairs(t.head.rows) do add(r, false) end
  for _, b in ipairs(t.bodies) do
    for _, r in ipairs(b.head) do add(r, false) end
    for _, r in ipairs(b.body) do add(r, true) end
  end
  for i = 1, p.n do
    local seen, all = 0, true
    for _, r in ipairs(rows) do
      local text = r.body and r[i]
      if text and text ~= "" and text ~= "NA" and text ~= "—" then seen, all = seen + 1, all and numeric(text) end
    end
    p.numbers[i] = p.simple and all and seen > 0
    p.want[i], p.least[i] = 1, 1
    for _, r in ipairs(rows) do
      if r[i] then
        local w, l = measure(r[i])
        if not r.body then w, l = w * 1.07, l * 1.07 elseif p.numbers[i] then l = w end
        p.want[i], p.least[i] = math.max(p.want[i], w), math.max(p.least[i], l)
      end
    end
    local width = t.colspecs[i][2]
    p.set = p.set or type(width) == "number" and width > 0
    if p.numbers[i] then t.colspecs[i][1] = pandoc.AlignCenter elseif t.colspecs[i][1] == pandoc.AlignDefault then t.colspecs[i][1] = pandoc.AlignLeft end
  end
  return p
end
local function wide_of(p, i, list, size, cap)
  return (p.numbers[i] and list[i] or math.min(list[i], cap)) * size + PAD
end
local function need(p, list, size, cap)
  local all = 0
  for i = 1, p.n do all = all + wide_of(p, i, list, size, cap) end
  return all
end
local function step_for(p, points)
  local step = 1
  while step < #SIZES and need(p, p.least, SIZES[step][2], 999) > points do step = step + 1 end
  return step
end
local function set_out(p, step, points)
  local t, size, cap = p.t, SIZES[step][2], 999
  if need(p, p.least, size, cap) > points then
    local low, high = 3, 80
    for _ = 1, 14 do
      cap = (low + high) / 2
      if need(p, p.least, size, cap) > points then high = cap else low = cap end
    end
    cap = low
  end
  if p.set then
    for i = 1, p.n do
      if wide_of(p, i, p.least, size, cap) > t.colspecs[i][2] * points * 1.02 then p.set = false end
    end
  end
  local share, given = 1, 0
  for i = 1, p.n do given = given + (p.set and t.colspecs[i][2] or 0) end
  if given > .95 then share = share / given end
  local all, tight = need(p, p.want, size, 999), need(p, p.least, size, cap)
  for i = 1, p.n do
    if not p.set then
      local w, l = wide_of(p, i, p.want, size, 999), wide_of(p, i, p.least, size, cap)
      if all <= points then t.colspecs[i][2] = w / all
      elseif tight >= points then t.colspecs[i][2] = l / tight
      else t.colspecs[i][2] = (l + (w - l) * (points - tight) / (all - tight)) / points end
    end
    t.colspecs[i][2] = t.colspecs[i][2] * share
  end
  local held = small
  small = size < 9
  local count, at = 0, 0
  for _, b in ipairs(t.bodies) do count = count + #b.head + #b.body end
  count = count + #t.foot.rows
  local function dress(rows, style)
    for _, r in ipairs(rows) do
      local kept = ""
      if style == "Table Text" or r ~= t.head.rows[1] and #t.head.rows == 0 then at = at + 1 end
      if style == "Table Text" and count <= 24 and at < count then kept = " Kept" end
      for _, cell in ipairs(r.cells) do
        local body = pandoc.Blocks({})
        for _, b in ipairs(cell.contents) do body:insert(b.t == "Plain" and pandoc.Para(b.content) or b) end
        if #body == 0 then body:insert(pandoc.Para({ inline("") })) end
        local name = style .. SIZES[step][1] .. kept
        cell.contents = pandoc.Blocks({ styled(name, within(body, room / p.n, size, (name:gsub(" ", "")))) })
      end
    end
  end
  dress(t.head.rows, "Table Heading")
  for _, b in ipairs(t.bodies) do
    dress(b.head, "Table Heading")
    dress(b.body, "Table Text")
  end
  dress(t.foot.rows, "Table Text")
  small = held
  return t
end
local function data(t)
  local points, p = room * 72, plan(t)
  local step = step_for(p, points)
  if not p.simple or p.n < 4 or need(p, p.least, SIZES[step][2], 9) <= points then return pandoc.Blocks({ set_out(p, step, points) }) end
  local first = p.numbers[1] and 1 or 2
  local count, plans = p.n - first + 1, {}
  for many = 2, count do
    local fits = true
    plans, step = {}, 1
    for k = 1, many do
      local columns = List(first == 2 and { 1 } or {})
      for i = first + math.floor(count * (k - 1) / many + .5), first - 1 + math.floor(count * k / many + .5) do columns:insert(i) end
      plans[k] = plan(slice(t, columns))
      step = math.max(step, step_for(plans[k], points))
      fits = fits and need(plans[k], plans[k].least, 9, 14) <= points
    end
    if fits then break end
  end
  local out = pandoc.Blocks({})
  for k, one in ipairs(plans) do
    if k > 1 then out:insert(finish()) end
    out:insert(set_out(one, step, points))
  end
  return out
end
local function table_of(t)
  local out, words = pandoc.Blocks({}), t.caption.long
  if #words > 0 then
    out:insert(caption("Table Caption", inlines_of(words):walk(look), "tbl"))
    t.caption.long = {}
  end
  local id = t.identifier
  t.identifier = ""
  out:extend(data(t))
  if #words > 0 and not parted then out:insert(finish(nil, 7.1)) end
  return (id ~= "" or #words > 0) and pandoc.Div(out, pandoc.Attr(id)) or out
end

local ORDER = {
  tblPr = "tblStyle tblpPr tblOverlap bidiVisual tblStyleRowBandSize tblStyleColBandSize tblW jc tblCellSpacing tblInd tblBorders shd tblLayout tblCellMar tblLook tblCaption tblDescription",
  tcPr = "cnfStyle tcW gridSpan hMerge vMerge tcBorders shd noWrap tcMar textDirection tcFitText vAlign hideMark",
  pPr = "pStyle keepNext keepLines pageBreakBefore widowControl numPr pBdr shd tabs suppressAutoHyphens spacing ind contextualSpacing jc textDirection textAlignment outlineLvl rPr",
  rPr = "rStyle rFonts b bCs i iCs caps smallCaps strike dstrike noProof vanish color spacing w kern position sz szCs highlight u effect bdr shd vertAlign rtl cs lang",
  tblCellMar = "top left bottom right", tcMar = "top left bottom right",
  tcBorders = "top left bottom right insideH insideV", tblBorders = "top left bottom right insideH insideV", pBdr = "top left bottom right between bar",
}
local function sorted(name, inside)
  local rank, n, parts, at, taken = {}, 0, {}, 1, {}
  for part in ORDER[name]:gmatch("%S+") do
    n = n + 1
    rank[part] = n
  end
  while true do
    local a, b, tag, rest = inside:find("^[ \t\r\n]*<w:(%w+)([^>]*)>", at)
    if not a then break end
    if rest:sub(-1) ~= "/" then _, b = inside:find("</w:" .. tag .. ">", b, true) end
    if not b or not rank[tag] then return inside end
    if not taken[tag] then parts[#parts + 1] = tag end
    taken[tag] = inside:sub(a, b)
    at = b + 1
  end
  if inside:sub(at):match("%S") then return inside end
  table.sort(parts, function(x, y) return rank[x] < rank[y] end)
  for k, tag in ipairs(parts) do parts[k] = taken[tag] end
  return table.concat(parts)
end
local function mend(text)
  if not text:match("<w:tbl[ >]") or not text:match("</w:tbl>") then return nil end
  text = text:gsub("<(w:%w+)([^>]-)></%1>", "<%1%2/>"):gsub("<w:start ", "<w:left "):gsub("<w:end ", "<w:right ")
  text = text:gsub("(<w:p[ >].-</w:p>)", function(p)
    if not p:match("SEQ Table") then return nil end
    return (p:gsub("(<w:p[ >].-</w:pPr>).-fldCharType=\"end\".-</w:r>(.*)$", function(head, rest) return head .. rest:gsub("(<w:t[^>]*>)[ \t\r\n]*:[ \t\r\n]*", "%1", 1) end))
  end)
  text = text:gsub('<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/>', ""):gsub(' w:dirty="%w+"', ""):gsub('<w:pStyle w:val="caption"', '<w:pStyle w:val="Caption"')
  for _, name in ipairs({ "tblCellMar", "tcMar", "tcBorders", "tblBorders", "pBdr", "rPr", "tblPr", "tcPr", "pPr" }) do
    text = text:gsub("(<w:" .. name .. ">)(.-)(</w:" .. name .. ">)", function(open, inside, close) return open .. sorted(name, inside) .. close end)
  end
  if text:match("<w:tblGrid") then return text end
  local across = 0
  for row in text:gmatch("<w:tr[ >].-</w:tr>") do
    local cells = 0
    for cell in row:gmatch("<w:tc>.-</w:tc>") do cells = cells + (tonumber(cell:match('<w:gridSpan w:val="(%d+)"')) or 1) end
    across = math.max(across, cells)
  end
  if across == 0 then return nil end
  return (text:gsub("</w:tblPr>", "</w:tblPr><w:tblGrid>" .. ('<w:gridCol w:w="' .. math.floor(room * 1440 / across) .. '"/>'):rep(across) .. "</w:tblGrid>", 1))
end

local TINT = { note = "EEF3FD", tip = "EDF8F2", warning = "FEF7EF", important = "FBEFEF", caution = "FFF3ED" }
local BOX = { note = "NoteBox", tip = "TipBox", warning = "WarningBox", important = "ImportantBox", caution = "CautionBox" }
local function box(kind, title, body, icon)
  local head = pandoc.Inlines({})
  if icon then
    head:insert(pandoc.Image({}, icon, "", pandoc.Attr("", {}, { width = "8.8pt", height = "8.8pt" })))
    head:insert(run("\u{2002}\u{2009}"))
  end
  head:extend(title)
  local cell = pandoc.Blocks({ raw(edge("BoxEdge", true, BOX_EDGE)), styled("Box Title", { pandoc.Para(head) }) })
  local behind = ground
  ground = TINT[kind] or TINT.note
  cell:extend(within(body, room - 26 / 72, 9))
  ground = behind
  if ends(cell[#cell]) then cell:insert(finish(nil, 8.8)) end
  cell:insert(raw(edge("BoxFoot", false, BOX_EDGE)))
  return grid(BOX[kind] or BOX.note, { 1 }, { { cell } }, #str(pandoc.Blocks(body)) < 900)
end
local function code_box(c)
  local cell = pandoc.Blocks({ raw(edge("CodeEdge", true, CODE_EDGE)), c, raw(edge("CodeFoot", false, CODE_EDGE)) })
  local _, lines = c.text:gsub("\n", "")
  return grid("CodeBox", { 1 }, { { cell } }, lines < 36)
end
local function icon_of(kind)
  local file = pandoc.path.join({ pandoc.path.directory(from), "icons", kind .. ".png" })
  local f = io.open(file, "rb")
  if f then
    f:close()
    return file
  end
end
local function note(d)
  local title, body = d.content[1], pandoc.Blocks({})
  for i = 2, #d.content do body:insert(d.content[i]) end
  local kind = d.attributes.kind or "note"
  local out = box(kind, inlines_of(title.content):walk(look), body, d.attributes.icon ~= "false" and icon_of(kind) or nil)
  return d.identifier ~= "" and pandoc.Div(out, pandoc.Attr(d.identifier)) or out
end
local ids, boxes = {}, 0
local function theirs(d)
  local kind, icon, title, body, started = "note", nil, pandoc.Inlines({}), pandoc.Blocks({}), false
  for i, b in ipairs(d.content) do
    local text = b.t == "RawBlock" and b.text or b.t == "Div" and #b.content == 1 and b.content[1].t == "RawBlock" and b.content[1].text or ""
    if i == 1 or i == #d.content or text:match("</w:tc>") and text:match("<w:tc>") then started = i > 1
    elseif not started then
      for _, x in ipairs(b.content or {}) do
        local held = x.t == "Image" and x or nil
        if held then
          icon = true
          kind = held.src:match("(%a+)%.png$") or kind
        elseif x.t ~= "RawInline" and (#title > 0 or x.t ~= "Space") then title:insert(x) end
      end
    else
      if (b.t == "Para" or b.t == "Plain") and b.content[1] and b.content[1].t == "RawInline" and b.content[1].text:match("^<w:pPr>") then b.content:remove(1) end
      body:insert(b)
    end
  end
  boxes = boxes + 1
  return pandoc.Div(box(kind, title:walk(look), body, icon and icon_of(kind) or nil), pandoc.Attr(ids[boxes] or ""))
end

local function tabs(d)
  local top = 9
  for _, b in ipairs(d.content) do if b.t == "Header" then top = math.min(top, b.level) end end
  local out = pandoc.Blocks({})
  for _, b in ipairs(d.content) do
    if b.t == "Header" and b.level == top then out:insert(styled("Tab Title", { pandoc.Para(b.content:walk(look)) })) else out:extend(deep({ b })) end
  end
  return out
end
local function columns(d)
  local cells = List({})
  for _, b in ipairs(d.content) do if b.t == "Div" then cells:insert(b) end end
  return #cells > 0 and side_by_side(cells, #cells) or nil
end

local titled
local function float_at_end(b)
  if b and b.t == "Table" and #b.caption.long > 0 then return "float" end
  if b and b.t == "Table" then b = lone(b) end
  if not b or b.t ~= "Div" then return nil end
  if b.classes:includes("folio-float") or KINDS[b.identifier:match("^(%a+)[%-:]") or ""] and #b.content > 1 then return ends(b.content[#b.content]) and "float" or "figure" end
  return float_at_end(b.content[#b.content])
end
function titled(b)
  if b and b.t == "Table" and #b.caption.long > 0 then return true end
  if b and b.t == "Table" then b = lone(b) end
  if not b or b.t ~= "Div" or not b.content[1] then return false end
  local first = b.content[1]
  return told(first) and #b.content > 1 or first.t == "Div" and first.classes:includes("folio-caption") or titled(first)
end
local function spaced(blocks)
  local out = pandoc.Blocks({})
  for i, b in ipairs(blocks) do
    if not blank(b) and not (b.t == "Div" and b.classes:includes("hidden")) then
      local above = blocks[i + 1] and blocks[i + 1].t == "Table" and not layout(blocks[i + 1]) and told(b)
      if above then b = caption("Table Caption", above) end
      local last = out[#out]
      local picture = b.t == "Para" and pictures_only(b.content)
      local plain = b.t == "Para" and not told(b) and not picture and not displayed(b)
      local ahead = blocks[i + 1] and starts(blocks[i + 1]) and not titled(blocks[i + 1])
      local whole = float_at_end(last)
      local many = b.t == "BulletList" or b.t == "OrderedList"
      if ahead and many then b = pandoc.Div({ b }, pandoc.Attr("", { "folio-before" }))
      elseif many and blocks[i + 1] and (blocks[i + 1].t == "BulletList" or blocks[i + 1].t == "OrderedList") then b = pandoc.Div({ b }, pandoc.Attr("", { "folio-apart" }))
      elseif ahead and plain and not ends(last) then b = styled("Before Table", { b }) end
      if ends(last) then
        if plain then b = styled(ahead and "Between Tables" or "After Table", { b })
        elseif titled(b) or picture or b.t == "BlockQuote" then
          if picture or not whole then out:insert(finish(nil, 4.5)) end
        elseif starts(b) then out:insert(finish("TableGap", (APART[kind_at_end(last)] or {})[kind_at_start(b)]))
        elseif many or b.t == "Plain" then out:insert(finish(nil, whole and 10.2 or AFTER[kind_at_end(last)] or 4))
        elseif b.t == "CodeBlock" then out:insert(finish(nil, kind_at_end(last) == "code" and 5.8 or 7.9))
        elseif b.t == "Header" and b.level == 1 and not whole then out:insert(finish()) end
      elseif last and last.t == "Header" and starts(b) then out:insert(finish("HeadingGap")) end
      if b.t == "Header" then
        local kind = last and (last.t == "Header" and (last.level == 1 and b.level > 1 and "Header" or "") or whole or ends(last) and kind_at_end(last) or
          last.t == "CodeBlock" and "output" or last.t == "Para" and pictures_only(last.content) and "picture" or last.t)
        local more = HIGHER[kind or ""]
        if more and (more[b.level] or 0) ~= 0 then b.attributes["folio-above"] = tostring(BEFORE[b.level] + more[b.level]) end
      end
      out:insert(b)
      if ahead and b.t == "BlockQuote" then out:insert(finish(nil, 1.8)) end
    end
  end
  return out
end

local CLOSE = { ["After Table"] = true, ["Before Table"] = true, ["Between Tables"] = true }
local numbers = List({})
local ROMAN = { { 1000, "m" }, { 900, "cm" }, { 500, "d" }, { 400, "cd" }, { 100, "c" }, { 90, "xc" }, { 50, "l" }, { 40, "xl" }, { 10, "x" }, { 9, "ix" }, { 5, "v" }, { 4, "iv" }, { 1, "i" } }
local function label(l, n)
  local kind, text = tostring(l.style), tostring(n)
  if kind == "DefaultStyle" then kind = ({ "Decimal", "LowerAlpha", "LowerRoman" })[depth % 3 + 1] end
  if kind:match("Alpha$") then text = string.char(97 + (n - 1) % 26):rep((n - 1) // 26 + 1)
  elseif kind:match("Roman$") then
    text = ""
    for _, r in ipairs(ROMAN) do while n >= r[1] do text, n = text .. r[2], n - r[1] end end
  end
  if kind:match("^Upper") then text = text:upper() end
  return tostring(l.delimiter) == "TwoParens" and "(" .. text .. ")" or text .. (tostring(l.delimiter) == "OneParen" and ")" or ".")
end
local function ordinary(b)
  return b.t == "Div" and (b.classes:includes("cell") or #b.classes == 0 and not b.attributes["custom-style"] and not pandoc.Blocks(b.content):find_if(told))
end
local function item_of(blocks, left, first, extra)
  local out, table_last = pandoc.Blocks({}), false
  local function put(words, style, ppr, hang)
    if table_last then out:insert(finish()) end
    table_last = false
    local content = pandoc.Inlines({ inline("-->") })
    content:extend(words)
    content:insert(inline("</w:p><!--"))
    local more = extra and #blocks == extra.at and extra.last and string.format('<w:spacing w:after="%d"/>', 118 + extra.last) or ""
    local apart = more ~= "" and '<w:contextualSpacing w:val="0"/>' or ""
    out:extend({ raw('<w:p><w:pPr><w:pStyle w:val="' .. style .. '"/>' .. ppr .. more .. string.format('<w:ind w:left="%d"%s/></w:pPr><!--', math.floor(left * 20 + .5),
      hang and string.format(' w:hanging="%d"', math.floor(hang * 20 + .5)) or ""):gsub("</w:pPr>", apart .. "</w:pPr>")), pandoc.Para(content), raw("-->") })
  end
  local function each(b, at)
    local head = at == 1 and first
    if (b.t == "Para" or b.t == "Plain") and not told(b) and not pictures_only(b.content) then
      local words, style = b.content, voice or b.t == "Plain" and "Compact" or "BodyText"
      if head and head.tick then
        words = pandoc.Inlines({ inline(tick(words[1].text == "☒")), head.tick == "all" and TAB or run(" ") })
        for k = 3, #b.content do words:insert(b.content[k]) end
      end
      put(words:walk(look), style, head and head.ppr or "", head and head.hang)
    elseif b.t == "BulletList" or b.t == "OrderedList" then
      if head then put({}, voice or "Compact", head.ppr, head.hang) end
      depth = depth + 1
      out:extend((look[b.t](b, left)))
      depth = depth - 1
    elseif ordinary(b) then
      if head then put({}, voice or "Compact", head.ppr, head.hang) end
      for _, x in ipairs(b.content) do each(x, 0) end
    elseif not blank(b) and not (b.t == "RawBlock" and b.format ~= "openxml") then
      if head then put({}, voice or "Compact", head.ppr, head.hang) end
      if table_last then out:insert(finish("TableGap")) end
      local held, had = shift, room
      room = room - (left - held) / 72
      shift = left
      if coded(b) or b.t == "Div" and (b.classes:includes("folio-note") or b.classes:includes("docx-callout")) then
        local own = depth
        depth = 0
        out:extend(deep({ b }, room))
        depth = own
      else out:extend(grid("Columns", { 1 }, { { within({ b }, room) } })) end
      shift, room = held, had
      table_last = true
    end
  end
  for at, b in ipairs(blocks) do each(b, at) end
  if #blocks == 0 and first then put({}, voice or "Compact", first.ppr, first.hang) end
  return out, table_last
end
local function list(l, from, extra)
  local base = (from or shift) + .9 * size
  local wide, marks, id = .5625 * size, {}, 1
  if l.t == "OrderedList" then
    wide = 0
    for i = 1, #l.content do
      marks[i] = measure(label(l, l.start + i - 1)) * size
      wide = math.max(wide, marks[i])
    end
    numbers:insert(pandoc.OrderedList({ { pandoc.Plain({ pandoc.Str("x") }) } }, l.listAttributes))
    id = 1000 + #numbers
  end
  local gap = .7 * size
  local out, last = pandoc.Blocks({}), false
  local function ticked(item)
    local top = l.t == "BulletList" and item[1]
    local start = top and (top.t == "Plain" or top.t == "Para") and top.content[1]
    return start and start.t == "Str" and (start.text == "☐" or start.text == "☒")
  end
  local all = true
  for _, item in ipairs(l.content) do all = all and ticked(item) end
  for i, item in ipairs(l.content) do
    local tick = ticked(item) and (all and "all" or "some")
    local ppr = all and "" or string.format('<w:numPr><w:ilvl w:val="%d"/><w:numId w:val="%d"/></w:numPr>', math.min(depth, 8), id)
    if last then out:insert(finish()) end
    local done
    done, last = item_of(item, base + wide + gap, { ppr = ppr, hang = (marks[i] or wide) + gap, tick = tick }, extra and i == #l.content and #item == 1 and { at = 1, last = extra })
    out:extend(done)
  end
  if last and not from then out:insert(finish()) end
  return out, false
end

look = {
  traverse = "topdown",
  Blocks = spaced,
  Header = function(h) return h, false end,
  Div = function(d)
    if CLOSE[d.attributes["custom-style"]] or d.classes:includes("folio-done") then return nil end
    if d.classes:includes("folio-before") then
      local l = d.content[1]
      return look[l.t](l, nil, 45), false
    end
    if d.classes:includes("folio-apart") then
      local l = d.content[1]
      return look[l.t](l, nil, 0), false
    end
    if d.classes:includes("folio-note") then return note(d), false end
    if d.classes:includes("docx-callout") then return theirs(d), false end
    if d.classes:includes("folio-float") then return float(d), false end
    if d.classes:includes("panel-tabset") then return tabs(d), false end
    if d.classes:includes("columns") then
      local done = columns(d)
      if done then return done, false end
    end
    local done = panel(d)
    if done then return done, false end
  end,
  Table = function(t)
    local own = lone(t)
    if own and (own.identifier ~= "" or pandoc.Blocks(own.content):find_if(told)) then return float(own), false end
    local cells, across = layout(t)
    if cells then return side_by_side(cells, across), false end
    return table_of(t), false
  end,
  Figure = function(f)
    local body = pandoc.Blocks(f.content)
    if #f.caption.long > 0 then body:insert(pandoc.Div(f.caption.long, pandoc.Attr("", { "folio-caption" }))) end
    return float(pandoc.Div(body, pandoc.Attr(f.identifier, { "folio-fig" }, f.attributes))), false
  end,
  Para = function(p)
    local words = told(p)
    if words then return caption("Image Caption", words:walk(look)), false end
    if pictures_only(p.content) then return put_on(side_in(p.content), styled("Figure", { pandoc.Para(p.content:walk(look)) })), false end
    if displayed(p) then return styled("Equation", { p }), false end
  end,
  BulletList = list,
  OrderedList = list,
  BlockQuote = function(q)
    q.content = deep(q.content, room - 520 / 1440)
    return q, false
  end,
  RawBlock = function(b)
    local text = b.format == "openxml" and mend(b.text)
    if text then return raw(text) end
  end,
  HorizontalRule = function() return raw('<w:p><w:pPr><w:pStyle w:val="Rule"/></w:pPr></w:p>') end,
  CodeBlock = function(c)
    if #c.classes > 0 or #c.attributes > 0 then return code_box(c), false end
    local lines = {}
    for text in (c.text .. "\n"):gmatch("(.-)\r?\n") do lines[#lines + 1] = '<w:t xml:space="preserve">' .. esc(text) .. "</w:t>" end
    return raw('<w:p><w:pPr><w:pStyle w:val="CodeOutput"/></w:pPr><w:r>' .. table.concat(lines, "<w:br/>") .. "</w:r></w:p>")
  end,
  Code = function(c)
    if #c.classes == 0 then return marked(small and "Inline Code Small" or "Inline Code", { pandoc.Str(c.text) }) end
  end,
  Image = function(i) return picture(i) end,
  Note = function(n)
    local held = small
    small = true
    n.content = deep(n.content)
    small = held
    return n, false
  end,
}

local months = {
  en = "January February March April May June July August September October November December",
  de = "Januar Februar März April Mai Juni Juli August September Oktober November Dezember",
  fr = "janvier février mars avril mai juin juillet août septembre octobre novembre décembre",
  es = "enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre",
  it = "gennaio febbraio marzo aprile maggio giugno luglio agosto settembre ottobre novembre dicembre",
  pt = "janeiro fevereiro março abril maio junho julho agosto setembro outubro novembro dezembro",
  nl = "januari februari maart april mei juni juli augustus september oktober november december",
}
local function dated(text, lang)
  local y, m, d = text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  local own = months[lang:sub(1, 2):lower()]
  if not y or not own then return text end
  local names = {}
  for name in own:gmatch("%S+") do names[#names + 1] = name end
  local name, day = names[tonumber(m)], tostring(tonumber(d))
  if not name then return text end
  if lang == "en" or lang:lower() == "en-us" then return name .. " " .. day .. ", " .. y end
  local form = ({ de = "%s. %s %s", es = "%s de %s de %s", pt = "%s de %s de %s" })[lang:sub(1, 2):lower()] or "%s %s %s"
  return form:format(day, name, y)
end

local function yaml(path, whole)
  local f = path and io.open(path, "r")
  if not f then return nil end
  local text = f:read("a"):gsub("^\u{feff}", ""):gsub("\r\n", "\n")
  f:close()
  if not whole then text = text:match("^[ \t\r\n]*%-%-%-[ \t]*\n(.-)\n%-%-%-") or text:match("^[ \t\r\n]*%-%-%-[ \t]*\n(.-)\n%.%.%.") end
  local ok, doc = pcall(pandoc.read, "---\n" .. (text or "") .. "\n---\n", "markdown")
  return ok and doc.meta or nil
end
local function wants_contents(meta)
  if meta["folio-toc"] ~= nil then return str(meta["folio-toc"]) ~= "false" end
  if options.table_of_contents then return true end
  if not (quarto and quarto.doc and quarto.doc.input_file) then return false end
  local file = quarto.doc.input_file
  local root = quarto.project and quarto.project.directory
  for _, own in ipairs({ yaml(file) or {}, yaml(pandoc.path.join({ pandoc.path.directory(file), "_metadata.yml" }), true) or {},
    root and yaml(pandoc.path.join({ root, "_quarto.yml" }), true) or {} }) do
    if type(own.format) == "table" then
      for name, set in pairs(own.format) do
        if tostring(name):match("docx$") and type(set) == "table" and set.toc ~= nil then return set.toc ~= false end
      end
    end
    if own.toc ~= nil then return own.toc ~= false end
  end
  return true
end

local function contents(blocks, meta)
  local depth, heads = tonumber(options.toc_depth) or 3, List({})
  if meta["folio-depth"] then depth = tonumber(str(meta["folio-depth"])) or depth end
  blocks:walk({ Header = function(h) if h.level <= depth and not h.classes:includes("unlisted") then heads:insert(h) end end })
  if #heads == 0 then return pandoc.Blocks({}) end
  local title = meta["toc-title"] and str(meta["toc-title"]) or "Contents"
  if title:lower() == "table of contents" then title = "Contents" end

  local function entries(code, list, make)
    local open, close = field(code or "")
    local out = pandoc.Blocks({})
    for i, x in ipairs(list) do
      local style, words = make(x)
      if code and i == 1 then words:insert(1, inline(open)) end
      if code and i == #list then words:insert(inline(close)) end
      out:insert(styled(style, { pandoc.Para(words) }))
    end
    return out
  end
  local above, left = pandoc.Blocks({ styled("TOC Heading", { pandoc.Para({ run(title) }) }) }), pandoc.Blocks({})
  left:extend(entries('TOC \\o "1-' .. depth .. '" \\h \\z \\u', heads, function(h)
    local name = h.attributes["folio-mark"]
    listed[name] = true
    return "toc " .. math.min(3, h.level), goes_to(name, { marked("Contents Link", { pandoc.Str(str(h.content)) }) })
  end))
  local beside, right = pandoc.Blocks({}), pandoc.Blocks({})
  if #floats.fig + #floats.tbl > 0 then
    local name = #floats.tbl == 0 and "Figures" or #floats.fig == 0 and "Tables" or "Figures and tables"
    beside:insert(styled("TOC Heading", { pandoc.Para({ run(name) }) }))
    for _, group in ipairs({ floats.fig, floats.tbl }) do
      if #group > 0 then
        local word, own = labelled(group[1].label) or "Figure", false
        for _, x in ipairs(group) do own = own or x.own end
        right:extend(entries(not own and "TOC \\n \\h \\z \\c \"" .. word .. '"', group, function(x)
          return "table of figures", goes_to(x.mark, { marked("Contents Label", { pandoc.Str(x.label) }), pandoc.LineBreak(), marked("Contents Link", { pandoc.Str(x.title) }) })
        end))
      end
    end
  end
  local out = pandoc.Blocks({ raw('<w:sdt><w:sdtPr><w:docPartObj><w:docPartGallery w:val="Table of Contents"/><w:docPartUnique/></w:docPartObj></w:sdtPr><w:sdtContent>') })
  out:extend(grid("Columns", { 4360, 350, 4360 }, { { above, {}, beside }, { left, {}, right } }))
  out:insert(raw("</w:sdtContent></w:sdt>"))
  return out
end

local function people(meta, lang)
  local labels = type(meta.labels) == "table" and meta.labels or {}
  local function label(key, default) return labels[key] and str(labels[key]) or default end
  local by, places = List({}), false
  for _, a in ipairs(type(meta["by-author"]) == "table" and meta["by-author"] or {}) do
    local name, at = a.name and (a.name.literal or a.name) or a, List({})
    for _, p in ipairs(type(a.affiliations) == "table" and a.affiliations or {}) do
      if p.name then at:insert(str(p.name)) end
    end
    places = places or #at > 0
    by:insert({ name = inlines_of(name), places = table.concat(at, ", "), at = at })
  end
  local spots, seen, total = List({}), {}, 0
  for _, a in ipairs(by) do
    for _, p in ipairs(a.at) do
      total = total + 1
      if not seen[p] then
        spots:insert(p)
        seen[p] = #spots
      end
    end
  end
  local crowd = places and #by > 3 and #spots < total or not places and #by > 6
  local date = meta.date and dated(str(meta.date), lang) or ""
  local changed = meta["date-modified"] and dated(str(meta["date-modified"]), lang) or ""
  local out = pandoc.Blocks({})
  local function line(style, first, second)
    local words = pandoc.Inlines(first)
    if second and #second > 0 then
      words:insert(TAB)
      words:extend(second)
    end
    out:insert(styled(style, { pandoc.Para(words) }))
  end
  local when = date ~= "" and { run(label("published", "Published")) } or nil
  local dates = function()
    if date == "" and changed == "" then return end
    if date == "" then date, when, changed = changed, { run(label("modified", "Modified")) }, "" end
    line("Author Label", when, changed ~= "" and { run(label("modified", "Modified")) })
    line("Date", { run(date) }, changed ~= "" and { run(changed) })
  end
  if crowd then
    local function raised(text)
      return inline('<w:r><w:rPr><w:rFonts w:ascii="Inter" w:hAnsi="Inter" w:cs="Inter"/><w:i w:val="0"/><w:iCs w:val="0"/><w:vertAlign w:val="superscript"/></w:rPr><w:t xml:space="preserve">' .. text .. "</w:t></w:r>")
    end
    local names = pandoc.Inlines({})
    for i, a in ipairs(by) do
      if i > 1 then names:insert(run(", ")) end
      names:extend(a.name)
      if #spots > 1 and #a.at > 0 then names:insert(raised(table.concat(a.at:map(function(p) return tostring(seen[p]) end), ","))) end
    end
    local flat = '<w:tabs><w:tab w:val="clear" w:pos="4535"/></w:tabs><w:ind w:left="0" w:firstLine="0"/>'
    local who = label("authors", "Authors")
    if places then
      local left = pandoc.Blocks({ styled("Author Label", { pandoc.Para({ run(who) }) }) })
      left:extend(own_paragraph("Author", flat, names))
      local right = pandoc.Blocks({ styled("Author Label", { pandoc.Para({ run(label("affiliations", "Affiliations")) }) }) })
      for i, p in ipairs(spots) do
        local words, ppr = pandoc.Inlines({ run(p) }), flat
        if #spots > 1 then
          words = pandoc.Inlines({ raised(tostring(i)), TAB, run(p) })
          ppr = '<w:tabs><w:tab w:val="clear" w:pos="4535"/><w:tab w:val="left" w:pos="160"/></w:tabs><w:ind w:left="160" w:hanging="160"/>'
        end
        right:extend(own_paragraph("Author", ppr, words))
      end
      out:extend(grid("Columns", { 4396, 280, 4396 }, { { left, {}, right } }))
    else
      line("Author Label", { run(who) }, when)
      if when then line("Author", names, { run(date) }) else out:extend(own_paragraph("Author", flat, names)) end
      date, when = "", nil
    end
  elseif #by > 0 then
    line("Author Label", { run(label("authors", #by > 1 and "Authors" or "Author")) }, places and { run(label("affiliations", "Affiliations")) } or not places and when)
    for i, a in ipairs(by) do
      local long = places and a.places ~= "" and measure(str(a.name)) * 9.4 > 222
      if long then
        local words = pandoc.Inlines(a.name)
        words:extend({ inline("<w:r><w:br/></w:r>"), run(a.places) })
        out:insert(styled("Author", { pandoc.Para(words) }))
      else line("Author", a.name, places and a.places ~= "" and { run(a.places) } or not places and i == 1 and date ~= "" and { run(date) } or nil) end
    end
    if not places then date, when = "", nil end
  end
  dates()
  return out
end

local TAG = tostring(emu(3.5))
local TAG_GUIDES = '<a:gd name="x2" fmla="+- r 0 ' .. TAG .. '"/><a:gd name="y2" fmla="+- b 0 ' .. TAG .. '"/>'
local TAG_PATH = "<a:path><a:moveTo>" .. point("l", TAG) .. "</a:moveTo>" .. bend(TAG, 10800000, 5400000) .. to("x2", "t") .. bend(TAG, 16200000, 5400000) ..
  to("r", "y2") .. bend(TAG, 0, 5400000) .. to(TAG, "b") .. bend(TAG, 5400000, 5400000) .. "<a:close/></a:path>"
local function chip(text)
  local w, h = math.min(measure(pandoc.text.upper(text)) * 7.2 + 11, room * 72 - 48), 11.5
  local function make(more, fit, x, y)
    more.name, more.w, more.h, more.line, more.thick = "Tag", w, h, CHIP, .5
    more.plain = '<w:t xml:space="preserve">' .. esc(text) .. "</w:t>"
    more.words = '<w:p><w:pPr><w:pStyle w:val="Category"/></w:pPr><w:r><w:t xml:space="preserve">' .. esc(text) .. "</w:t></w:r></w:p>"
    more.body = '<wps:bodyPr rot="0" vert="horz" wrap="none" lIns="' .. emu(x) .. '" tIns="' .. emu(y) .. '" rIns="' .. emu(x) .. '" bIns="' .. emu(y) .. '" anchor="t" anchorCtr="0"><a:' .. fit .. "/></wps:bodyPr>"
    return more
  end
  return shape(make({ round = 3.5 }, "noAutofit", 3.975, .475), make({ guides = TAG_GUIDES, paths = TAG_PATH }, "spAutoFit", 5, 1.5))
end

local function joined(x)
  local kind, out = pandoc.utils.type(x), List({})
  for _, one in ipairs((kind == "List" or kind == "table") and x or { x }) do
    local text = str(one)
    if text ~= "" then out:insert(text) end
  end
  return out
end
local function even(title, size)
  local words, most = List({}), (WIDE - 920) / 20
  for _, x in ipairs(title) do
    if x.t == "Str" then words:insert({ text = x.text, wide = measure(x.text) * size * 1.03 - (utf8.len(x.text) or 0) })
    elseif x.t ~= "Space" and x.t ~= "SoftBreak" then return title end
  end
  if #words < 3 or #words ~= (#title + 1) / 2 then return title end
  local gap = WIDTHS[1] * size * 1.03 - 1
  local function across(a, b)
    local all = -gap
    for i = a, b do all = all + gap + words[i].wide end
    return all
  end
  local function lay(width)
    local firsts = { 1 }
    for i = 2, #words do
      if across(firsts[#firsts], i) > width then firsts[#firsts + 1] = i end
    end
    return firsts
  end
  local lines, low, high = #lay(most), 0, most
  if lines < 2 or lines > 5 then return title end
  for _ = 1, 12 do
    local half = (low + high) / 2
    if #lay(half) > lines then low = half else high = half end
  end
  local firsts = lay(high)
  local tied = {}
  for k = 2, #firsts do
    local a, b, stop = firsts[k], firsts[k], (firsts[k + 1] or #words + 1) - 1
    while b < stop and across(firsts[k - 1], b) <= most * 1.05 do b = b + 1 end
    if b - a < 3 then for i = a + 1, b do tied[i] = true end end
  end
  local out = pandoc.Inlines({})
  for i, w in ipairs(words) do
    if tied[i] then out[#out].text = out[#out].text .. NBSP .. w.text
    else
      if i > 1 then out:insert(pandoc.Space()) end
      out:insert(pandoc.Str(w.text))
    end
  end
  return out
end

local function front(meta, body)
  local lang = meta.lang and str(meta.lang) or "en"
  local out = pandoc.Blocks({})
  if meta.subtitle and str(meta.subtitle) ~= "" then out:insert(styled("Subtitle", { pandoc.Para(inlines_of(meta.subtitle)) })) end
  local tags = meta.categories and joined(meta.categories) or {}
  if #tags > 0 and meta.title then
    local words = pandoc.Inlines({})
    for i, tag in ipairs(tags) do
      if i > 1 then words:insert(run(" ", "TagGap")) end
      words:insert(inline(chip(tag)))
    end
    out:insert(styled("Card Labels", { pandoc.Para(words) }))
  end
  if meta.title and str(meta.title) ~= "" then out:insert(raw(edge("CardFoot", false, #out > 0 and CARD_EDGE or SHORT_EDGE))) end
  local who = people(meta, lang)
  local lone = #who == 0
  out:extend(who)
  local labels = type(meta.labels) == "table" and meta.labels or {}
  local function part(title, content)
    out:insert(styled("Abstract Title", { pandoc.Para({ run(title) }) }))
    out:insert(styled("Abstract", content))
  end
  if meta.abstract and str(meta.abstract) ~= "" then
    part(meta["abstract-title"] and str(meta["abstract-title"]) or labels.abstract and str(labels.abstract) or "Abstract", deep(blocks_of(meta.abstract)))
  end
  local words = meta.keywords and joined(meta.keywords) or {}
  if #words > 0 then part(labels.keywords and str(labels.keywords) or "Keywords", { pandoc.Para({ run(table.concat(words, ", ")) }) }) end
  local list = wants_contents(meta) and contents(body, meta) or {}
  if #list > 0 then
    if lone then out:insert(finish(nil, 11)) end
    out:extend(list)
    out:insert(finish("FrontEnd"))
  elseif lone then
    local first = body[1]
    out:insert(finish("FrontEnd", first and (first.t == "Header" and 5.8 or first.t == "BlockQuote" and 4.8 or starts(first) and 16.6) or 14.6))
  elseif body[1] and body[1].t == "Header" and out[#out].attributes["custom-style"] ~= "Abstract" then body[1].attributes["folio-above"] = tostring(BEFORE[1] + 1.3) end
  return out
end

return { {
  Pandoc = function(doc)
    local meta, blocks = doc.meta, doc.blocks
    for i, id in ipairs(meta["folio-ids"] or {}) do ids[i] = str(id) end
    local top = 9
    blocks:walk({ Header = function(h) top = math.min(top, h.level) end })
    if top > 1 and top < 9 then
      blocks = blocks:walk({ Header = function(h)
        h.level = h.level - top + 1
        return h
      end })
    end
    blocks = deep(blocks)
    if ends(blocks[#blocks]) then blocks:insert(finish()) end
    blocks = blocks:walk({ Header = function(h)
      h.attributes["folio-mark"] = new_mark()
      return h
    end })
    local ahead = front(meta, blocks)
    if #numbers > 0 then
      numbers:insert(1, raw("<!--"))
      numbers:insert(raw("-->"))
    end
    local open = options.table_of_contents or meta.author ~= nil
    if meta.title and str(meta.title) ~= "" then
      local title = inlines_of(meta.title)
      local n = utf8.len(str(title)) or 0
      title = pandoc.Inlines(even(title, n > 190 and 16.5 or n > 100 and 21 or 27.5))
      if n > 100 then title = pandoc.Inlines({ marked(n > 190 and "Title Tiny" or "Title Small", title) }) end
      local names = str(meta.author or ""):gsub("%-%-", "")
      if str(meta.author or "") ~= names then meta.author = nil end
      title:insert(1, inline(corner(true, true, CARD_EDGE) .. corner(true, false, CARD_EDGE)))
      if open then
        title:insert(inline("</w:p><!--"))
        ahead:insert(1, raw("-->"))
      end
      meta.title = pandoc.MetaInlines(title)
    else
      meta.title, meta.author = nil, nil
    end
    for _, k in ipairs({ "subtitle", "date", "abstract", "abstract-title", "by-author", "by-affiliation", "authors", "affiliations", "labels", "date-modified", "categories",
      "toc-title", "biblio-config", "revealjs-plugins", "folio-ids", "folio-toc", "folio-depth", "folio-mode", "folio-number", "folio-places", "folio-keywords", "folio-code" }) do meta[k] = nil end
    local whole = pandoc.Blocks(numbers)
    if ahead[1] and ahead[1].t == "RawBlock" and ahead[1].text == "-->" then
      whole = pandoc.Blocks({})
      for i = 2, #numbers - 1 do whole:insert(numbers[i]) end
    end
    whole:extend(ahead)
    whole:extend(blocks)
    whole = whole:walk({ Header = function(h)
      local words, name = h.content, h.attributes["folio-mark"]
      if listed[name] then words = bookmark(name, words) end
      if h.identifier ~= "" then words = pandoc.Inlines({ pandoc.Span(words, pandoc.Attr(h.identifier)) }) end
      local level, above = math.max(1, math.min(6, h.level)), tonumber(h.attributes["folio-above"])
      if above then return own_paragraph("Heading" .. level, string.format('<w:spacing w:before="%d"/>', math.floor(above * 20 + .5)), words) end
      return styled("heading " .. level, { pandoc.Para(words) })
    end, Div = function(d)
      local side = d.attributes["folio-side"]
      if not side or #d.content ~= 1 or d.content[1].t ~= "Para" then return nil end
      return own_paragraph(d.attributes["custom-style"]:gsub(" ", ""), '<w:jc w:val="' .. side .. '"/>', d.content[1].content)
    end })
    return pandoc.Pandoc(whole, meta)
  end,
} }
