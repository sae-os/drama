(() => {
  const panel = document.getElementById('appearance');
  if (!panel) return;
  const root = document.documentElement;
  const meta = name => document.querySelector('meta[name="' + name + '"]')?.content;
  const defaults = {
    palette: meta('drama-palette') || 'system',
    size: 'standard', width: 'standard'
  };
  const allowed = {
    palette: meta('drama-allow-palette') !== 'off',
    size: meta('drama-allow-size') !== 'off',
    width: meta('drama-allow-width') !== 'off'
  };
  const allowAccent = meta('drama-accent-customizable') === 'on';
  const {choices, saved, save} = dramaPreferences(document.currentScript.src);
  const radios = [];
  function apply() {
    const state = {...defaults};
    for (const key of Object.keys(defaults)) {
      if (allowed[key] && saved[key]) state[key] = saved[key];
      root.dataset[key] = state[key];
    }
    paint();
    for (const radio of radios) radio.checked = state[radio.name] === radio.value;
  }

  function group(name, title, choices) {
    const field = document.createElement('fieldset');
    const legend = document.createElement('legend');
    legend.textContent = title;
    field.append(legend);
    for (const value of choices) {
      const label = document.createElement('label');
      const input = document.createElement('input');
      Object.assign(input, {type: 'radio', name, value});
      input.addEventListener('change', () => {
        saved[name] = value;
        save();
        apply();
      });
      radios.push(input);
      label.append(input, value[0].toUpperCase() + value.slice(1));
      field.append(label);
    }
    panel.append(field);
  }

  if (allowed.palette) group('palette', 'Palette', choices.palette);
  if (allowed.size) group('size', 'Text size', choices.size);
  if (allowed.width) group('width', 'Reading width', choices.width);
  let picker, value, message, probe;
  if (allowAccent) {
    picker = document.createElement('input');
    picker.type = 'color';
    const label = document.createElement('label');
    value = document.createElement('span');
    label.append('Accent ', picker, value);
    message = document.createElement('span');
    message.setAttribute('role', 'status');
    probe = document.createElement('span');
    probe.hidden = true;
    panel.append(label, message, probe);
  }

  function resolve(name) {
    probe.style.backgroundColor = 'var(--' + name + ')';
    return dramaColors.hex(getComputedStyle(probe).backgroundColor);
  }

  function paint() {
    delete root.dataset.accent;
    root.style.removeProperty('--reader-accent');
    if (!allowAccent) return;
    const custom = saved.accent;
    const safe = dramaColors.readable(custom, [resolve('paper'), resolve('wash')]);
    if (safe) {
      root.style.setProperty('--reader-accent', custom);
      root.dataset.accent = 'custom';
    }
    picker.value = custom || resolve('accent') || '#000000';
    value.textContent = picker.value;
    message.textContent = custom && !safe
      ? 'Using the theme accent. Choose a color with 4.5:1 contrast on both backgrounds.' : '';
  }

  function button(text, reset) {
    const control = document.createElement('button');
    control.type = 'button';
    control.textContent = text;
    control.addEventListener('click', () => {
      if (allowAccent) delete saved.accent;
      if (reset) {
        for (const name of Object.keys(choices)) {
          if (allowed[name]) delete saved[name];
        }
      }
      save();
      apply();
    });
    panel.append(control);
  }

  const anyAllowed = allowed.palette || allowed.size || allowed.width || allowAccent;
  if (allowAccent) {
    picker.addEventListener('input', () => {
      saved.accent = picker.value;
      save();
      apply();
    });
    button('Reset accent', false);
  }
  if (anyAllowed) button('Reset all', true);
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', paint);
  apply();
  if (anyAllowed) panel.hidden = false;
})();
