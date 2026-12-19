(() => {
  const search = document.querySelector('#search input');
  const results = document.querySelector('#results');
  const root = document.querySelector('header > a').href;
  search.parentElement.hidden = false;
  search.addEventListener('input', () => {
    results.replaceChildren();
    const query = search.value.trim().toLowerCase();
    if (!query) return;
    for (const [title, path, text] of window.dramaIndex) {
      if (!(title + ' ' + text).toLowerCase().includes(query)) continue;
      const link = document.createElement('a');
      link.textContent = title;
      link.href = new URL('./' + path, root);
      results.append(link);
    }
    if (!results.childElementCount) {
      const message = document.createElement('span');
      message.textContent = 'No matching chapters';
      results.append(message);
    }
  });
  document.addEventListener('keydown', event => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    if (event.key === 'Escape') {
      results.replaceChildren();
      search.value = '';
      search.blur();
    } else if (event.target === search) {
      if (event.key === 'Enter') results.querySelector('a')?.click();
    } else if (event.key === '/') {
      event.preventDefault();
      search.focus();
    } else if (!window.getSelection().toString()) {
      const rel = {ArrowLeft: 'prev', ArrowRight: 'next'}[event.key];
      if (rel) document.querySelector('nav a[rel="' + rel + '"]')?.click();
    }
  });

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
  }
})();
