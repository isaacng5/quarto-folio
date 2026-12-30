local allowed = { light = true, dark = true, paper = true, auto = true }

-- folio-mode sits at the top of a document or under folio-html. It can also sit
-- under extensions: folio:, which is where Quarto Wizard suggests it.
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

-- ---- The web page ----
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

-- Someone who cannot see a chart hears its caption, unless the author wrote a
-- description with fig-alt. The parts of a joined figure come here first, so
-- each one is given its own.
local function described(f)
  local content, picture = quarto.utils.as_blocks(f.content), true
  -- A table can be a picture too, but the pictures inside a real one are not it.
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

-- ---- The PDF, drawn by Typst ----
local function typst(text) return pandoc.RawInline("typst", text) end
local function quoted(text)
  return '"' .. text:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end

-- A PDF cannot follow the reader's system setting, so auto means light.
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

-- The same test the page uses to centre a column of numbers.
local signs = { "<", ">", "≤", "≥", "~", "±", "+", "-", "−" }
local function numeric(text)
  for _, s in ipairs(signs) do
    if text:sub(1, #s) == s then text = text:sub(#s + 1):gsub("^%s+", "") break end
  end
  text = text:gsub("%s*%%$", ""):gsub("[eE][+-]?%d+$", ""):gsub("[eE]−%d+$", "")
  return text:match("^%d[%d.,]*$") ~= nil or text:match("^%.%d+$") ~= nil
end

-- Roughly how wide some text is, in ems, and how wide its longest word is.
local thin, fat = "[ijlftrI.,:;'|!()%[%]]", "[mwMW@%%]"
local function size(text)
  local all, longest, word = 0, 0, 0
  for _, code in utf8.codes(text) do
    local c = utf8.char(code)
    local w = code >= 0x2E80 and 1 or c:match(fat) and .88 or c:match(thin) and .33 or c:match("%d") and .64 or c:match("%u") and .7 or .57
    if c == " " then w, word = .28, 0 else word = word + w end
    all, longest = all + w, math.max(longest, word)
  end
  return all, longest
end

-- Whatever comes back from here is a single block. Quarto lays figures and
-- tables out side by side one block at a time, and would pull the pieces apart.
local function captioned(caption, blocks)
  local out = pandoc.Blocks({ pandoc.RawBlock("typst", "#folio-bare([") })
  out:extend(caption)
  out:insert(pandoc.RawBlock("typst", "], ["))
  out:extend(blocks)
  out:insert(pandoc.RawBlock("typst", "])"))
  return pandoc.Div(out)
end

-- gt gives every table its own font, dark text and a white background. As on the
-- page, those give way to folio's, and any colours the author chose stay.
local function ungt(el)
  local style = el.attributes.style
  if style then
    el.attributes.style = style:gsub("font%-family:[^;]*;?", ""):gsub("font%-size:%s*16px;?", "")
      :gsub("([%w%-]*)color:%s*#333333;?", function(p) if p ~= "" then return nil end return "" end)
      :gsub("background%-color:%s*#FFFFFF;?", ""):gsub("#D3D3D3", line)
    -- A pale cell on a dark page needs dark text.
    local r, g, b = style:match("background%-color:%s*#(%x%x)(%x%x)(%x%x)")
    if dark and r and r .. g .. b ~= "FFFFFF" and .3 * tonumber(r, 16) + .59 * tonumber(g, 16) + .11 * tonumber(b, 16) > 140
      and not el.attributes.style:match("^%s*color:") and not el.attributes.style:match("[^%-]color:") then
      el.attributes.style = el.attributes.style .. "; color: #0E0E0C;"
    end
  end
  -- Newer versions of Quarto do not always pass on which way a cell leans.
  for class, side in pairs({ gt_left = "AlignLeft", gt_right = "AlignRight", gt_center = "AlignCenter" }) do
    if el.alignment and el.classes:includes(class) then el.alignment = side end
  end
end

local ROOM, PAD = 50, 1.9 -- the width of the page and the space around a cell, in ems of table text
local function tidy(t)
  local rows, simple = {}, true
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
      if cell.col_span == 1 then
        out[col] = pandoc.utils.stringify(cell.contents):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
        out.cells[col] = cell
      end
      col = col + cell.col_span
    end
    rows[#rows + 1] = out
  end
  for _, r in ipairs(t.head.rows) do add(r, false) end
  for _, b in ipairs(t.bodies) do for _, r in ipairs(b.body) do add(r, true) end end

  -- Headings in bold, in the accent colour.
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
  -- Quarto leaves out the caption of a table that has no label.
  local caption = #t.caption.long > 0 and t.caption.long
  t.caption.long = {}
  local function finish(blocks)
    if caption then return captioned(caption, blocks) end
    return pandoc.Div(blocks)
  end
  if not simple then return finish({ t }) end

  local want, least, total, floor, set = {}, {}, 0, 0, false
  for i, spec in ipairs(t.colspecs) do
    local seen, numbers = 0, true
    for _, r in ipairs(rows) do
      local text = r.body and r[i]
      if text and text ~= "" and text ~= "NA" and text ~= "—" then
        seen, numbers = seen + 1, numbers and numeric(text)
      end
    end
    numbers = numbers and seen > 0
    want[i], least[i] = 1, 1
    for _, r in ipairs(rows) do
      if r[i] then
        local w, l = size(r[i])
        if numbers and r.body then
          l = w
          r.cells[i].contents = r.cells[i].contents:walk({ Space = function() return pandoc.Str("\u{a0}") end })
        end
        want[i], least[i] = math.max(want[i], w), math.max(least[i], l)
      end
    end
    if numbers then spec[1] = pandoc.AlignCenter elseif spec[1] == pandoc.AlignDefault then spec[1] = pandoc.AlignLeft end
    want[i], least[i] = want[i] + PAD, least[i] + PAD
    total, floor = total + want[i], floor + least[i]
    set = set or type(spec[2]) == "number" and spec[2] > 0
    t.colspecs[i] = spec
  end
  -- Share the full width out the way a browser does: by how much each column
  -- would like, but never less than its longest word.
  if not set then
    for i, spec in ipairs(t.colspecs) do
      if total <= ROOM then spec[2] = want[i] / total
      elseif floor >= ROOM then spec[2] = least[i] / floor
      else spec[2] = (least[i] + (want[i] - least[i]) * (ROOM - floor) / (total - floor)) / ROOM end
      t.colspecs[i] = spec
    end
  end
  -- A page can scroll sideways, paper cannot, so say how much width the longest
  -- words need and let Typst shrink the text if it has to.
  local need = 0
  for i, spec in ipairs(t.colspecs) do need = math.max(need, least[i] / spec[2]) end
  return finish({ pandoc.RawBlock("typst", string.format("#folio-table(%d, %.1f)[", #rows, need)), t, pandoc.RawBlock("typst", "]") })
end

-- The same for a chunk with tbl-cap but no label.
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

-- A figure with no label has no number on the page, so it gets none here either
-- and the rest are numbered the same in both. The parts of a joined figure are
-- left to Quarto, which takes one off its count for each of them.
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

-- Tabs cannot be clicked on paper, so each one is printed under its own label.
local function untab(t)
  local out = pandoc.Blocks({})
  for _, tab in ipairs(t.tabs) do
    out:insert(pandoc.Plain({ typst("#folio-tab["), pandoc.Span(quarto.utils.as_inlines(tab.title)), typst("]") }))
    out:extend(quarto.utils.as_blocks(tab.content))
  end
  return out
end

-- Typst before 0.12 (Quarto 1.5 and 1.6) can leave a heading alone at the foot
-- of a page when another heading follows it, and crowds a list under a heading.
local levels = { "2.6em", "3.08em", "2.62em", "2.24em" }
local function keep_headings(blocks)
  local out, i = pandoc.Blocks({}), 1
  while i <= #blocks do
    local last = i
    while blocks[i].t == "Header" and blocks[last + 1] and blocks[last + 1].t == "Header" do last = last + 1 end
    local after = blocks[i].t == "Header" and blocks[last + 1]
    local callout = after and after.t == "Div" and after.attributes.__quarto_custom_type == "Callout"
    local whole = after and #pandoc.utils.stringify(after) < 1500 and (last > i and after.t == "Para" or callout)
    if whole then
      out:insert(pandoc.RawBlock("typst", "#folio-together(" .. (levels[blocks[i].level] or "2em") .. ")["))
      last = last + 1
    end
    for n = i, last do out:insert(blocks[n]) end
    if whole then out:insert(pandoc.RawBlock("typst", "]"))
    elseif after and after.t:match("List$") then out:insert(pandoc.RawBlock("typst", "#parbreak()")) end
    i = last + 1
  end
  return out
end

local function plain(el)
  for _ in pairs(el.attributes) do return false end
  return el.identifier == "" and #el.classes == 0
end

-- Quarto 1.9 looks for "my%20chart.png" as it stands and does not find it, and
-- 1.6 passes on sizes in px, which Typst does not know.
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

-- Tick boxes, which few fonts have. And quote marks typed as “ or ” are kept as
-- they are, since Typst would guess again and gets German ones wrong.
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

-- The R package runs this file too, where there is no Quarto to ask.
local version = quarto and quarto.version or { 1, 99 }
local old = version[1] == 1 and version[2] < 7
local pdf = {
  { Meta = paper },
  { Blocks = old and keep_headings or nil },
  { FloatRefTarget = joined },
  {
    Image = picture,
    Tabset = untab,
    Table = tidy,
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
