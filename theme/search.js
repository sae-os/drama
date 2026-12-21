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

  // Bounded optimal string alignment. An adjacent swap costs one edit.
  function distance(a, b, limit) {
    if (a === b) return 0;
    if (!limit || Math.abs(a.length - b.length) > limit) return Infinity;
    let row = Array.from({length: b.length + 1}, (_, i) => i);
    let older;
    for (let i = 1; i <= a.length; i++) {
      const next = [i];
      let best = i;
      for (let j = 1; j <= b.length; j++) {
        let cost = Math.min(row[j] + 1, next[j - 1] + 1,
          row[j - 1] + Number(a[i - 1] !== b[j - 1]));
        if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1])
          cost = Math.min(cost, older[j - 2] + 1);
        next.push(cost);
        best = Math.min(best, cost);
      }
      if (best > limit) return Infinity;
      older = row;
      row = next;
    }
    return row[b.length] <= limit ? row[b.length] : Infinity;
  }

  // Tokenize each field once, and release its cache with the index.
  const tokens = new WeakMap();
  function fuzzyMatcher(query) {
    if (query.length > 80 || !/^[\p{L}\p{M}\p{N}]+(?: [\p{L}\p{M}\p{N}]+)*$/u.test(query))
      return null;
    const terms = query.split(' ').map(word => {
      const limit = word.length >= 8 ? 2 : word.length >= 5 ? 1 : 0;
      const cache = new Map();
      return candidate => {
        if (candidate === word) return 0;
        if (!limit || Math.abs(candidate.length - word.length) > limit) return Infinity;
        if (!cache.has(candidate)) cache.set(candidate, distance(word, candidate, limit));
        return cache.get(candidate);
      };
    });
    if (!query.split(' ').some(word => word.length >= 5)) return null;

    return (owner, field) => {
      const text = owner[field];
      if (!text) return null;
      let index = tokens.get(owner);
      if (!index) tokens.set(owner, index = {});
      const words = index[field] ??= text.match(/[\p{L}\p{M}\p{N}]+|[^\p{L}\p{M}\p{N} ]+/gu) || [];
      let best = null;
      for (let i = 0; i <= words.length - terms.length; i++) {
        let cost = 0;
        for (let j = 0; j < terms.length && cost <= 2; j++)
          cost += terms[j](words[i + j]);
        if (cost > 0 && cost <= 2 && (!best || cost < best.cost)) {
          const spelling = words.slice(i, i + terms.length).join(' ');
          if (text.includes(spelling)) best = {cost, spelling};
          if (best?.cost === 1) break;
        }
      }
      return best;
    };
  }

  const positions = new WeakMap();
  function words(owner, field) {
    let fields = positions.get(owner);
    if (!fields) positions.set(owner, fields = {});
    return fields[field] ??= Array.from(owner[field].matchAll(/[\p{L}\p{M}\p{N}]+/gu),
      m => ({word: m[0], start: m.index}));
  }

  function compare(a, b) {
    return a.body - b.body || a.edits - b.edits || a.prefix - b.prefix ||
      a.inversions - b.inversions || a.span - b.span;
  }

  function multiMatcher(query) {
    const terms = query.split(' ');
    const full = (1 << terms.length) - 1;
    const cache = new Map();
    function options(word) {
      if (cache.has(word)) return cache.get(word);
      const choices = [];
      terms.forEach((term, i) => {
        const prefix = word !== term && term.length >= 3 && word.startsWith(term);
        const limit = term.length >= 8 ? 2 : term.length >= 5 ? 1 : 0;
        const edits = prefix ? 0 : distance(term, word, limit);
        if (edits <= limit) choices.push({i, bit: 1 << i, edits, prefix});
      });
      cache.set(word, choices);
      return choices;
    }

    return (page, section, first) => {
      // Each bit represents one query term. Descending masks prevent a
      // single occurrence from satisfying two terms. At most 256 states.
      const states = [{body: 0, edits: 0, prefix: 0, inversions: 0, picks: []}];
      let pos = 0, high = 0;
      function scan(owner, key, field) {
        for (const {word, start} of words(owner, key)) {
          pos++;
          const choices = options(word);
          if (!choices.length) continue;
          for (let mask = high; mask >= 0; mask--) {
            const prev = states[mask];
            if (!prev || mask === full) continue;
            for (const {i, bit, edits, prefix} of choices) {
              if ((mask & bit) || prev.edits + edits > 2) continue;
              const next = mask | bit;
              if (next === full && field === 'title' && !first) continue;
              const begin = mask ? prev.begin : pos;
              const candidate = {
                body: prev.body + Number(field === 'body'),
                edits: prev.edits + edits,
                prefix: prev.prefix + Number(prefix),
                inversions: prev.inversions + Number(mask > bit),
                begin, span: next === full ? pos - begin : -begin
              };
              if (states[next] && compare(candidate, states[next]) >= 0) continue;
              candidate.picks = prev.picks.concat({
                field, start, end: start + (prefix ? terms[i] : word).length, i, word, edits
              });
              states[next] = candidate;
              high = Math.max(high, next);
            }
          }
        }
      }
      scan(page, 'label', 'title');
      if (section.label !== page.label) scan(section, 'label', 'heading');
      scan(section, 'content', 'body');
      const best = states[full];
      if (!best) return null;
      const corrected = terms.slice();
      for (const pick of best.picks) if (pick.edits) corrected[pick.i] = pick.word;
      return {score: best, spans: best.picks, query: corrected.join(' '), fuzzy: best.edits > 0};
    };
  }

  function rank(pages, input, fuzzy = true) {
    const query = fold(input.trim());
    if (!query) return [];
    // Stable buckets preserve summary order and then heading order.
    const buckets = Array.from({length: 11}, () => []);
    const multi = fuzzy && query.length <= 80 &&
      /^[\p{L}\p{M}\p{N}]+(?: [\p{L}\p{M}\p{N}]+){1,7}$/u.test(query) && multiMatcher(query);
    const extra = [];
    const match = !multi && fuzzy && fuzzyMatcher(query);
    function suggest(hit, candidate, body = false) {
      if (!candidate) return;
      buckets[(body ? 8 : 6) + candidate.cost].push({
        ...hit, query: candidate.spelling, fuzzy: true
      });
    }
    function score(label, offset) {
      if (label === query) return offset;
      if (label.startsWith(query)) return offset + 2;
      return label.includes(query) ? offset + 4 : 7;
    }
    for (const page of pages) {
      const titleScore = score(page.label, 0);
      const opening = page.sections[1];
      const same = opening && opening.label === page.label;
      const first = same && !page.sections[0].body ? opening : page.sections[0];
      if (titleScore < 7) {
        buckets[titleScore].push({page, section: first, url: page.url, query});
      }
      let titleCandidate = titleScore === 7 && match && match(page, 'label');
      for (const section of page.sections) {
        if (titleScore < 7 && (!section.id || (same && section === opening))) continue;
        let priority = score(section.label, 1);
        if (priority === 7 && section.content.includes(query)) priority = 6;
        if (priority === 7 && !match && !multi) continue;
        const url = page.url + (section.id ? '#' + encodeURIComponent(section.id) : '');
        if (priority < 7) {
          if (section === first || (same && section === opening)) titleCandidate = null;
          buckets[priority].push({page, section, url, query});
        } else if (multi) {
          const result = multi(page, section, section === first);
          if (result) extra.push({page, section, url: section === first && same ? page.url : url, ...result});
        } else if (!titleCandidate || (section !== first && !(same && section === opening))) {
          const heading = match(section, 'label');
          suggest({page, section, url}, heading || match(section, 'content'), !heading);
        }
      }
      suggest({page, section: first, url: page.url}, titleCandidate);
    }
    return buckets.flat().concat(extra.sort((a, b) => compare(a.score, b.score)));
  }

  // Map normalized offsets back to the original spelling only for visible hits.
  // A grapheme may shrink under NFC or expand when converted to lower case.
  const splitter = Intl.Segmenter && new Intl.Segmenter(undefined, {granularity: 'grapheme'});
  function excerpt(text, query, limit = 150) {
    const normalized = fold(text);
    const match = normalized.indexOf(query);
    let first = match, last = match + query.length;
    if (match >= 0 && normalized !== text && /[^\x00-\x7f]/.test(text)) {
      if (!splitter) return [text, '', ''];
      let offset = 0;
      for (const {segment, index} of splitter.segment(text)) {
        const next = offset + fold(segment).length;
        if (offset <= match && next > match) first = index;
        if (next >= match + query.length) {
          last = index + segment.length;
          break;
        }
        offset = next;
      }
    }
    let start = Math.max(0, first - Math.floor(limit / 3));
    let end = Math.min(text.length, start + limit);
    start = Math.max(0, end - limit);
    if (text.length > limit && splitter) {
      const parts = splitter.segment(text);
      start = parts.containing(start).index;
      if (end < text.length) end = parts.containing(end).index;
    }
    const before = start ? '...' : '';
    const after = end < text.length ? '...' : '';
    if (match < 0) return [text.slice(start, end) + after, '', ''];
    return [before + text.slice(start, first), text.slice(first, Math.min(last, end)),
            text.slice(last, end) + after];
  }

  // Return alternating plain and marked text, preserving the source spelling.
  function fragments(text, spans, limit) {
    if (!spans.length) return excerpt(text, '', limit);
    const ranges = spans.map(({start, end}) => ({start, end}));
    if (/[^\x00-\x7f]/.test(text)) {
      if (!splitter) return excerpt(text, '', limit);
      let offset = 0, i = 0;
      for (const {segment, index} of splitter.segment(text)) {
        const next = offset + fold(segment).length;
        if (spans[i].start >= offset && spans[i].start < next) ranges[i].start = index;
        if (ranges[i].end <= next) {
          ranges[i].end = index + segment.length;
          if (++i === ranges.length) break;
        }
        offset = next;
      }
    }
    // Prefer the window containing the most matched terms.
    let anchor = ranges[0], count = 0, width = 0;
    for (const range of ranges) {
      const visible = ranges.filter(r => r.start >= range.start && r.end <= range.start + limit);
      if (visible.length > count) {
        anchor = range;
        count = visible.length;
        width = visible[count - 1].end - anchor.start;
      }
    }
    let start = Math.max(0, Math.min(text.length - limit, anchor.start - Math.floor((limit - width) / 2)));
    let end = Math.min(text.length, start + limit);
    if (splitter && text.length > limit) {
      const parts = splitter.segment(text);
      start = parts.containing(start).index;
      if (end < text.length) end = parts.containing(end).index;
    }
    const parts = [start ? '...' : ''];
    for (const range of ranges) {
      if (range.start < start || range.end > end) continue;
      parts[parts.length - 1] += text.slice(start, range.start);
      parts.push(text.slice(range.start, range.end), '');
      start = range.end;
    }
    parts[parts.length - 1] += text.slice(start, end) + (end < text.length ? '...' : '');
    return parts;
  }

  return {prepare, rank, excerpt, fragments};
})();
