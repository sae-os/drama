// All chapter aliases and nested pages use the same generated asset directory.
function dramaPreferences(script) {
  const key = 'drama:reader:v1:' + new URL('../', script).href;
  const choices = {
    palette: ['system', 'light', 'dark', 'black'],
    size: ['small', 'standard', 'large'],
    width: ['standard', 'wide']
  };
  const saved = {};
  try {
    const record = JSON.parse(localStorage.getItem(key));
    if (record && typeof record === 'object' && !Array.isArray(record)) {
      for (const [name, allowed] of Object.entries(choices)) {
        if (allowed.includes(record[name])) saved[name] = record[name];
      }
      if (dramaColors.valid(record.accent)) saved.accent = record.accent;
    }
  } catch { /* Private browsing or invalid data. */ }

  function save() {
    try {
      if (Object.keys(saved).length) localStorage.setItem(key, JSON.stringify(saved));
      else localStorage.removeItem(key);
    } catch { /* Keep this page usable when storage is unavailable. */ }
  }
  return {choices, saved, save};
}
