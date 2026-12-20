const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const engine = vm.runInNewContext(fs.readFileSync('theme/search.js', 'utf8') + '\ndramaSearch');
const pages = engine.prepare([
  ['First', 'old.html', 'needle getpgrp() --locked a+b'],
  ['Some needle', 'two.html', 'needle body', [1, ['needle', 0, 6]]],
  ['Needle', 'sub/a %é.html', 'Needle body', [1, ['needle', 0, 6]]],
  ['Needle extra', 'three.html', 'Caf\u0065\u0301'],
  ['Last', 'four.html', 'needle'],
]);
const urls = q => Array.from(engine.rank(pages, q), hit => hit.url);
assert.deepEqual(urls(' NEEDLE '), [
  'sub/a%20%25%C3%A9.html', 'two.html#needle', 'three.html', 'two.html', 'old.html', 'four.html'
]);
for (const query of ['getpgrp()', '--locked', 'a+b']) assert.deepEqual(urls(query), ['old.html']);
for (const query of ['  ', '.*', 'cafe']) assert.deepEqual(urls(query), []);
assert.deepEqual(urls('CAFÉ'), ['three.html']);
for (const rows of [null, [null], [['x', '../file', '']], [['x', 'a', '', [1, ['id', 1, 8]]]]])
  assert.equal(engine.prepare(rows), null);
const text = '🌍 Cafe\u0301 <img onerror=alert(1)> 東京';
assert.equal(engine.excerpt(text, 'café')[1], 'Cafe\u0301');
assert.equal(engine.excerpt(text, '東京')[1], '東京');
assert.equal(engine.excerpt(text, 'missing')[0], text);
const snippet = engine.excerpt('🌍'.repeat(140) + 'abc' + '🎉'.repeat(140), 'abc');
assert.equal(snippet[1], 'abc');
assert.equal(JSON.stringify(snippet).includes('\\ud'), false);
