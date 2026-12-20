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
