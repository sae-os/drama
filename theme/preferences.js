(() => {
  const panel = document.getElementById('appearance');
  if (!panel) return;
  const root = document.documentElement;
  const defaults = {
    palette: document.querySelector('meta[name="drama-palette"]').content,
    size: 'standard', width: 'standard'
  };
  const state = {...defaults};
  const radios = [];
  function apply() {
    for (const key of Object.keys(defaults)) root.dataset[key] = state[key];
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
        state[name] = value;
        apply();
      });
      radios.push(input);
      label.append(input, value[0].toUpperCase() + value.slice(1));
      field.append(label);
    }
    panel.append(field);
  }

  group('palette', 'Palette', ['system', 'light', 'dark', 'black']);
  group('size', 'Text size', ['small', 'standard', 'large']);
  group('width', 'Reading width', ['standard', 'wide']);
  const picker = document.createElement('input');
  picker.type = 'color';
  const label = document.createElement('label');
  const value = document.createElement('span');
  label.append('Accent ', picker, value);
  const message = document.createElement('span');
  message.setAttribute('role', 'status');
  const probe = document.createElement('span');
  probe.hidden = true;
  panel.append(label, message, probe);

  function resolve(name) {
    probe.style.backgroundColor = 'var(--' + name + ')';
    return dramaColors.hex(getComputedStyle(probe).backgroundColor);
  }

  function paint() {
    delete root.dataset.accent;
    root.style.removeProperty('--reader-accent');
    const custom = state.accent;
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
      delete state.accent;
      if (reset) Object.assign(state, defaults);
      apply();
    });
    panel.append(control);
  }

  picker.addEventListener('input', () => {
    state.accent = picker.value;
    apply();
  });
  button('Reset accent', false);
  button('Reset all', true);
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', paint);
  apply();
  panel.hidden = false;
})();
