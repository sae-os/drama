(() => {
  const search = document.querySelector('#search input');
  const results = document.querySelector('#results');
  const root = document.querySelector('header > .home').href;
  const pages = dramaSearch.prepare(window.dramaIndex);
  search.parentElement.hidden = !pages;
  search.addEventListener('input', () => {
    results.replaceChildren();
    if (!pages || !search.value.trim()) return;
    const hits = dramaSearch.rank(pages, search.value);
    const status = document.createElement('span');
    status.textContent = hits.length ? hits.length + ' results' : 'No matching chapters';
    results.append(status);
    let shown = 0;
    const more = document.createElement('button');
    more.textContent = 'Show more';
    function batch() {
      more.remove();
      for (const {page, section, url} of hits.slice(shown, shown + 10)) {
        const link = document.createElement('a');
        link.textContent = page.title + (url !== page.url ? ' / ' + section.heading : '');
        link.href = new URL('./' + url, root);
        results.append(link);
      }
      shown += 10;
      if (shown < hits.length) results.append(more);
    }
    more.addEventListener('click', batch);
    batch();
  });
  document.addEventListener('keydown', event => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    if (event.target instanceof Element && event.target !== search &&
        (event.target.isContentEditable ||
         event.target.closest('input,textarea,select,button,summary,[role="textbox"]'))) return;
    if (event.key === 'Escape') {
      results.replaceChildren();
      search.value = '';
      search.blur();
    } else if (event.target === search) {
      if (event.key === 'Enter') results.querySelector('a')?.click();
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

  const sections = Array.from(document.querySelectorAll('.outline a[href^="#"]'),
    link => [link, document.getElementById(link.getAttribute('href').slice(1))])
    .filter(([, heading]) => heading);
  if (sections.length) {
    let current;
    function mark(link) {
      if (current === link) return;
      current?.removeAttribute('aria-current');
      link.setAttribute('aria-current', 'location');
      current = link;
    }
    function update() {
      const target = document.querySelector('main :target');
      let active = sections[0][0];
      for (const [link, heading] of sections) {
        const top = heading.getBoundingClientRect().top;
        if (heading === target && top >= 0 && top < innerHeight) {
          active = link;
          break;
        }
        if (top <= 24) active = link;
      }
      mark(active);
    }
    addEventListener('hashchange', update);
    addEventListener('pageshow', update);
    addEventListener('resize', update);
    addEventListener('scroll', update, {passive: true});
    update();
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
    const block = document.createElement('div');
    block.className = 'code-block';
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
        if (document.execCommand('copy')) {
          selection.removeAllRanges();
          button.textContent = 'Copied!';
        }
      }
      clearTimeout(reset);
      reset = setTimeout(() => { button.textContent = 'Copy'; }, 2000);
    });
    pre.replaceWith(block);
    block.append(button, pre);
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
