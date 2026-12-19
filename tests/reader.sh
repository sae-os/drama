#!/bin/sh
# Optional browser integration test. Only the generated fixture is opened.
set -eu
drama="$PWD/core/bin/drama"
fixture="$PWD/tests/field-notes.md"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
"$drama" init
mkdir src/sub
echo '- [Second](sub/chapter.md)' >> src/SUMMARY.md
printf '# Second\n\n~~~\nprocedure Example\n~~~\n' > src/sub/chapter.md
cp "$fixture" src/introduction.md
"$drama" build
cd book/sub
sed 's@<head>@<head><meta http-equiv="Content-Security-Policy" content="script-src \x27none\x27">@' chapter.html > static.html
cat >> chapter.html <<'JS'
<script>
addEventListener('DOMContentLoaded', () => {
  const input = document.querySelector('input');
  document.dispatchEvent(new KeyboardEvent('keydown', {key:'/'}));
  input.value = 'beacon observations';
  input.dispatchEvent(new Event('input'));
  if (document.activeElement === input &&
      document.querySelector('#results a').href.endsWith('/introduction.html') &&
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
