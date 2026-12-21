#!/bin/sh
# Optional browser integration test. Only the generated fixture is opened.
set -eu
drama="$PWD/core/bin/drama"
scripts="$PWD/tests"
fixture="$PWD/tests/field-notes.md"
skin="$PWD/docs/field-theme"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
"$drama" init
mkdir src/sub
echo '- [Second](sub/chapter.md)' >> src/SUMMARY.md
printf '# Second\n\n~~~ada caption="example.adb"\nprocedure Example\n\t-- café\n  return "<&>";\n~~~\n' > src/sub/chapter.md
for i in $(seq 1 12); do
  printf '\n## Lookup %s\n\n~~~\ngetpgrp() <img onerror=alert(1)>\n~~~\n' "$i" >>src/sub/chapter.md
done
printf '\n> [!DANGER]\n> Test only.\n\n~~~sh\n%0200d\n~~~\n' 1 >>src/sub/chapter.md
cp "$fixture" src/introduction.md
cat >> src/introduction.md <<'MD'

Sum \(\sum_{i=1}^{n} a_{i}\).

\[
\begin{pmatrix}a_{11} & a_{12} \\ a_{21} & a_{22}\end{pmatrix}
\]
MD
"$drama" build
cp book/sub/chapter.html plain.html
cd book/sub
sed 's@<head>@<head><meta http-equiv="Content-Security-Policy" content="script-src \x27none\x27">@' chapter.html > static.html
cat >> chapter.html <<'JS'
<script>
addEventListener('DOMContentLoaded', () => {
  let copied;
  Object.defineProperty(navigator, 'clipboard', {value: {writeText(text) { copied = text; }}});
  document.querySelector('.code-block button').click();
  const expected = copied;
  navigator.clipboard.writeText = () => { throw Error('no clipboard'); };
  let fallback;
  document.execCommand = () => {
    const data = new DataTransfer();
    const event = new ClipboardEvent('copy', {clipboardData: data, cancelable: true});
    document.dispatchEvent(event);
    fallback = data.getData('text/plain');
    return event.defaultPrevented;
  };
  document.querySelector('.code-block button').click();
  if (fallback !== expected) return;
  const input = document.querySelector('input');
  document.dispatchEvent(new KeyboardEvent('keydown', {key:'/'}));
  input.value = 'beacon observations';
  input.dispatchEvent(new Event('input'));
  if (copied === 'procedure Example\n\t-- café\n  return "<&>";\n' &&
      document.activeElement === input &&
      document.querySelector('#results a').href.endsWith('/introduction.html#beacon-observations') &&
      document.querySelector('pre .kw').textContent === 'procedure') {
    document.body.dataset.test = 'passed';
  }
});
</script>
JS
for page in static chapter; do
    chromium --headless --disable-background-networking --no-first-run \
        --user-data-dir="$tmp/profile-$page" --dump-dom "file://$PWD/$page.html" > "$page.dom"
done
grep -q 'data-test="passed"' chapter.dom
grep -q '<h1 id="second">Second</h1>' static.dom
grep -q 'href="../introduction.html"' static.dom
grep -q '<pre><code>procedure Example' static.dom

chromium --headless --disable-background-networking --no-first-run \
    --user-data-dir="$tmp/profile-math" --virtual-time-budget=6000 \
    --dump-dom "file://$PWD/../index.html" > rendered.dom
grep -q 'class="katex"' rendered.dom
grep -q '<iframe .*title="Mermaid diagram"' rendered.dom
grep -q '<msub>' rendered.dom
grep -q '<mtable' rendered.dom

cd "$tmp"
cp -R "$skin" skin
printf '\n[build]\nbuild-dir="themed"\n[theme]\ndirectory="skin"\n' >>book.toml
cat >skin/theme.js <<'JS'
const outline = document.querySelector('.reading nav a');
if (outline.hash === '#second' &&
    getComputedStyle(outline.closest('nav')).borderLeftWidth === '3px' &&
    !document.querySelector('#search').hidden &&
    performance.getEntriesByType('resource').every(r => r.name.startsWith('file:'))) {
  document.body.dataset.theme = 'ready';
}
JS
"$drama" build
chromium --headless --disable-background-networking --no-first-run \
    --user-data-dir="$tmp/profile-theme" --dump-dom "file://$PWD/themed/sub/chapter.html" > theme.dom
grep -q 'data-theme="ready"' theme.dom

# Exercise exact CSS viewport widths even when the browser enforces a minimum
# window size. The outer document checks both normal and script-free readers.
printf '\n[reader]\nlayout="wiki"\nsection-numbering="on"\nsource-metadata="on"\nupdated="2024-02-29"\n' >>book.toml
printf "\n[appearance]\nallow-accent=\"on\"\n" >>book.toml
cp themed/sub/chapter.html custom.html
mv skin/page.html skin/unused
mv skin/theme.js skin/unused-js
echo '- [Short](sub/short.md)' >>src/SUMMARY.md
{
    echo '# One'
    for i in $(seq 1 60); do printf '\nText %s\n' "$i"; done
    printf '\n## Two\n## Three\n## Four\n## Five\n'
} >src/sub/short.md
echo '## Details' >>src/sub/chapter.md
"$drama" build
cd themed/sub
python3 - <<'PY'
from pathlib import Path
from html import escape
frames = []
for path in ("chapter.html", "../../custom.html", "../../plain.html"):
    page = Path(path).read_text()
    static = page.replace("<head>", """<head><meta http-equiv="Content-Security-Policy" content="script-src 'none'">""")
    for width in (360, 768, 1440):
        for doc in (page, static):
            frames.append(f'<iframe width="{width}" height="600" srcdoc="{escape(doc)}"></iframe>')
