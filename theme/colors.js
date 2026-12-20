const dramaColors = (() => {
  const valid = value => typeof value === 'string' && /^#[0-9a-f]{6}$/i.test(value);
  function hex(rgb) {
    const channels = /^rgb\((\d+), (\d+), (\d+)\)$/.exec(rgb);
    return channels && '#' + channels.slice(1).map(c => Number(c).toString(16).padStart(2, '0')).join('');
  }

  function luminance(color) {
    const [r, g, b] = color.slice(1).match(/../g).map(pair => {
      const s = parseInt(pair, 16) / 255;
      return s <= .04045 ? s / 12.92 : ((s + .055) / 1.055) ** 2.4;
    });
    return .2126 * r + .7152 * g + .0722 * b;
  }

  function readable(color, backgrounds) {
    if (!valid(color) || !backgrounds.length) return false;
    const a = luminance(color) + .05;
    return backgrounds.every(background => {
      if (!valid(background)) return false;
      const b = luminance(background) + .05;
      return Math.max(a, b) / Math.min(a, b) >= 4.5;
    });
  }
  return {valid, hex, readable};
})();
