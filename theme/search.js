// This module is embedded before reader.js. It performs no DOM operations.
const dramaSearch = (() => {
  const fold = value => value.normalize('NFC').toLowerCase();

  function prepare(rows) {
    if (!Array.isArray(rows)) return null;
    const pages = [];
    for (const row of rows) {
      if (!Array.isArray(row)) return null;
      const [title, path, text, table = [1]] = row;
      if (![title, path, text].every(value => typeof value === 'string') ||
          !path || path.split('/').some(part => !part || part === '.' || part === '..') ||
          !Array.isArray(table) || table[0] !== 1) return null;
      const url = path.split('/').map(encodeURIComponent).join('/');
      const sections = [];
      let id = '', heading = '', offset = 0;
      function close(end) {
        const body = text.slice(offset, end).trim();
        sections.push({id, heading, body, label: fold(heading), content: fold(body)});
      }
      for (let i = 1; i < table.length; i++) {
        if (!Array.isArray(table[i])) return null;
        const [anchor, start, end] = table[i];
        if (typeof anchor !== 'string' || !anchor ||
            !Number.isInteger(start) || !Number.isInteger(end) ||
            start < offset || end < start || end > text.length) return null;
        close(start);
        heading = text.slice(start, end);
        id = anchor;
        offset = end;
      }
      close(text.length);
      pages.push({title, url, label: fold(title), sections});
    }
    return pages;
  }

  function rank(pages, input) {
    const query = fold(input.trim());
    if (!query) return [];
    // Stable buckets preserve summary order and then heading order.
    const buckets = Array.from({length: 7}, () => []);
    function score(label, offset) {
      if (label === query) return offset;
      if (label.startsWith(query)) return offset + 2;
      return label.includes(query) ? offset + 4 : 7;
    }
    for (const page of pages) {
      const titleScore = score(page.label, 0);
      const opening = page.sections[1];
      const same = opening && opening.label === page.label;
      if (titleScore < 7) {
        const section = same && !page.sections[0].body ? opening : page.sections[0];
        buckets[titleScore].push({page, section, url: page.url, query});
      }
      for (const section of page.sections) {
        if (titleScore < 7 && (!section.id || (same && section === opening))) continue;
        let priority = score(section.label, 1);
        if (priority === 7 && section.content.includes(query)) priority = 6;
        if (priority === 7) continue;
        const url = page.url + (section.id ? '#' + encodeURIComponent(section.id) : '');
        buckets[priority].push({page, section, url, query});
      }
    }
    return buckets.flat();
  }

  return {prepare, rank};
})();