Path("widths.html").write_text("".join(frames))
PY
cat >>widths.html <<'JS'
<script>
addEventListener("error", e => document.body.dataset.failure = e.message + " at line " + e.lineno);
addEventListener('load', () => {
  for (const [i, frame] of Array.from(document.querySelectorAll('iframe')).entries()) {
    const doc = frame.contentDocument, win = frame.contentWindow;
    const get = selector => doc.querySelector(selector);
    const left = get('.chapters-rail'), right = get('.page-rail');
    const width = Number(frame.width), scripted = i % 2 === 0;
    const check = value => { if (!value) throw Error('frame ' + i); };
    check(win.innerWidth === width && doc.documentElement.scrollWidth <= width);
    check(get('figcaption').textContent.includes('example.adb') && get('[data-alert="DANGER"]'));
    const wide = get('main figure:last-of-type pre');
    if (width === 360) check(wide.scrollWidth > wide.clientWidth);
    const caption = get('main figure:last-of-type figcaption');
    check(caption.querySelector('.language').textContent === 'Shell');
    check(!!caption.querySelector('button') === scripted);
    check(caption.getBoundingClientRect().bottom <= wide.getBoundingClientRect().top + 1);
    const initial = caption.getBoundingClientRect().left;
    wide.scrollLeft = 90;
    check(caption.getBoundingClientRect().left === initial);
    const panel = get('#appearance');
    if (panel) {
      check(panel.hidden !== scripted);
      if (scripted) {
        const open = right?.open;
        if (right) right.open = true;
        panel.open = true;
        const choose = value => get('#appearance input[value="' + value + '"]').click();
        choose('black');
        choose('large');
        choose('wide');
        check(win.getComputedStyle(doc.documentElement).backgroundColor === 'rgb(0, 0, 0)');
        check(doc.documentElement.scrollWidth <= width);
        check(win.getComputedStyle(get('main')).maxWidth === 'none');
        check(parseFloat(win.getComputedStyle(get('main')).fontSize) > 19);
        const color = get('#appearance input[type=color]');
        check(Boolean(color) === Boolean(left));
        if (color) {
          color.value = '#ff8c42';
          color.dispatchEvent(new win.Event('input'));
          check(doc.documentElement.dataset.accent === 'custom');
          choose('light');
          check(!doc.documentElement.dataset.accent && get('#appearance [role=status]').textContent);
        }
        get("#appearance button:last-child").click();
        check(doc.documentElement.dataset.palette === 'system');
        panel.open = false;
        if (right) right.open = open;
      }
    }
    if (!left) continue;
    check(get('#second .section-number').textContent === '1' && get('.source-metadata time'));
    check(get('.chapters a[rel=prev]') && get('main #details'));
    check(left.open === (!scripted || width > 736));
    check(right.open === (!scripted || width > 1152));
    check(win.getComputedStyle(get('.wiki-layout')).display === (width === 360 ? 'flex' : 'grid'));
    check(get('#search').hidden !== scripted);
    const before = get('.reading').offsetWidth;
    left.querySelector('summary').click();
    if (width === 1440) check(get('.reading').offsetWidth > before);
    if (scripted) {
      check(get('.outline a[aria-current=location]'));
      const search = get('#search input');
      const query = value => {
        search.value = value;
        search.dispatchEvent(new win.Event('input'));
      };
      query('example.adb');
      check(get('#results a').href.endsWith('/sub/chapter.html#second'));
      query('getpgrp()');
      check(doc.querySelectorAll('#results a').length === 10);
      check(!get('#results img') && get('#results mark').textContent === 'getpgrp()');
      check(get('#results').getBoundingClientRect().right <= width);
      get('#results button').click();
      check(doc.querySelectorAll('#results a').length === 12);
      check(doc.activeElement === doc.querySelectorAll('#results a')[10]);
      query('Secnod');
      check(get('#results button').textContent === 'Did you mean second?');
      check(get('#results mark').textContent === 'Second');
      get('#results button').click();
      check(search.value === 'second' && doc.activeElement === search);
      query('Second');
      check(get('#results a').href.endsWith('/sub/chapter.html'));
      query('missing-term');
      check(!get('#results a') && get('#results [role=status]'));
      query('');
      check(!get('#results').childElementCount);
      const input = doc.createElement('textarea');
      doc.body.append(input);
      const slash = new win.KeyboardEvent('keydown', {key:'/', bubbles:true, cancelable:true});
      check(input.dispatchEvent(slash));
    }
    frame.dataset.checked = 'yes';
  }
  document.body.dataset.widths = 'passed';
});
</script>
JS
chromium --headless --disable-background-networking --no-first-run \
    --user-data-dir="$tmp/profile-widths" --dump-dom "file://$PWD/widths.html" > widths.dom
grep -q 'data-widths="passed"' widths.dom || { grep -o 'data-failure="[^"]*"' widths.dom; exit 1; }

if command -v chromedriver >/dev/null; then
    python3 "$scripts/reader_history.py" chapter.html
fi
