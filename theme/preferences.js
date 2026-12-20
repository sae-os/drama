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
  apply();
  panel.hidden = false;
})();
