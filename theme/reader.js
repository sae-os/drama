(() => {
  const search = document.querySelector('#search input');
  const results = document.querySelector('#results');
  const root = document.querySelector('header > .home').href;
  const batchSize = Number(search.dataset.maxResults) || 10;
  const pages = dramaSearch.prepare(window.dramaIndex);
  search.parentElement.hidden = !pages;
  const status = document.createElement('span');
  status.setAttribute('role', 'status');
  search.setAttribute('aria-controls', 'results');

  function highlight(node, text, hit, field, limit) {
    const parts = hit.spans
      ? dramaSearch.fragments(text, hit.spans.filter(span => span.field === field), limit)
      : dramaSearch.excerpt(text, hit.query, limit);
    parts.forEach((part, i) => {
      if (!part) return;
      if (i % 2 === 0) node.append(part);
      else {
        const mark = document.createElement('mark');
        mark.textContent = part;
        node.append(mark);
      }
    });
  }

  function clear() {
    search.value = '';
    results.replaceChildren();
    status.textContent = '';
  }

  function show() {
    results.replaceChildren();
    if (!pages || !search.value.trim()) return;
    const hits = dramaSearch.rank(pages, search.value, search.dataset.fuzzy !== 'false');
    results.append(status);
    if (hits[0]?.fuzzy && search.dataset.suggestions !== 'false') {
      const suggestion = document.createElement('button');
      suggestion.type = 'button';
      suggestion.textContent = 'Did you mean ' + hits[0].query + '?';
      suggestion.addEventListener('click', () => {
        search.value = hits[0].query;
        search.focus();
        show();
      });
      results.append(suggestion);
    }
    let shown = 0;
    const more = document.createElement('button');
    more.textContent = 'Show more';
    function batch() {
      more.remove();
      const previous = shown;
      for (const hit of hits.slice(shown, shown + batchSize)) {
        const {page, section, url} = hit;
        const link = document.createElement('a');
        link.href = new URL('./' + url, root);
        const title = document.createElement('strong');
        highlight(title, page.title, hit, 'title', page.title.length);
        link.append(title);
        if (url !== page.url) {
          link.append(' / ');
          highlight(link, section.heading, hit, 'heading', section.heading.length);
        }
        if (section.body) {
          const snippet = document.createElement('small');
          highlight(snippet, section.body, hit, 'body', 150);
          link.append(snippet);
        }
        results.append(link);
        shown++;
      }
      status.textContent = hits.length ? 'Showing ' + shown + ' of ' + hits.length :
        'No matching chapters';
      if (shown < hits.length) results.append(more);
      if (previous) results.querySelectorAll('a')[previous].focus();
    }
    more.addEventListener('click', batch);
    batch();
  }
  search.addEventListener('input', event => { if (!event.isComposing) show(); });
  search.addEventListener('compositionend', show);
  results.addEventListener('click', event => {
    if (event.target.closest('a') && !event.ctrlKey && !event.metaKey && !event.shiftKey)
      setTimeout(clear, 0);
  });
  document.addEventListener('keydown', event => {
    if (event.ctrlKey || event.metaKey || event.altKey || event.isComposing) return;
    if (event.target === search || results.contains(event.target)) {
      if (event.key === 'Escape') {
        event.preventDefault();
        clear();
        search.focus();
      } else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
        event.preventDefault();
        const items = [search, ...results.querySelectorAll('a, button')];
        const step = event.key === 'ArrowDown' ? 1 : -1;
        items[(items.indexOf(event.target) + step + items.length) % items.length].focus();
      } else if (event.target === search && event.key === 'Enter') {
        event.preventDefault();
        results.querySelector('a')?.click();
      }
      return;
    }
    if (event.target instanceof Element &&
        (event.target.isContentEditable ||
         event.target.closest('input,textarea,select,button,summary,[role="textbox"]'))) return;
    if (event.key === 'Escape') {
      clear();
    } else if (pages && event.key === '/') {
      event.preventDefault();
      search.focus();
    } else if (!window.getSelection().toString()) {
      const rel = {ArrowLeft: 'prev', ArrowRight: 'next'}[event.key];
      if (rel) document.querySelector('.chapters a[rel="' + rel + '"]')?.click();
    }
  });

  // Disclosures stay operable without JavaScript. Set the initial compact
  // state once, then leave the reader's choices alone across resizes.
  for (const [selector, width] of [['.chapters-rail', 46], ['.page-rail', 72]]) {
    const rail = document.querySelector('.wiki-layout > ' + selector);
    if (rail && matchMedia('(max-width: ' + width + 'rem)').matches) rail.open = false;
  }

  for (const item of document.querySelectorAll('.chapters li')) {
    const child = item.querySelector(':scope > ul');
    if (!child) continue;
    const toggle = document.createElement('button');
    toggle.type = 'button';
    toggle.className = 'nav-toggle';
    toggle.setAttribute('aria-label', 'Toggle section');
    const active = Boolean(item.querySelector('[aria-current="page"]'));
    const set = open => {
      toggle.setAttribute('aria-expanded', String(open));
      child.hidden = !open;
    };
    set(active || !item.parentElement.closest('li'));
    toggle.addEventListener('click', () => set(child.hidden));
    item.classList.add('nav-branch');
    item.prepend(toggle);
  }

  for (const heading of document.querySelectorAll('main :is(h2, h3, h4, h5, h6)[id]')) {
    const anchor = document.createElement('a');
    anchor.className = 'heading-link';
    anchor.href = '#' + heading.id;
    anchor.textContent = '#';
    anchor.setAttribute('aria-label', 'Permalink to ' + heading.textContent.trim());
    heading.append(anchor);
  }

  const sections = Array.from(document.querySelectorAll('.outline a[href^="#"]'),
    link => [link, document.getElementById(link.getAttribute('href').slice(1))])
    .filter(([, heading]) => heading);
  if (sections.length) {
    const outline = sections[0][0].closest('.outline');
    const rail = outline.closest('.page-rail') || outline;
    let current, requested, requestedY;
    function reveal() {
      if (!current || !current.getClientRects().length || rail.scrollHeight <= rail.clientHeight) return;
      const box = rail.getBoundingClientRect();
      const item = current.getBoundingClientRect();
      // Scroll only the rail. scrollIntoView could move the article too.
      if (item.top < box.top) rail.scrollTop += item.top - box.top;
      else if (item.bottom > box.bottom) rail.scrollTop += item.bottom - box.bottom;
    }
    function update() {
      const page = document.scrollingElement;
      const limit = page.scrollHeight - page.clientHeight;
      let active = sections[0][0];
      if (requested && scrollY === requestedY) {
        active = requested;
      } else if (limit > 1 && scrollY >= limit - 1) {
        // Short final sections can never reach the usual activation line.
        active = sections[sections.length - 1][0];
      } else {
        for (const [link, heading] of sections) {
          if (heading.getBoundingClientRect().top <= 24) active = link;
        }
      }
      if (current !== active) {
        current?.removeAttribute('aria-current');
        active.setAttribute('aria-current', 'location');
        current = active;
        reveal();
      }
    }
    function navigate() {
      const target = document.querySelector('main :target');
      const bounds = target?.getBoundingClientRect();
      requested = bounds && bounds.top >= 0 && bounds.top < innerHeight
        ? sections.find(([, heading]) => heading === target)?.[0] : null;
      requestedY = scrollY;
      update();
    }
    function layout() {
      update();
      reveal();
    }
    addEventListener('hashchange', navigate);
    addEventListener('pageshow', navigate);
    addEventListener('resize', layout);
    addEventListener('scroll', () => {
      if (scrollY !== requestedY) requested = null;
      update();
    }, {passive: true});
    rail.addEventListener('toggle', reveal);
    const observer = new ResizeObserver(layout);
    observer.observe(document.querySelector('main'));
    observer.observe(outline);
    document.fonts.ready.then(layout);
    navigate();
  }

  // Keep the original code text intact, even for HTML examples.
  const tokens = /"(?:\\.|[^"\\])*"|\b(?:function|procedure|return|begin|end|if|then|else|loop|for|while|var|let|const|pub|fn|import|with|use|type|is|def|class|true|false|null|[0-9]+)\b/gi;
  for (const code of document.querySelectorAll('pre code')) {
    const source = code.textContent;
    let cursor = 0;
    code.replaceChildren();
    for (const match of source.matchAll(tokens)) {
      const span = document.createElement('span');
      span.className = match[0].startsWith('"') ? 'str' : 'kw';
      span.textContent = match[0];
      code.append(source.slice(cursor, match.index), span);
      cursor = match.index + match[0].length;
    }
    code.append(source.slice(cursor));

    const pre = code.parentElement;
    const listing = pre.closest('figure.listing');
    const block = listing || document.createElement('div');
    block.classList.add('code-block');
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = 'Copy';
    button.setAttribute('aria-live', 'polite');
    let reset;
    button.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(source);
        button.textContent = 'Copied!';
      } catch {
        const selection = window.getSelection();
        selection.selectAllChildren(code);
        button.textContent = 'Selected';
        // Selection serialization can drop a final newline in Chromium.
        const copySource = event => {
          if (event.clipboardData) {
            event.clipboardData.setData('text/plain', source);
            event.preventDefault();
          }
        };
        document.addEventListener('copy', copySource);
        try {
          if (document.execCommand?.('copy')) {
            selection.removeAllRanges();
            button.textContent = 'Copied!';
          }
        } finally {
          document.removeEventListener('copy', copySource);
        }
      }
      clearTimeout(reset);
      reset = setTimeout(() => { button.textContent = 'Copy'; }, 2000);
    });
    if (listing) {
      listing.querySelector('figcaption').append(button);
    } else {
      pre.replaceWith(block);
      block.append(button, pre);
    }
  }
})();

