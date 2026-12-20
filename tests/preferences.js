const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const colors = vm.runInNewContext(fs.readFileSync('theme/colors.js', 'utf8') + '\ndramaColors');

assert.equal(colors.hex('rgb(0, 16, 255)'), '#0010ff');
assert.equal(colors.hex('rgba(1, 2, 3, 0.5)'), null);
assert(colors.readable('#767676', ['#ffffff']));
assert(!colors.readable('#777777', ['#ffffff']));
assert(!colors.readable('#767676', ['#ffffff', '#eeeeee']));
assert(colors.readable('#FF8C42', ['#161616', '#1e1e1e']));
for (const bad of ['#fff', '#12345678', 'url(x)', null, ['#ffffff'], 123456]) {
  assert(!colors.readable(bad, ['#000000']));
  assert(!colors.readable('#ffffff', [bad]));
}

const records = new Map();
const context = {URL, dramaColors: colors, localStorage: {
  getItem: key => records.get(key),
  setItem: (key, value) => records.set(key, value),
  removeItem: key => records.delete(key)
}};
const load = vm.runInNewContext(fs.readFileSync('theme/storage.js', 'utf8') + '\ndramaPreferences', context);
const script = 'https://example.org/book/_drama/reader.js';
const sibling = script.replace('/book/', '/other/');
const prefs = load(script);
Object.assign(prefs.saved, {width: 'wide', size: 'giant', palette: 'dark', accent: 'url(x)', extra: 1});
prefs.save();
assert.deepEqual({...load(script + '?v=1').saved}, {width: 'wide', palette: 'dark'});
assert.deepEqual({...load(sibling).saved}, {});
const other = load(sibling);
other.saved.size = 'large';
other.save();
const key = records.keys().next().value;
for (const data of ['{', 'null', '42', '[]']) {
  records.set(key, data);
  assert.deepEqual({...load(script).saved}, {});
}
load(script).save();
assert.equal(records.size, 1);
assert.equal(load(sibling).saved.size, 'large');
Object.defineProperty(context, 'localStorage', {get() { throw Error('blocked'); }});
const memory = load(script);
memory.saved.width = 'wide';
memory.save();
assert.equal(memory.saved.width, 'wide');

// A site may temporarily lock preferences without destroying the reader's choices.
function permissions(enabled) {
  const saved = {width: 'wide', size: 'large', palette: 'light', accent: '#ffffff'};
  const buttons = [];
  const panel = {hidden: true, append(el) { if (el.type === 'button') buttons.push(el); }};
  const root = {dataset: {}, style: {removeProperty() {}}};
  const document = {
    currentScript: {src: script}, documentElement: root,
    getElementById: () => panel,
    querySelector: name => ({content: name.includes('allow-width') && enabled ? 'on'
      : name.includes('drama-palette') ? 'dark' : 'off'}),
    createElement: () => ({append() {}, addEventListener(event, callback) { this[event] = callback; }})
  };
  vm.runInNewContext(fs.readFileSync('theme/preferences.js', 'utf8'), {
    document, matchMedia: () => ({addEventListener() {}}),
    dramaPreferences: () => ({saved, choices: prefs.choices, save() {}})
  });
  assert.equal(panel.hidden, !enabled);
  assert.deepEqual(root.dataset, {palette: 'dark', size: 'standard', width: enabled ? 'wide' : 'standard'});
  assert.equal(buttons.length, enabled ? 1 : 0);
  if (enabled) {
    buttons[0].click();
    assert.equal(root.dataset.width, 'standard');
    assert.deepEqual(saved, {size: 'large', palette: 'light', accent: '#ffffff'});
  }
}
permissions(false);
permissions(true);
