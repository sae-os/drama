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

const docs = engine.prepare([
  ['GOOSE', 'goose.html', 'make defconfig'],
  ['Getting started', 'guide.html', 'Kernel'],
  ['Reference', 'ref.html', 'GOSOE Troubleshooting', [1, ['help', 6, 21]]],
]);
const find = q => engine.rank(docs, q);
assert.deepEqual(Array.from(find('GOSOE'), hit => hit.url), ['ref.html', 'goose.html']);
assert.equal(find('geting started')[0].query, 'getting started');
assert.equal(find('make defconfg')[0].query, 'make defconfig');
assert.equal(find('kernal')[0].query, 'kernel');
assert.equal(find('trubleshoting')[0].url, 'ref.html#help');
assert.equal(engine.rank(docs, 'kernal', false).length, 0);
for (const q of ['--kernal', 'gse', 'goose()', 'geting missing', 'zzzzzz'])
  assert.equal(find(q).length, 0);

const heading = 'Policy and ownership files';
const index = engine.prepare([
  ['Body', 'body.html', 'ownership for a policy'],
  ['GOOSE', 'goose.html', heading, [1, ['policy', 0, heading.length]]],
  ['Split', 'split.html', 'PolicyOwnership', [1, ['a', 0, 6], ['b', 6, 15]]],
]);
for (const q of ['policy ownership', 'ownership policy', 'pol own', 'polcy ownershp']) {
  const hits = engine.rank(index, q);
  assert.deepEqual(Array.from(hits, h => h.url), ['goose.html#policy', 'body.html']);
  assert.equal(hits[0].fuzzy, q === 'polcy ownershp');
  assert.equal(hits[0].spans.length, 2);
}
assert.equal(engine.rank(index, 'policy ownership', false).length, 0);
assert.equal(engine.rank(index, 'policy policy').length, 0);
assert.equal(engine.rank(index, 'po own').length, 0);
assert.equal(engine.rank(index, 'goose ownership')[0].url, 'goose.html#policy');
assert.equal(find('geting kernel')[0].url, 'guide.html');
const ties = engine.prepare([['A', 'a', 'policy and ownership'], ['B', 'b', 'policy and ownership'],
  ['C', 'c', 'policy ownership']]);
assert.deepEqual(Array.from(engine.rank(ties, 'policy ownership'), h => h.url), ['c', 'a', 'b']);
const unicode = 'x '.repeat(110) + 'Cafe\u0301 and 東京';
const unicodeHit = engine.rank(engine.prepare([['Guide', 'guide', unicode]]), '東京 café')[0];
assert.deepEqual(Array.from(engine.fragments(unicode, unicodeHit.spans, 50)).slice(1),
  ['Cafe\u0301', ' and ', '東京', '']);
assert.deepEqual(Array.from(engine.fragments(heading, engine.rank(index, 'pol own')[0].spans, 50)),
  ['', 'Pol', 'icy and ', 'own', 'ership files']);
