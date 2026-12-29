local allowed = { light = true, dark = true, paper = true, auto = true }

function Meta(meta)
  if not quarto.doc.is_format("html") then return nil end
  local mode = "light"
  if meta["folio-mode"] then
    local m = pandoc.utils.stringify(meta["folio-mode"]):lower()
    if allowed[m] then
      mode = m
    else
      quarto.log.warning('folio-mode: "' .. m .. '" is not one of light, dark, paper or auto. Using light.')
    end
  end
  quarto.doc.include_text("in-header", string.format([[
<script>(function(){var m="%s";try{var s=localStorage.getItem("folio-mode");if(s==="light"||s==="dark"||s==="paper")m=s;}catch(e){}if(m==="auto")m=matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light";document.documentElement.dataset.mode=m;})();</script>
]], mode))
  -- Loaded in the background. As a stylesheet import it would leave the page
  -- blank wherever Google is slow or blocked.
  quarto.doc.include_text("in-header", [[
<link rel="preload" as="style" href="https://fonts.googleapis.com/css2?family=Literata:ital,opsz,wght@1,7..72,400&display=swap" onload="this.onload=null;this.rel='stylesheet'">
]])
  return nil
end