// Load only local extensions. Keep source text visible if a renderer fails.
(() => {
  const base = document.currentScript.src;
  function load(name, ready) {
    const script = document.createElement('script');
    script.src = new URL(name, base);
    script.onload = ready;
    document.head.append(script);
  }
  const equations = document.querySelectorAll('.math');
  if (equations.length) {
    const css = document.createElement('link');
    css.rel = 'stylesheet';
    css.href = new URL('katex.min.css', base);
    document.head.append(css);
    load('katex.min.js', () => {
      for (const el of equations) {
        try {
          const rendered = document.createElement('span');
          katex.render(el.textContent, rendered, {
            displayMode: el.classList.contains('display'), trust: false,
            maxExpand: 500, maxSize: 20
          });
          el.replaceChildren(rendered);
        } catch { /* Preserve invalid TeX. */ }
      }
    });
  }
  const diagrams = document.querySelectorAll('pre.diagram');
  if (diagrams.length) load('mermaid.min.js', async () => {
    mermaid.initialize({startOnLoad: false, securityLevel: 'sandbox',
      suppressErrorRendering: true, flowchart: {htmlLabels: false}});
    let id = 0;
    for (const el of diagrams) {
      try {
        const {svg} = await mermaid.render('diagram-' + ++id, el.textContent);
        const doc = new DOMParser().parseFromString(svg, 'text/html');
        const frame = doc.querySelector('iframe');
        if (!frame || !frame.src.startsWith('data:text/html')) continue;
        frame.setAttribute('sandbox', '');
        frame.title = 'Mermaid diagram';
        (el.closest('.code-block') || el).replaceWith(frame);
      } catch { /* Preserve invalid diagrams. */ }
    }
  });
})();
