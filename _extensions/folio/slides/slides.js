window.FolioSlides = function () {
  var W = 1280, H = 720, FOOT = 64, SIDE = 64, PEEK = 46;
  var CALM = window.matchMedia('(prefers-reduced-motion: reduce)');
  var PAPER = /print-pdf/i.test(window.location.search);
  var SOLID = 'img, svg, canvas, video, iframe, mjx-container, .katex-display, .math.display, .html-widget, .quarto-layout-row, .columns, .panel-tabset, .r-stack, .folio-chart, .folio-beside, .quarto-float-fig';
  var HEAD = 'h1, h2';

  function list(x) { return Array.prototype.slice.call(x); }
  function make(tag, cls, text) {
    var n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text != null) n.textContent = text;
    return n;
  }
  function box(el) { return el.getBoundingClientRect(); }
  function inner(el) { var c = getComputedStyle(el); return el.clientWidth - parseFloat(c.paddingLeft) - parseFloat(c.paddingRight); }
  function still() { return new Promise(function (r) { requestAnimationFrame(function () { requestAnimationFrame(r); }); setTimeout(r, 200); }); }
  function soon(promise, ms) { return Promise.race([promise, new Promise(function (r) { setTimeout(r, ms); })]).catch(function () {}); }
  function unid(el) {
    el.removeAttribute('id');
    el.querySelectorAll('[id]').forEach(function (x) { x.removeAttribute('id'); });
    return el;
  }
  function twin(el) {
    var copy = el.cloneNode(true);
    list(copy.querySelectorAll('script[type^="math/"]')).forEach(function (x) { x.remove(); });
    return copy;
  }
  function heading(slide) { return list(slide.children).filter(function (k) { return k.matches(HEAD); })[0]; }
  function aside(k) { return k.matches('aside, style, script, .folio-no, .folio-marks, .footer, .absolute') || getComputedStyle(k).position === 'absolute'; }
  function flow(slide) { return list(slide.children).filter(function (k) { return !k.matches(HEAD) && !aside(k); }); }
  function limit(slide) {
    var notes = list(slide.children).filter(function (k) { return k.matches('aside:not(.notes)'); });
    var tall = notes.reduce(function (n, k) { return n + box(k).height; }, 0);
    return box(slide).top + H - FOOT - (tall ? tall + 8 : 0);
  }
  function lowest(slide) {
    return flow(slide).concat(heading(slide) || []).reduce(function (n, k) { return Math.max(n, box(k).bottom); }, 0);
  }
  function fits(slide, less) { return lowest(slide) <= limit(slide) - (less || 0) + 1; }
  function set(slide, name, value) { if (value == null) slide.style.removeProperty(name); else slide.style.setProperty(name, value); }

  function images(el) {
    return list(el.querySelectorAll('img, .html-widget, iframe, video')).filter(function (i) {
      return !i.closest('table, .callout-icon') && !(i.tagName === 'IMG' && i.naturalHeight < 80);
    });
  }
  function shrink(slide, least, test) {
    if (!images(slide).length) return false;
    test = test || function () { return fits(slide); };
    set(slide, '--folio-tall', least + 'px');
    if (!test()) { set(slide, '--folio-tall', null); return false; }
    var low = least, high = H;
    while (high - low > 3) {
      var mid = (low + high) / 2;
      set(slide, '--folio-tall', mid + 'px');
      if (test()) low = mid; else high = mid;
    }
    set(slide, '--folio-tall', low + 'px');
    return true;
  }
  function room(slide, least) {
    set(slide, '--folio-tall', null);
    return fits(slide) || shrink(slide, least);
  }
  function step(el, sizes, test) {
    for (var i = 0; i < sizes.length; i++) {
      el.style.fontSize = sizes[i] + 'px';
      if (test()) return true;
    }
    return false;
  }
  function rows(el) { return Math.round(box(el).height / parseFloat(getComputedStyle(el).lineHeight)); }

  var signs = /^[<>≤≥~±+\-−]\s*/;
  function numeric(text) { return /^(\d[\d.,]*|\.\d+)([eE][+\-−]?\d+)?\s*%?$/.test(text.replace(signs, '')); }
  function cells(row) { return list(row.children); }
  function hold(t) {
    var all = list(t.rows), first = cells(all[0]), em = parseFloat(getComputedStyle(first[0]).fontSize);
    var least = [], want = [];
    first.forEach(function (x, i) {
      var long = 3, words = 6;
      all.forEach(function (r) {
        var text = r.children[i] ? r.children[i].textContent.trim() : '';
        words = Math.max(words, Math.min(40, text.length));
        text.split(/[\s-]+/).forEach(function (w) { long = Math.max(long, Math.min(16, w.length + 1)); });
      });
      least[i] = (long * .64 + .9) * em;
      want[i] = words;
    });
    function sum(a) { return a.reduce(function (x, y) { return x + y; }, 0); }
    var spare = Math.max(0, inner(t.parentElement) - sum(least)), whole = sum(least) + spare;
    list(t.querySelectorAll('colgroup')).forEach(function (g) { g.remove(); });
    t.style.tableLayout = 'fixed';
    first.forEach(function (x, i) { x.style.width = 100 * (least[i] + spare * want[i] / sum(want)) / whole + '%'; });
  }
  function tables(slide) {
    list(slide.querySelectorAll('table')).forEach(function (t) {
      if (t.closest('.html-widget')) return;
      var all = list(t.rows), body = all.filter(function (r) { return !r.closest('thead'); });
      var spans = all.some(function (r) { return cells(r).some(function (c) { return c.colSpan > 1 || c.rowSpan > 1; }); });
      var width = all.length ? all[0].children.length : 0, numbers = [];
      if (!spans) for (var c = 0; c < width; c++) {
        var words = body.map(function (r) { return r.children[c] ? r.children[c].textContent.trim() : ''; }).filter(function (x) { return x && x !== 'NA' && x !== '—'; });
        numbers[c] = words.length > 0 && words.every(numeric);
        all.forEach(function (r) {
          var x = r.children[c];
          if (!x) return;
          x.style.textAlign = numbers[c] ? 'center' : 'left';
          if (numbers[c] && !r.closest('thead')) x.style.whiteSpace = 'nowrap';
        });
      }
      var room = inner(t.parentElement);
      function wide() { return t.offsetWidth > room + 1; }
      function deep() { return width > 4 && all.some(function (r) { return box(r).height > 230; }); }
      if (!wide() && !deep()) return;
      (PAPER ? [.88, .76, .66] : [.88, .76]).some(function (x) { set(t, '--folio-slim', x); return !wide() && !deep(); });
      if (!wide() && !deep()) return;
      t.classList.add('folio-tight');
      all.forEach(function (r) { cells(r).forEach(function (x) { if (!/[^\s\u2010-\u2015-]{16,}/.test(x.textContent)) x.classList.add('folio-word'); }); });
      var narrow = all.some(function (r) { return cells(r).some(function (x) { return x.clientWidth < 74 && x.textContent.trim().length > 6; }); });
      if (!wide() && !narrow && !deep()) return;
      if (spans || width < 5) {
        if (wide() && !spans) hold(t);
        function tight() { return all.some(function (r) { return cells(r).some(function (x) { return x.scrollWidth > x.clientWidth + 1; }); }); }
        if (!spans && t.style.tableLayout === 'fixed') [.6, .54, .48].some(function (x) {
          if (!tight()) return true;
          set(t, '--folio-slim', x);
          hold(t);
          return false;
        });
        if (wide()) all.forEach(function (r) { cells(r).forEach(function (x) { x.classList.remove('folio-word'); x.style.whiteSpace = ''; }); });
        return;
      }
      t.classList.remove('folio-tight');
      set(t, '--folio-slim', .8);
      var main = PAPER ? [] : holder(slide);
      if (main.length === 1 && (main[0] === t || main[0].contains(t)) && !t.closest('.columns, .quarto-layout-row, li, .callout, .panel-tabset')) {
        list(t.querySelectorAll('colgroup')).forEach(function (g) { g.remove(); });
        t.classList.add('folio-wide');
        var across = frame([t]), said = t.caption && make('p', 'caption');
        across.classList.add('folio-across');
        if (said) {
          list(t.caption.childNodes).forEach(function (n) { said.appendChild(n); });
          t.caption.remove();
          across.before(said);
        }
        if (!numbers[0] && cells(all[0])[0].offsetWidth < room * .36) t.classList.add('folio-pin');
        return;
      }
      var least = cells(all[0]).map(function (x, i) { return Math.min(numbers[i] ? x.offsetWidth : 190, Math.max(x.offsetWidth, 70)); });
      var keep = !numbers[0], first = keep ? 1 : 0, stub = keep ? least[0] : 0;
      var total = least.reduce(function (a, b) { return a + b; }, 0) - stub;
      var parts = [], tight = 0, most = Math.min(width - first, 24);
      for (var many = Math.min(most, Math.max(2, Math.ceil(total / Math.max(1, room - stub)))); many <= most; many++) {
        parts.forEach(function (p) { p.remove(); });
        parts = [];
        for (var n = 0; n < many; n++) {
          var from = first + Math.round((width - first) * n / many), to = first + Math.round((width - first) * (n + 1) / many);
          var part = twin(t);
          if (n) unid(part);
          if (n && part.caption) part.caption.remove();
          part.querySelectorAll('colgroup').forEach(function (g) { g.remove(); });
          list(part.rows).forEach(function (r) {
            cells(r).forEach(function (x, i) { if (!(keep && i === 0) && (i < from || i >= to)) x.remove(); });
          });
          parts.push(part);
        }
        parts.forEach(function (p) { t.before(p); });
        tight = [1, .9, .8, .7, .62].filter(function (x) {
          parts.forEach(function (p) { set(p, '--folio-slim', x); });
          return parts.every(function (p) { return p.offsetWidth <= room + 1; });
        })[0];
        if (tight) break;
      }
      if (!parts.length) return hold(t);
      t.remove();
      parts.forEach(function (p) { set(p, '--folio-slim', tight || .62); if (!tight) { p.classList.add('folio-tight'); hold(p); } });
    });
  }
  function maths(slide) {
    list(slide.querySelectorAll('mjx-container, .katex-display > .katex, .MathJax_Display, .MathJax')).forEach(function (m) {
      if (m.matches('.MathJax') && m.closest('.MathJax_Display')) return;
      var up = m.parentElement;
      while (up && getComputedStyle(up).display.indexOf('inline') === 0) up = up.parentElement;
      var core = m.querySelector('mjx-math, .MathJax > .math, .MathJax > nobr') || m;
      var need = Math.max(box(core).width, m.scrollWidth), space = inner(up);
      if (need <= space + 1) return;
      var share = 97 * space / need, top = m;
      while (top.parentElement !== slide) top = top.parentElement;
      var alone = top.matches('p, .math') && top.querySelectorAll('.math').length < 2 && !list(top.childNodes).some(function (n) { return n.nodeType === 3 && n.data.trim(); });
      if (!PAPER && share < 48 && alone && !slide.querySelector('.folio-across')) {
        m.style.fontSize = '62%';
        if (fits(slide)) return frame([top]).classList.add('folio-across');
      }
      m.style.fontSize = Math.max(26, share) + '%';
    });
  }
  async function typeset(deck, stage) {
    if (!stage.querySelector('.math')) return;
    var plugins = deck.getPlugins ? deck.getPlugins() : {};
    Object.keys(plugins).forEach(function (k) {
      if (!/math|katex/i.test(k) || !plugins[k].init) return;
      plugins[k].init(deck);
      plugins[k].init = function () {};
    });
    for (var n = 0; n < 80 && !stage.querySelector('mjx-container, .MathJax, .katex'); n++) await new Promise(function (r) { setTimeout(r, 100); });
    if (window.MathJax && MathJax.Hub) await soon(new Promise(function (r) { MathJax.Hub.Queue(r); }), 8000);
    else if (window.MathJax && MathJax.startup && MathJax.startup.promise) await soon(MathJax.startup.promise, 8000);
  }
  function titles(slide) {
    var h = heading(slide);
    if (h) step(h, [46, 40, 34, 29, 25], function () { return rows(h) <= 2; });
  }

  var ABBR = /(?:\.[a-z]|(?:^|[\s(])(?:vs|cf|ca|al|approx|dr|mr|mrs|ms|prof|st|no|nos|fig|figs|eq|vol|pp|p|ch|sec))\.$/i;
  function sentence(text) {
    var re = /[.!?]["'”’)\]]*\s+|[。！？]/g, m;
    while ((m = re.exec(text))) {
      var end = m.index + m[0].length, first = text.slice(0, end).trim(), next = text.charAt(end);
      if (!next) break;
      if (/[。！？]/.test(m[0])) return end;
      if (next === next.toLowerCase() && next !== next.toUpperCase() || ABBR.test(first)) continue;
      return end;
    }
    return text.length;
  }
  function label(caption) {
    var text = caption.textContent.replace(/\s+/g, ' ').trim(), out = make('div', 'folio-label');
    var no = text.match(/^([^\s:]+[\s\u00a0]\S*\d[\w.]*):\s*/);
    if (no) {
      out.appendChild(make('span', 'folio-count', no[1]));
      text = text.slice(no[0].length);
    }
    if (caption.querySelector('mjx-container, .math, a, code, em, strong')) {
      var whole = make('span', 'folio-name');
      list(twin(caption).childNodes).forEach(function (n) { whole.appendChild(n); });
      if (no && whole.firstChild) {
        var walk = document.createTreeWalker(whole, NodeFilter.SHOW_TEXT), left = no[0].length, n = walk.nextNode();
        while (n && !n.data.trim()) n = walk.nextNode();
        if (n) n.data = n.data.replace(/^\s+/, '').slice(left);
      }
      whole.className = 'folio-rest';
      out.appendChild(whole);
      return out;
    }
    var end = sentence(text);
    out.appendChild(make('span', 'folio-name', text.slice(0, end).trim().replace(/\.$/, '')));
    if (text.slice(end).trim()) out.appendChild(make('span', 'folio-rest', text.slice(end).trim()));
    return out;
  }
  function lone(block) {
    var figs = list(block.querySelectorAll('figure')).concat(block.matches('figure') ? [block] : []);
    var pics = images(block);
    if (pics.length !== 1 || block.querySelector('table, pre, .callout, ul, ol, .columns, .quarto-layout-panel')) return null;
    var words = block.textContent.trim(), cap = block.querySelector('figcaption, p.caption');
    if (cap && words !== cap.textContent.trim() || !cap && words) return null;
    return { picture: pics[0], caption: cap, figure: figs[0] };
  }
  function shape(p) {
    if (p.tagName === 'IMG') return p.naturalWidth / p.naturalHeight || 1.6;
    if (p.matches('.folio-film')) return 16 / 9;
    return 1.6;
  }
  function chart(slide, block, found) {
    var tall = limit(slide) - box(block).top, wide = W - 2 * SIDE, ratio = shape(found.picture);
    var most = found.picture.tagName === 'IMG' && !found.picture.closest('.cell') ? found.picture.naturalWidth : Infinity;
    function area(w, h) { w = Math.min(w, h * ratio, most); return w * w / ratio; }
    if (!found.caption) return shrink(slide, 120);
    var sizes = [1, .9, .8, .7];
    var beside = area(808, tall), below = area(wide, tall - 64);
    var grid = make('div', 'folio-chart' + (below > beside * 1.04 ? ' folio-below' : ''));
    var under = below > beside * 1.04;
    var words = label(found.caption), holder = found.figure || block, id = holder.closest('[id]');
    grid.appendChild(found.picture.closest('a') || found.picture);
    grid.appendChild(words);
    if (id && slide.contains(id) && id !== slide) grid.id = id.id;
    block.replaceWith(grid);
    var pic = Math.min(808, tall * ratio, most);
    if (!under) grid.style.gridTemplateColumns = 'minmax(0, ' + Math.round(Math.max(pic, 260)) + 'px) minmax(0, 1fr)';
    function ok() { return fits(slide) && box(words).height <= tall; }
    if (sizes.some(function (x) { set(slide, '--folio-small', x); return shrink(slide, under ? 200 : 160, ok); })) return;
    set(slide, '--folio-small', .9);
    grid.classList.remove('folio-below');
    grid.style.gridTemplateColumns = 'minmax(0, ' + Math.round(Math.max(Math.min(700, tall * ratio, most), 260)) + 'px) minmax(0, 1fr)';
    if (!PAPER) {
      grid.classList.add('folio-long');
      words.style.maxHeight = 'none';
      var view = frame(list(words.children));
      view.style.height = Math.min(tall, box(view).height) + 'px';
      shrink(slide, 160);
      return counted(slide, function () { settle(slide, view); });
    }
    var tail = words.querySelector('.folio-rest');
    if (tail) {
      var next = follow(slide, []);
      next.appendChild(make('p', '', tail.textContent));
      tail.remove();
      return shrink(slide, 160, ok);
    }
    set(slide, '--folio-small', .6);
    shrink(slide, 160);
  }
  function beside(slide, blocks) {
    var at = -1, found = null;
    blocks.forEach(function (b, i) { var f = lone(b); if (f) { at = found ? -2 : i; found = f; } });
    if (at < 0 || blocks.length < 2) return false;
    var words = blocks.filter(function (b, i) { return i !== at; });
    if (words.some(function (b) { return b.matches(SOLID + ', table, pre, .sourceCode, .cell') || b.querySelector('table, pre, img, .columns, .math.display, .MathJax_Display, mjx-container[display="true"]'); })) return false;
    var tall = limit(slide) - box(blocks[0]).top, ratio = shape(found.picture), used = 0;
    words.forEach(function (b) { used += box(b).height + 24; });
    var most = found.picture.tagName === 'IMG' && !found.picture.closest('.cell') ? found.picture.naturalWidth : Infinity;
    function area(w, h) { w = Math.min(w, Math.max(h, 0) * ratio, most); return w * w / ratio; }
    var cap = found.caption ? 48 : 0;
    if (area(628, tall - cap) <= area(W - 2 * SIDE, tall - used - cap) * 1.05) return false;
    var grid = make('div', 'folio-beside'), left = make('div');
    blocks[0].before(grid);
    words.forEach(function (b) { left.appendChild(b); });
    grid.appendChild(left);
    grid.appendChild(blocks[at]);
    if (box(left).height > tall && !PAPER) {
      shrink(slide, 160, function () { return box(blocks[at]).bottom <= limit(slide) + 1; });
      var view = frame(list(left.children));
      view.style.height = tall + 'px';
      counted(slide, function () { settle(slide, view); });
      return true;
    }
    if (box(left).height > tall) {
      words.forEach(function (b) { grid.before(b); });
      grid.before(blocks[at]);
      grid.remove();
      return false;
    }
    shrink(slide, 160);
    return fits(slide);
  }

  function clings(el) {
    return el.matches('h3, h4, h5, h6, dt') || el.matches('p') && /[:：]\s*$/.test(el.textContent) && el.textContent.length < 160;
  }
  function divide(el, y, skip) {
    var all = list(el.children).filter(function (k) { return !(skip && skip(k)); });
    var i = -1;
    all.some(function (k, n) { if (box(k).bottom > y + 1) { i = n; return true; } return false; });
    if (i < 0) return null;
    var tail = cut(all[i], y), from = tail ? i + 1 : i;
    if (!tail) while (from > 0 && clings(all[from - 1])) from--;
    if (!tail && from === 0) return null;
    var out = all.slice(from);
    if (tail) out.unshift(tail);
    out.forEach(function (n) { n.remove(); });
    return out;
  }
  function shell(el) { var s = el.cloneNode(false); s.removeAttribute('id'); return s; }
  function cutList(el, y) {
    var items = list(el.children), i = -1;
    items.some(function (k, n) { if (box(k).bottom > y + 1) { i = n; return true; } return false; });
    if (i < 0) return null;
    var inner = null, item = items[i];
    if (box(item).top < y - 60 && box(item).height > 110) inner = cut(item, y, true);
    if (!inner && i === 0) return null;
    var rest = shell(el), start = el.start || 1;
    if (inner) { inner.classList.add('folio-rest'); rest.appendChild(inner); }
    items.slice(inner ? i + 1 : i).forEach(function (k) { rest.appendChild(k); });
    if (el.tagName === 'OL') rest.setAttribute('start', start + i + (inner ? 1 : 0));
    return rest;
  }
  function cutTable(el, y) {
    var body = list(el.rows).filter(function (r) { return !r.closest('thead, tfoot'); });
    var n = body.length, i = -1;
    body.some(function (r, k) { if (box(r).bottom > y + 1) { i = k; return true; } return false; });
    if (i < 0) { if (box(el).bottom <= y + 1) return null; i = n - 2; }
    if (n - i < 2 && i > 3) i = n - 2;
    function safe(k) { return !body.slice(0, k).some(function (r, m) { return cells(r).some(function (c) { return m + c.rowSpan > k; }); }); }
    while (i > 1 && !safe(i)) i--;
    if (i < (box(body[0]).height > 110 ? 1 : 2) || i >= n) return null;
    var head = el.tHead && el.tHead.rows[0] || body[0];
    var widths = cells(head).map(function (c) { return box(c).width; }), whole = box(el).width;
    var rest = shell(el), plain = cells(head).every(function (c) { return c.colSpan === 1; });
    [el, rest].forEach(function (t) { if (plain) t.style.tableLayout = 'fixed'; });
    if (plain) cells(head).forEach(function (c, k) { c.style.width = 100 * widths[k] / whole + '%'; });
    list(el.querySelectorAll(':scope > colgroup')).forEach(function (g) { if (plain) g.remove(); else rest.appendChild(g.cloneNode(true)); });
    if (el.tHead) rest.appendChild(unid(twin(el.tHead)));
    var last = null, copy = null;
    body.slice(i).forEach(function (r) {
      if (r.parentElement !== last) { last = r.parentElement; copy = shell(last); rest.appendChild(copy); }
      copy.appendChild(r);
    });
    if (!el.tHead && plain) cells(rest.rows[0]).forEach(function (c, k) { c.style.width = 100 * widths[k] / whole + '%'; });
    if (el.tFoot) rest.appendChild(el.tFoot);
    return rest;
  }
  function cutCode(el, y) {
    var code = el.querySelector('code');
    if (!code || el.querySelector('[data-code-line-numbers]') || el.matches('[data-code-line-numbers]')) return null;
    var pad = parseFloat(getComputedStyle(code).paddingBottom) || 0;
    var lines = code.matches('.sourceCode') ? list(code.children).filter(function (s) { return s.tagName === 'SPAN'; }) : [];
    if (lines.length > 3) {
      var n = lines.length, i = -1;
      lines.some(function (l, k) { if (box(l).bottom > y - pad) { i = k; return true; } return false; });
      if (i < 0) i = n - 2;
      if (n - i < 2) i = n - 2;
      for (var b = i; b > Math.max(2, i - 7); b--) if (!lines[b - 1].textContent.trim()) { i = b; break; }
      if (i < 3) return null;
      var rest = el.cloneNode(true), copy = rest.querySelector('code');
      var marks = list(copy.children).filter(function (s) { return s.tagName === 'SPAN'; });
      while (copy.firstChild && copy.firstChild !== marks[i]) copy.firstChild.remove();
      while (lines[i - 1].nextSibling) lines[i - 1].nextSibling.remove();
      return unid(rest);
    }
    var text = code.textContent.split('\n'), whole = code.textContent, count = text.length;
    if (count < 5) return null;
    code.textContent = '';
    var probes = text.map(function (t) { var s = make('span', '', t || ' '); s.style.display = 'block'; s.style.lineHeight = 'inherit'; code.appendChild(s); return s; });
    var j = -1;
    probes.some(function (l, k) { if (box(l).bottom > y - pad) { j = k; return true; } return false; });
    code.textContent = whole;
    if (j < 0) j = count - 2;
    if (count - j < 2) j = count - 2;
    if (j < 3) return null;
    var after = unid(twin(el));
    code.textContent = text.slice(0, j).join('\n');
    after.querySelector('code').textContent = text.slice(j).join('\n');
    return after;
  }
  function cutText(el, y) {
    var walk = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, { acceptNode: function (n) { return n.parentElement.closest('mjx-container, .katex, a, sup, code') ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT; } });
    var r = document.createRange(), high = parseFloat(getComputedStyle(el).lineHeight), top = box(el).top;
    var total = Math.round(box(el).height / high), keep = Math.min(Math.floor((y - top + 2) / high), total - 2);
    if (keep < 2) return null;
    var edge = top + keep * high + high * .3, spots = [], node, over = false;
    while (!over && (node = walk.nextNode())) {
      var re = /\S+/g, m;
      while ((m = re.exec(node.data))) {
        r.setStart(node, m.index); r.setEnd(node, m.index + 1);
        var q = r.getBoundingClientRect();
        if (q.bottom > edge) { over = true; break; }
        spots.push([node, m.index, q.top]);
      }
    }
    if (!over) return null;
    var pick = [node, m.index], least = top + keep * high * .55;
    for (var i = spots.length - 1; i > 0 && spots[i][2] > least; i--) {
      var before = spots[i][0].data.slice(0, spots[i][1]);
      if (/[.!?。！？]["'”’)\]]*\s*$/.test(before) && !ABBR.test(before.trim())) { pick = spots[i]; break; }
    }
    r.setStart(pick[0], pick[1]);
    r.setEndAfter(el.lastChild);
    var piece = r.extractContents(), rest = shell(el);
    rest.appendChild(piece);
    return rest;
  }
  function cut(el, y, item) {
    if (el.matches(SOLID)) return null;
    if (el.matches('ul, ol')) return cutList(el, y);
    if (el.matches('table')) return cutTable(el, y);
    if (el.matches('pre, div.sourceCode')) return cutCode(el, y);
    if (el.matches('p, dd') || item && !list(el.children).some(function (k) { return k.matches('ul, ol, p, div, pre, table, blockquote'); })) return cutText(el, y);
    if (!el.matches('div, section, figure, blockquote, li, dl, details')) return null;
    var out = divide(el, y);
    if (!out) return null;
    var rest = shell(el), top = list(el.children).filter(function (k) { return k.matches('figcaption, .callout-title, .callout-header'); })[0];
    if (top) rest.appendChild(unid(twin(top)));
    out.forEach(function (n) { rest.appendChild(n); });
    return rest;
  }

  function loosen(slide) {
    var did = false;
    list(slide.querySelectorAll('.columns')).forEach(function (c) {
      list(c.children).forEach(function (col) { list(col.childNodes).forEach(function (n) { c.before(n); }); });
      c.remove();
      did = true;
    });
    if (!did) list(slide.querySelectorAll('.quarto-layout-row')).forEach(function (c) {
      list(c.children).forEach(function (k) { k.style.width = ''; c.before(k); });
      c.remove();
      did = true;
    });
    return did;
  }
  function wrap(slide) {
    var solid = 'ul, ol, p, div, pre, table, blockquote, figure, dl';
    list(slide.querySelectorAll('li, dd, .column, .callout-content')).forEach(function (li) {
      if (!list(li.children).some(function (k) { return k.matches(solid); })) return;
      var run = null;
      list(li.childNodes).forEach(function (n) {
        if (n.nodeType === 1 && n.matches(solid)) { run = null; return; }
        if (!run && n.nodeType === 3 && !n.data.trim()) return;
        if (!run) { run = make('p', 'folio-own'); li.insertBefore(run, n); }
        run.appendChild(n);
      });
    });
  }
  function frame(kids) {
    var view = make('div', 'folio-roll'), inside = make('div', 'folio-in');
    kids[0].before(view);
    kids.forEach(function (k) { inside.appendChild(k); });
    view.appendChild(inside);
    return view;
  }
  function unframe(view) {
    list(view.firstChild.childNodes).forEach(function (k) { view.before(k); });
    view.remove();
  }
  function holder(slide) {
    var kids = flow(slide), room = limit(slide) - box(kids[0]).top;
    for (var n = 0; n < 14; n++) {
      var big = kids.filter(function (k) { return box(k).height > room * .5; });
      if (big.length !== 1) break;
      var one = big[0], rest = kids.reduce(function (sum, k) { return sum + (k === one ? 0 : box(k).height); }, 0);
      if (rest > room * .36 || one.matches('p, ul, ol, dl, blockquote')) break;
      kids = [one];
      if (one.matches('div.sourceCode')) return list(one.children);
      if (!one.matches('div, figure') || one.matches('.columns, .quarto-layout-row, .panel-tabset, .html-widget, .folio-roll, .folio-chart, .folio-beside')) break;
      if (list(one.childNodes).some(function (k) { return k.nodeType === 3 && k.data.trim(); })) break;
      var inside = list(one.children).filter(function (k) { return !k.matches('style, script') && k.getClientRects().length && getComputedStyle(k).position !== 'absolute'; });
      if (!inside.length) break;
      kids = inside;
    }
    return kids;
  }
  function atoms(view) {
    var top = box(view).top - view.scrollTop, out = [], range = document.createRange(), text;
    function add(el, r) { if (r.height > 2) out.push({ el: el, top: r.top - top, bottom: r.bottom - top }); }
    var cap = view.querySelector('thead'), long = Math.min(view.clientHeight * .64, view.clientHeight - PEEK - (cap ? box(cap).height : 0));
    function whole(el) { var r = el.closest('tr'); return r && box(r).height <= long ? r : null; }
    list(view.querySelectorAll('tr')).forEach(function (r) { if (!r.closest('.html-widget') && whole(r)) add(r, box(r)); });
    list(view.querySelectorAll('img, svg, canvas, video, iframe, .html-widget, mjx-container[display="true"], .MathJax_Display, .katex-display')).forEach(function (m) {
      if (!whole(m) && !m.parentElement.closest('svg, .html-widget')) add(m, box(m));
    });
    var walk = document.createTreeWalker(view, NodeFilter.SHOW_TEXT);
    while ((text = walk.nextNode())) {
      if (!text.data.trim() || whole(text.parentElement) || text.parentElement.closest('svg, .html-widget, script, style, mjx-container, .MathJax, .katex')) continue;
      range.selectNodeContents(text);
      list(range.getClientRects()).forEach(function (r) { add(text.parentElement, r); });
    }
    return out.sort(function (a, b) { return a.top - b.top; });
  }
  function lines(view) {
    var tall = view.clientHeight, total = view.scrollHeight, all = atoms(view), out = [{ at: 0 }];
    function start(a) {
      if (a.start == null) a.start = begin(a);
      return a.start;
    }
    function begin(a) {
      var t = a.el.closest('tr') && a.el.closest('table');
      if (t && t.tHead && !a.el.closest('thead')) return a.top - box(t.tHead).height;
      var before = all.reduce(function (n, x) { return x.bottom <= a.top + 3 ? Math.max(n, x.bottom) : n; }, 0);
      return a.top - Math.max(0, Math.min(10, a.top - before - 1));
    }
    for (var n = 0; n < 400; n++) {
      var y = out[out.length - 1].at, end = y + tall - PEEK;
      if (total - y <= tall + 1) break;
      var cut = all.reduce(function (best, a) { return a.bottom > end && a.top > y + tall * .25 && (!best || start(a) < start(best)) ? a : best; }, null);
      var next = cut ? Math.max(start(cut), y + 24) : end;
      if (total - next < tall) {
        var last = all.filter(function (a) { return total - start(a) <= tall + .5; })[0];
        if (last && start(last) > y + 4) { cut = last; next = start(last); }
      }
      out.push({ at: next, el: cut && cut.el });
    }
    return { stops: out, spare: Math.max(0, out[out.length - 1].at + tall - total) };
  }
  function across(view) {
    var t = view.querySelector('table'), wide = view.clientWidth, total = view.scrollWidth, out = [{ at: 0 }], left = box(view).left - view.scrollLeft;
    if (total <= wide + 1 || !view.classList.contains('folio-across')) return { stops: out, spare: 0 };
    if (!t) {
      while (out.length < 40 && total - out[out.length - 1].at > wide + 1) out.push({ at: Math.min(total - wide, out[out.length - 1].at + wide - 150) });
      return { stops: out, spare: 0 };
    }
    var cols = cells(t.rows[0]).map(function (c) { return { el: c, from: box(c).left - left, to: box(c).right - left }; });
    var pin = t.classList.contains('folio-pin') ? cols.shift().to : 0;
    for (var n = 0; n < 40; n++) {
      var x = out[out.length - 1].at, end = x + wide - 90;
      if (total - x <= wide + 1) break;
      var cut = cols.filter(function (c) { return c.to > end && c.from - pin > x + 4; })[0], next = cut ? cut.from - pin : end;
      if (total - next < wide) {
        var last = cols.filter(function (c) { return total - (c.from - pin) <= wide + .5; })[0];
        if (last && last.from - pin > x + 4) { cut = last; next = last.from - pin; }
      }
      out.push({ at: next, el: cut && cut.el });
    }
    return { stops: out, spare: Math.max(0, out[out.length - 1].at + wide - total) };
  }
  function settle(slide, view, quiet) {
    var inside = view.firstChild, stops = [];
    inside.style.paddingRight = inside.style.paddingBottom = '';
    list(slide.querySelectorAll('.folio-stop')).forEach(function (m) { if (m.folioView === view) m.remove(); });
    var side = across(view), down = lines(view);
    inside.style.paddingRight = side.spare ? side.spare + 'px' : '';
    inside.style.paddingBottom = down.spare ? down.spare + 'px' : '';
    side.stops.forEach(function (x) { down.stops.forEach(function (y) { stops.push({ x: x.at, y: y.at, el: y.el || x.el }); }); });
    view.folioStops = stops;
    view.folioTall = view.scrollHeight;
    view.folioQuiet = quiet;
    view.folioTable = !!view.querySelector('thead') && list(inside.children).every(function (k) { return k.matches('table') || !k.textContent.trim() || k.querySelector('table'); });
    view.tabIndex = 0;
    view.setAttribute('role', 'region');
    view.setAttribute('aria-label', heading(slide) ? heading(slide).textContent.trim() : 'More');
    view.setAttribute('data-prevent-swipe', '');
    if (quiet) return;
    var mixed = !!slide.querySelector('.fragment:not(.folio-stop)');
    stops.slice(1).forEach(function (s) {
      var mark = make('span', 'fragment folio-stop'), at = s.el && s.el.closest('td, th, li, p, dd, dt, h3, h4, h5, h6, figcaption, code, div, tr');
      if (at && at.tagName === 'TR') at = at.children[0];
      mark.setAttribute('aria-hidden', 'true');
      mark.folioView = view;
      if (mixed && at && view.contains(at) && at !== view) return at.insertBefore(mark, at.firstChild);
      var box = slide.querySelector('.folio-marks') || slide.appendChild(make('div', 'folio-marks'));
      box.appendChild(mark);
    });
    var part = heading(slide) && heading(slide).querySelector('.folio-part');
    if (part && stops.length > 1) part.textContent = '1/' + stops.length;
  }
  function counted(slide, work) {
    var h = heading(slide), part = make('span', 'folio-part', '88/88');
    if (h) h.appendChild(part);
    var out = work(), views = list(slide.querySelectorAll('.folio-roll')).filter(function (v) { return v.folioStops && v.folioStops.length > 1; });
    if (views.length !== 1 || !slide.querySelector('.folio-stop')) part.remove();
    return out;
  }
  function trim(slide, view) {
    view.style.height = Math.ceil(box(view).height) + 'px';
    for (var n = 0; n < 5; n++) {
      var over = lowest(slide) - limit(slide);
      if (over < .5) break;
      view.style.height = Math.max(60, parseFloat(view.style.height) - over) + 'px';
    }
    return parseFloat(view.style.height);
  }
  function roll(slide) {
    var tabs = slide.querySelector('.panel-tabset');
    if (tabs) {
      list(tabs.querySelectorAll('.tab-content > *')).forEach(function (p) {
        if (!p.children.length) return;
        var shut = p.getAttribute('hidden');
        p.removeAttribute('hidden');
        var view = frame(list(p.children)), left = limit(slide) - box(view).top;
        if (box(view).height > left) { view.style.height = left + 'px'; settle(slide, view, true); } else unframe(view);
        if (shut !== null) p.setAttribute('hidden', shut);
      });
      return fits(slide);
    }
    var cols = slide.querySelector('.columns');
    if (cols) {
      var room = limit(slide) - box(cols).top;
      if (room > 200) list(cols.children).forEach(function (c) {
        if (!c.children.length || box(c).height <= room) return;
        var view = frame(list(c.children));
        view.style.height = room - (box(c).height - box(view).height) + 'px';
        settle(slide, view);
      });
      if (fits(slide)) return true;
      list(cols.querySelectorAll('.folio-roll')).forEach(unframe);
      list(slide.querySelectorAll('.folio-stop, .folio-marks')).forEach(function (m) { m.remove(); });
    }
    var kids = holder(slide), view = kids.length === 1 && kids[0].matches('.folio-roll') ? kids[0] : frame(kids);
    if (trim(slide, view) < 200 && view.parentElement !== slide && !view.classList.contains('folio-across')) {
      unframe(view);
      view = frame(flow(slide));
      trim(slide, view);
    }
    settle(slide, view);
    return fits(slide);
  }
  function edges(view) {
    var down = view.scrollHeight - view.clientHeight - view.scrollTop > 8, side = view.classList.contains('folio-across') && view.scrollWidth - view.clientWidth - view.scrollLeft > 2;
    view.classList.toggle('folio-down', down);
    view.classList.toggle('folio-up', view.scrollTop > 2 && !view.folioTable);
    view.classList.toggle('folio-side-more', side);
    var slide = view.closest('section'), h = slide && heading(slide), part = h && h.querySelector('.folio-part'), stops = view.folioStops || [];
    if (!part || stops.length < 2 || slide.querySelectorAll('.folio-roll').length > 1) return;
    var now = 0, near = Infinity;
    stops.forEach(function (s, i) { var d = Math.abs(s.x - view.scrollLeft) * 3 + Math.abs(s.y - view.scrollTop); if (d < near - 1) { near = d; now = i; } });
    part.textContent = now + 1 + '/' + stops.length;
  }
  function sync(slide, calm) {
    if (!slide) return;
    list(slide.querySelectorAll('.folio-roll')).forEach(function (view) {
      var stops = view.folioStops || [], n = list(slide.querySelectorAll('.folio-stop')).filter(function (m) { return m.folioView === view && m.classList.contains('visible'); }).length;
      var s = stops[Math.min(n, stops.length - 1)];
      if (!s) return;
      view.folioHand = false;
      view.scrollTo({ left: s.x, top: s.y, behavior: calm || CALM.matches ? 'instant' : 'smooth' });
      edges(view);
    });
  }
  function rolling(deck) {
    var stage = deck.getSlidesElement();
    list(stage.querySelectorAll('.folio-roll')).forEach(function (view) {
      var from = null;
      view.addEventListener('scroll', function () { edges(view); }, { passive: true });
      ['wheel', 'touchmove'].forEach(function (type) { view.addEventListener(type, function () { view.folioHand = true; }, { passive: true }); });
      view.addEventListener('touchstart', function (e) { from = e.touches.length === 1 ? [e.touches[0].clientX, e.touches[0].clientY] : null; }, { passive: true });
      view.addEventListener('touchend', function (e) {
        if (!from || view.scrollWidth > view.clientWidth + 2) return;
        var dx = e.changedTouches[0].clientX - from[0], dy = e.changedTouches[0].clientY - from[1];
        if (Math.abs(dx) > 60 && Math.abs(dx) > 2 * Math.abs(dy)) { if (dx < 0) deck.next(); else deck.prev(); }
      }, { passive: true });
      edges(view);
    });
    function moved(e, by) {
      var slide = e.fragment && e.fragment.closest('section'), view = e.fragment && e.fragment.folioView;
      if (!slide) return;
      if (view && view.folioHand) {
        var n = list(slide.querySelectorAll('.folio-stop')).filter(function (m) { return m.folioView === view && m.classList.contains('visible'); }).length, s = view.folioStops[n];
        var past = by > 0 ? s.y <= view.scrollTop + 4 && s.x <= view.scrollLeft + 4 : s.y >= view.scrollTop - 4 && s.x >= view.scrollLeft - 4;
        if (past) return void setTimeout(function () { if (by > 0) deck.next(); else deck.prev(); }, 0);
      }
      sync(slide, false);
    }
    deck.on('fragmentshown', function (e) { moved(e, 1); });
    deck.on('fragmenthidden', function (e) { moved(e, -1); });
    deck.on('slidechanged', function (e) { sync(e.currentSlide, true); });
    deck.on('ready', function (e) { sync(e.currentSlide || deck.getCurrentSlide(), true); });
  }
  function follow(slide, rest) {
    var next = shell(slide);
    next.classList.add('folio-more');
    next.removeAttribute('data-auto-animate');
    var h = heading(slide);
    if (h) next.appendChild(unid(twin(h)));
    rest.forEach(function (n) { next.appendChild(n); });
    list(slide.children).forEach(function (k) { if (k.matches('aside')) next.appendChild(unid(twin(k))); });
    slide.after(next);
    return next;
  }
  function squeeze(slide) {
    var done = [.8, .7, .6, .5].some(function (x) {
      set(slide, '--folio-fit', x);
      return room(slide, 140);
    });
    if (done) return;
    set(slide, '--folio-tall', '140px');
    slide.classList.add('folio-tall');
  }
  function pages(slide) {
    var first = twin(slide), spare = document.createComment('');
    slide.before(spare);
    slide.remove();
    wrap(first);
    if (heading(first)) heading(first).appendChild(make('span', 'folio-part', '9/9'));
    function lay(less) {
      var now = first.cloneNode(true), all = [now];
      spare.after(now);
      titles(now);
      for (var n = 0; n < 60; n++) {
        if (images(now).length) { set(now, '--folio-tall', null); if (!fits(now, less)) shrink(now, 300, function () { return fits(now, less); }) || set(now, '--folio-tall', '380px'); }
        if (fits(now, less)) break;
        var rest = divide(now, limit(now) - less, function (k) { return k.matches(HEAD) || aside(k); });
        if (!rest) {
          if (!less && loosen(now)) continue;
          if (less) return { all: all, bad: true };
          squeeze(now);
          break;
        }
        now = follow(now, rest);
        all.push(now);
      }
      return { all: all };
    }
    var best = lay(0), count = best.all.length;
    if (count > 1) {
      var low = 0, high = H * .5;
      for (var n = 0; n < 6; n++) {
        best.all.forEach(function (s) { s.remove(); });
        var mid = (low + high) / 2;
        best = lay(mid);
        if (!best.bad && best.all.length === count) low = mid; else high = mid;
      }
      best.all.forEach(function (s) { s.remove(); });
      best = lay(low);
    }
    spare.remove();
    if (best.all.length === 1 && heading(best.all[0])) heading(best.all[0]).querySelector('.folio-part').remove();
    if (best.all.length > 1) best.all.forEach(function (s, i) {
      var h = heading(s);
      if (h) h.querySelector('.folio-part').textContent = (i + 1) + '/' + best.all.length;
      footnotes(s, best.all, i);
      var alone = flow(s), found = alone.length === 1 && lone(alone[0]);
      if (found) { set(s, '--folio-tall', null); chart(s, alone[0], found); }
    });
    return best.all;
  }
  function footnotes(slide, all, i) {
    list(slide.querySelectorAll(':scope > aside:not(.notes) li')).forEach(function (li) {
      var no = (li.id || li.getAttribute('data-no') || '').replace(/\D/g, '');
      var here = list(slide.querySelectorAll('sup')).some(function (s) { return !s.closest('aside') && s.textContent.trim() === no; });
      if (no && !here) li.remove(); else if (no) li.value = +no;
    });
    list(slide.querySelectorAll(':scope > aside:not(.notes)')).forEach(function (a) { if (!a.textContent.trim()) a.remove(); });
  }

  function films(slide) {
    list(slide.querySelectorAll('iframe, video')).forEach(function (f) {
      if (f.closest('.html-widget') || f.getAttribute('width') || f.getAttribute('height') || f.style.width || f.style.height || f.matches('.r-stretch')) return;
      f.classList.add('folio-film');
    });
  }
  function grids(slide) {
    var all = list(slide.querySelectorAll('.datatables')).filter(function (g) { return g.querySelector('table'); });
    if (!all.length) return;
    function wide() { return all.some(function (g) { return g.scrollWidth > g.clientWidth + 1; }); }
    if ([.82, .74, .66, .6, .54].some(function (x) { set(slide, '--folio-grid', x); return !wide() && fits(slide); })) return;
    var over = lowest(slide) - limit(slide);
    all.forEach(function (g) {
      set(slide, '--folio-grid-tall', Math.max(180, box(g).height - Math.max(0, over)) + 'px');
      g.classList.add('folio-scroll');
      g.tabIndex = 0;
    });
  }
  function diagrams(slide) {
    list(slide.querySelectorAll('svg.mermaid-js, .mermaid svg, svg[id^="mermaid"]')).forEach(function (g) {
      var v = g.viewBox && g.viewBox.baseVal;
      if (!v || !v.width || g.dataset.folio) return;
      var up = g.parentElement, most = limit(slide) - box(g).top, scale;
      while (up && !up.clientWidth) up = up.parentElement;
      scale = Math.min(1.7, inner(up) / v.width, Math.max(most, 160) / v.height);
      g.dataset.folio = 1;
      g.style.maxWidth = 'none';
      g.style.width = v.width * scale + 'px';
      g.style.height = v.height * scale + 'px';
    });
  }
  function again(deck, slide) {
    var stale = list(slide.querySelectorAll('.folio-roll')).filter(function (v) {
      return v.folioStops && v.offsetParent && Math.abs(v.scrollHeight - v.folioTall) > 1 && !list(slide.querySelectorAll('.folio-stop.visible')).some(function (m) { return m.folioView === v; });
    });
    if (!stale.length) return;
    stale.forEach(function (v) { settle(slide, v, v.folioQuiet); });
    if (deck.syncFragments) deck.syncFragments(slide);
    return true;
  }
  function late(deck) {
    function look() {
      var slide = deck.getCurrentSlide(), root = deck.getRevealElement();
      if (!slide) return;
      root.classList.add('folio-measuring');
      var moved = false;
      try {
        diagrams(slide);
        if (!slide.querySelector('.folio-scroll')) grids(slide);
        moved = again(deck, slide);
      } finally { root.classList.remove('folio-measuring'); }
      if (moved) sync(slide, true);
    }
    deck.on('slidechanged', function () { look(); setTimeout(look, 250); });
    deck.on('ready', function () { look(); setTimeout(look, 250); setTimeout(look, 1200); });
  }
  function fit(slide) {
    if (slide.querySelector('#refs')) slide.classList.remove('scrollable', 'smaller');
    if (slide.classList.contains('scrollable')) return;
    films(slide);
    grids(slide);
    titles(slide);
    var blocks = flow(slide), h = heading(slide);
    if (!blocks.length) {
      if (!h || list(slide.children).some(function (k) { return k.matches('.absolute'); }) || slide.hasAttribute('data-background-image')) return;
      slide.classList.add('folio-line');
      if (!slide.hasAttribute('data-background-color')) {
        slide.setAttribute('data-background-color', 'var(--folio-banner)');
        slide.classList.add('folio-ours');
      }
      var middle = make('div', 'folio-middle');
      h.before(middle);
      middle.appendChild(h);
      step(h, [100, 86, 74, 62, 52, 44, 36, 30], function () { return box(h).height <= 460 && h.scrollWidth <= W - 2 * SIDE; });
      return;
    }
    tables(slide);
    maths(slide);
    blocks = flow(slide);
    var side = slide.querySelector('.folio-across');
    if (side) {
      counted(slide, function () { if (fits(slide)) settle(slide, side); else roll(slide); });
      if (fits(slide)) return;
    }
    var found = blocks.length === 1 && lone(blocks[0]);
    if (found) return chart(slide, blocks[0], found);
    if (beside(slide, blocks)) return;
    set(slide, '--folio-tall', null);
    if (fits(slide)) return;
    var half = Math.max(230, (limit(slide) - box(blocks[0]).top) * .5);
    if (shrink(slide, half)) return;
    var close = [.95, .9, .86].some(function (x) {
      set(slide, '--folio-fit', x);
      return room(slide, half);
    });
    if (close) return;
    set(slide, '--folio-fit', null);
    set(slide, '--folio-tall', null);
    if (slide.querySelector('.panel-tabset') && !PAPER && counted(slide, function () { return roll(slide); })) return;
    if (slide.querySelector('.html-widget, .panel-tabset') || slide.hasAttribute('data-auto-animate')) return squeeze(slide);
    if (slide.querySelector('.columns')) {
      if ((slide.querySelector('.columns table') ? [.86] : [.8, .72]).some(function (x) { set(slide, '--folio-fit', x); return room(slide, 220); })) return;
      set(slide, '--folio-fit', null);
      set(slide, '--folio-tall', null);
    }
    if (PAPER) return pages(slide);
    if (images(slide).length) set(slide, '--folio-tall', '430px');
    if (!counted(slide, function () { return roll(slide); })) squeeze(slide);
  }

  function opening(slide) {
    if (!slide || !slide.querySelector('.title')) return;
    var card = make('div', 'folio-card'), meta = make('div', 'folio-meta');
    var title = slide.querySelector('.title'), sub = slide.querySelector('.subtitle'), date = slide.querySelector('.date');
    var people = list(slide.querySelectorAll('.quarto-title-author')).map(function (a) {
      var name = a.querySelector('.quarto-title-author-name');
      return { name: name ? name.textContent.trim() : a.textContent.trim(), places: list(a.querySelectorAll('.quarto-title-affiliation')).map(function (p) { return p.textContent.trim(); }).filter(Boolean) };
    }).filter(function (p) { return p.name; });
    if (!people.length) people = list(slide.querySelectorAll('p.author, .author')).map(function (a) { return { name: a.textContent.trim(), places: [] }; }).filter(function (p) { return p.name; });
    var notes = list(slide.querySelectorAll(':scope > aside'));
    card.appendChild(title);
    if (sub && sub.textContent.trim()) card.appendChild(sub);
    if (people.length) {
      var who = make('div');
      who.appendChild(make('p', 'folio-tag', people.length > 1 ? 'Authors' : 'Author'));
      if (people.length < 4) people.forEach(function (p) {
        who.appendChild(make('p', '', p.name));
        if (p.places.length) who.appendChild(make('p', 'folio-place', p.places.join(', ')));
      }); else {
        who.appendChild(make('p', '', people.map(function (p) { return p.name; }).join(', ')));
        var places = [];
        people.forEach(function (p) { p.places.forEach(function (x) { if (places.indexOf(x) < 0) places.push(x); }); });
        if (places.length) who.appendChild(make('p', 'folio-place', places.join(', ')));
      }
      meta.appendChild(who);
    }
    if (date && date.textContent.trim()) {
      var when = make('div');
      when.appendChild(make('p', 'folio-tag', 'Date'));
      when.appendChild(make('p', '', date.textContent.trim()));
      meta.appendChild(when);
    }
    var open = make('div', 'folio-open');
    open.appendChild(card);
    if (meta.children.length) open.appendChild(meta);
    slide.replaceChildren(open);
    notes.forEach(function (n) { slide.appendChild(n); });
    if (people.length > 3) meta.style.gridTemplateColumns = 'minmax(0, 3fr) minmax(0, 1fr)';
    var names = list(meta.querySelectorAll('p:not(.folio-tag, .folio-place)')), places = list(meta.querySelectorAll('.folio-place'));
    function small() { return !meta.children.length || box(meta).height <= 200; }
    function inside() { return box(title).top - box(card).top >= 50 && title.scrollWidth <= title.clientWidth + 1; }
    [[28, 18], [24, 17], [21, 16], [19, 15]].some(function (x) {
      names.forEach(function (p) { p.style.fontSize = x[0] + 'px'; });
      places.forEach(function (p) { p.style.fontSize = x[1] + 'px'; });
      return small();
    });
    if (sub) step(sub, [30, 27, 24, 22], function () { return box(sub).height <= 130; });
    var kept = small(), next = null;
    if (kept) step(title, [96, 84, 74, 64, 56, 48, 42], inside);
    if (kept && inside()) return;
    function carry(el) {
      if (!next) {
        next = make('section', 'slide level2 folio-people');
        slide.after(next);
      }
      next.prepend(el);
    }
    if (meta.children.length) {
      names.concat(places).forEach(function (p) { p.style.fontSize = ''; });
      meta.style.gridTemplateColumns = '';
      list(meta.children).reverse().forEach(function (k) { k.className = 'folio-who'; carry(k); });
      meta.remove();
    }
    if (sub) sub.style.fontSize = '30px';
    step(title, [84, 74, 64, 56, 48, 44], inside);
    if (inside()) return;
    if (sub) carry(sub);
    step(title, [64, 56, 48, 42, 36, 32, 28, 25, 22], inside);
  }
  function chapters(stage) {
    var all = list(stage.querySelectorAll('section.title-slide.level1, section.title-slide.slide')).filter(function (s) { return s.id !== 'title-slide' && heading(s); });
    var names = all.map(function (s) { return heading(s).textContent.replace(/\s+/g, ' ').trim(); });
    all.forEach(function (s, i) {
      var h = heading(s), big = make('div', 'folio-big'), rest = flow(s), grid = make('div', 'folio-split');
      s.prepend(grid);
      s.classList.add('folio-section');
      s.classList.remove('center');
      if (all.length > 1) {
        var where = make('nav', 'folio-where'), ul = make('ul'), from = 0, to = names.length;
        where.setAttribute('aria-label', 'Contents');
        where.appendChild(make('p', '', 'Contents'));
        if (names.length > 9) { from = Math.max(0, Math.min(i - 4, names.length - 9)); to = from + 9; }
        names.slice(from, to).forEach(function (n, k) {
          var li = make('li', from + k === i ? 'folio-here' : '', n);
          if (from + k === i) li.setAttribute('aria-current', 'true');
          ul.appendChild(li);
        });
        where.appendChild(ul);
        grid.appendChild(where);
        step(where, [25, 22, 19, 16, 14], function () { return box(where).height <= 580; });
      } else s.classList.add('folio-alone');
      grid.appendChild(big);
      big.appendChild(h);
      h.style.fontSize = '';
      rest.forEach(function (n) { big.appendChild(n); });
      step(h, [132, 112, 94, 78, 64, 54, 46, 38, 32], function () { return rows(h) <= 3 && box(h).height <= (rest.length ? 260 : 520) && h.scrollWidth <= h.clientWidth + 1; });
      if (box(big).height > 600) {
        var more = make('section', 'slide level2');
        more.appendChild(make('h2', '', names[i]));
        rest.forEach(function (n) { more.appendChild(n); });
        s.after(more);
      }
    });
  }
  function signature(root, stage) {
    var own = list(root.querySelectorAll('.footer')).filter(function (f) { return !f.closest('section'); })[0];
    if (own && own.textContent.trim()) {
      var said = make('span', 'folio-words folio-said');
      list(twin(own).childNodes).forEach(function (n) { said.appendChild(n); });
      own.classList.add('folio-hide');
      return said;
    }
    var title = stage.querySelector('#title-slide .title');
    var whole = title ? title.textContent.replace(/\s+/g, ' ').trim() : '', start = whole.split(/\s*(?::|\?|\s[\u2013\u2014|]\s|\.\s)/)[0].trim();
    var names = list(stage.querySelectorAll('#title-slide .quarto-title-author-name'));
    if (!names.length) names = list(stage.querySelectorAll('#title-slide .author'));
    names = names.map(function (n) { return n.textContent.trim(); }).filter(Boolean);
    var who = names.length > 2 ? [names[0] + ' et al.'] : names.length ? [names.join(', '), names[0] + (names.length > 1 ? ' et al.' : '')] : [''];
    var what = [whole, start];
    var tries = [], found = null, probe = make('section', 'slide');
    what.forEach(function (t) { who.forEach(function (w) { tries.push([w, t]); }); });
    who.forEach(function (w) { tries.push([w, '']); });
    what.forEach(function (t) { tries.push(['', t]); });
    stage.appendChild(probe);
    tries.some(function (t) {
      var words = make('span', 'folio-words');
      if (t[0]) words.appendChild(make('em', '', t[0]));
      if (t[1]) words.appendChild(make('span', '', t[1]));
      if (!words.textContent) return false;
      var line = make('div', 'folio-no');
      line.appendChild(words);
      line.appendChild(make('span', 'folio-at', '888 / 888'));
      probe.replaceChildren(line);
      words.style.flex = 'none';
      if (words.offsetWidth > 860) return false;
      words.style.flex = '';
      found = words;
      return true;
    });
    probe.remove();
    return found;
  }
  function foot(slide, words, n, total) {
    var line = make('div', 'folio-no'), own = list(slide.querySelectorAll('.footer'))[0];
    if (own) {
      words = make('span', 'folio-words');
      list(own.childNodes).forEach(function (k) { words.appendChild(k); });
      own.remove();
    }
    line.appendChild(words ? twin(words) : make('span'));
    line.appendChild(make('span', 'folio-at', n + ' / ' + total));
    slide.appendChild(line);
  }
  function leaves(stage) { return list(stage.querySelectorAll('section')).filter(function (s) { return !s.querySelector('section'); }); }

  async function run(deck) {
    var root = deck.getRevealElement(), stage = deck.getSlidesElement(), numbered = deck.getConfig().slideNumber;
    var faces = ['400 30px "Folio Text"', '600 30px "Folio Text"', '700 30px "Folio Text"', '700 46px "Folio Display"', '600 30px "Folio Display"', 'italic 28px Literata'];
    await soon(Promise.all(faces.map(function (f) { return document.fonts.load(f); })), 4000);
    await soon(Promise.all(list(stage.querySelectorAll('img')).map(function (i) {
      if (i.dataset.src) { i.src = i.dataset.src; i.removeAttribute('data-src'); }
      return i.complete ? null : new Promise(function (r) { i.addEventListener('load', r); i.addEventListener('error', r); });
    })), 8000);
    root.classList.add('folio-measuring');
    await still();
    try { await typeset(deck, stage); } catch (e) { console.error(e); }
    await still();
    await soon(document.fonts.ready, 4000);
    try {
      var words = signature(root, stage);
      opening(stage.querySelector('#title-slide'));
      chapters(stage);
      leaves(stage).forEach(function (s) {
        if (s.id === 'title-slide' || s.classList.contains('folio-section')) return;
        try { fit(s); } catch (e) { console.error(e); }
      });
      leaves(stage).forEach(function (s) {
        if (s.id === 'title-slide' || s.matches('.folio-section, .folio-line, .scrollable, .folio-tall') || !flow(s).length || fits(s, -6)) return;
        squeeze(s);
      });
      var total = leaves(stage).filter(function (s) { return s.getAttribute('data-visibility') !== 'uncounted'; }).length;
      leaves(stage).forEach(function (s, i) {
        if (numbered && s.id !== 'title-slide' && s.getAttribute('data-visibility') !== 'uncounted') foot(s, words, i + 1, total);
      });
      await still();
      await soon(document.fonts.ready, 4000);
      list(stage.querySelectorAll('.folio-roll')).forEach(function (view) {
        if (view.folioStops && Math.abs(view.scrollHeight - view.folioTall) > 1) settle(view.closest('section'), view, view.folioQuiet);
      });
    } finally { root.classList.remove('folio-measuring'); }
  }

  return {
    id: 'folio-slides',
    init: async function (deck) {
      var config = deck.getConfig(), narrow = config.scrollActivationWidth;
      config.scrollActivationWidth = null;
      try { await run(deck); } catch (e) { console.error(e); }
      config.scrollActivationWidth = narrow;
      deck.getRevealElement().classList.add('folio-done');
      rolling(deck);
      late(deck);
      var view = document.querySelector('meta[name="viewport"]');
      if (view) view.content = 'width=device-width, initial-scale=1';
      var modes = ['light', 'dark', 'paper'];
      deck.addKeyBinding({ keyCode: 68, key: 'D', description: 'Change the colours' }, function () {
        var root = document.documentElement;
        root.dataset.mode = modes[(modes.indexOf(root.dataset.mode) + 1) % modes.length];
      });
    }
  };
};
