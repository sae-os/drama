#!/bin/sh
set -eu
drama="$PWD/core/bin/drama"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

reject() {
    status=0
    "$@" >out 2>err || status=$?
    test "$status" = 1
    test -s err
}

# The executable must work without any external commands on PATH.
PATH=/nonexistent "$drama" --help | grep -q 'Usage: drama'
test "$(PATH=/nonexistent "$drama" --version)" = "drama 0.1.0"
reject "$drama"
reject "$drama" unknown
reject "$drama" --help extra

PATH=/nonexistent "$drama" init
grep -q 'title = "My Book"' book.toml
grep -q '(introduction.md)' src/SUMMARY.md
grep -q '^# Introduction' src/introduction.md
for file in book.toml src/SUMMARY.md src/introduction.md; do
    echo 'My edits' >> "$file"
done
"$drama" init
for file in book.toml src/SUMMARY.md src/introduction.md; do
    grep -q '^My edits$' "$file"
done

mkdir fresh
cd fresh
reject "$drama" build
"$drama" init
PATH=/nonexistent "$drama" build
grep -Fxq '<h1 id="introduction">Introduction</h1>' book/index.html
grep -Fxq '<p>Welcome to your book.</p>' book/index.html

cat > src/introduction.md <<'MARKDOWN'
## മലയാളം & <HTML>
"Hello" 'world'
🌍

###### End
####### Plain
MARKDOWN
"$drama" build
grep -Fxq '<h2 id="മലയാളം--html">മലയാളം &amp; &lt;HTML&gt;</h2>' book/index.html
grep -Fxq '<p>&quot;Hello&quot; &#39;world&#39; 🌍</p>' book/index.html
grep -Fxq '<h6 id="end">End</h6>' book/index.html
grep -Fxq '<p>####### Plain</p>' book/index.html

: > src/introduction.md
"$drama" build
grep -Fxq '</body></html>' book/index.html
if grep -q '<p>\|<h[1-6]>' book/index.html; then exit 1; fi
mv book/index.html saved
ln -s ../saved book/index.html
reject "$drama" build

cd "$work"
mkdir custom
cd custom
"$drama" init
mv src chapters
cat > book.toml <<'CONFIG'
[book]
title = "Fish & Chips" # a comment
src = 'chapters'
[build]
build-dir = "public/site"
CONFIG
"$drama" build
grep -Fq '<title>Fish &amp; Chips</title>' public/site/index.html
test ! -e book
echo 'build-dir = "duplicate"' >> book.toml
reject "$drama" build
grep -q 'duplicate' err
printf '[book]\nsrc = 42\n' > book.toml
reject "$drama" build
grep -q 'book.toml:' err

cd "$work"
mkdir nested
cd nested
"$drama" init
mkdir src/guide
cat > src/SUMMARY.md <<'END'
# Summary
# Part One
- [Intro](./introduction.md)
  - [Details](guide/README.md)
  - [Soon]()
END
echo '[More](guide/README.md)' > src/introduction.md
echo '[Back](../introduction.md)' > src/guide/README.md
"$drama" build
grep -q 'href="guide/index.html"' book/index.html
grep -q 'href="../introduction.html"' book/guide/index.html
cp src/SUMMARY.md original
for bad in missing.md ../outside.md /absolute.md introduction.md guide/index.md; do
    cp original src/SUMMARY.md
    touch src/guide/index.md
    echo "- [Bad]($bad)" >> src/SUMMARY.md
    reject "$drama" build
done
cp original src/SUMMARY.md
ln -s .. src/escape
echo '- [Bad](escape/src/introduction.md)' >> src/SUMMARY.md
reject "$drama" build

cp original src/SUMMARY.md
reject "$drama" build
unlink src/escape
mkdir src/media
printf '\000\377\012' > src/media/image.bin
"$drama" build
cmp src/media/image.bin book/media/image.bin
grep -q '<strong>Part One</strong>' book/index.html
grep -q '<span>Soon</span>' book/index.html
grep -q 'rel="next" href="guide/index.html"' book/index.html
grep -q 'rel="prev" href="../introduction.html"' book/guide/index.html
echo 'keep' > book/extra
reject "$drama" clean
reject "$drama" build
grep -q keep book/extra
unlink book/extra
ln -s ../src book/link
reject "$drama" clean
unlink book/link
"$drama" clean
"$drama" clean
test ! -e book
test -f src/guide/README.md
ln -s src book
reject "$drama" build
reject "$drama" clean
unlink book
for path in src src/inside . ../outside /tmp; do
    printf '[build]\nbuild-dir = "%s"\n' "$path" > book.toml
    reject "$drama" clean
    reject "$drama" build
done
test -f src/guide/README.md

printf '[book]\nsrc = "src"\n' > book.toml
"$drama" build
cp book/index.html prior
echo 'Changed' > src/introduction.md
echo 'Conflict' > src/index.html
reject "$drama" build
cmp prior book/index.html
test ! -e book.drama-tmp
unlink src/index.html
unlink src/media/image.bin
"$drama" build
grep -q Changed book/index.html
test ! -e book/media/image.bin
"$drama" clean

mkdir book
echo 'unrelated' > book/private
reject "$drama" clean
reject "$drama" build
grep -q unrelated book/private
printf '[book]\nsrc = "src/guide"\n[build]\nbuild-dir = "src"\n' > book.toml
reject "$drama" clean
test -f src/guide/README.md

cd "$work"
mkdir markdown
cd markdown
"$drama" init
cat > src/introduction.md <<'END'
> quoted
> > nested

1. one
   - two
2. three

~~~ada
# <literal>
~~~
```
**unfinished**
END
"$drama" build
grep -Fq '<blockquote><p>quoted' book/index.html
grep -Fq '<ol><li>one<ul><li>two</li></ul>' book/index.html
grep -Fq '<pre><code># &lt;literal&gt;' book/index.html
grep -Fq '<pre><code>**unfinished**' book/index.html
printf '%070d text\n' 0 | tr 0 '>' > src/introduction.md
reject "$drama" build
grep -q nesting err

cat > src/introduction.md <<'END'
# Install!
## Install!
[Go](#install-1) **strong** *em* `<raw>`
![a"b](img.png) [JS](JaVaScRiPt:alert)
[site](https://example.org/?a=1&b="x")
<script>unsafe</script>

| Name | Value |
| ---- | ----- |
| *A* | **B** |
END
"$drama" build
grep -Fq '<h2 id="install-1">Install!</h2>' book/index.html
grep -Fq '<a href="#install-1">Go</a> <strong>strong</strong> <em>em</em> <code>&lt;raw&gt;</code>' book/index.html
grep -Fq '<img src="img.png" alt="a&quot;b"> JS' book/index.html
grep -Fq 'href="https://example.org/?a=1&amp;b=&quot;x&quot;"' book/index.html
grep -Fq '&lt;script&gt;unsafe&lt;/script&gt;' book/index.html
grep -Fq '<td><em>A</em></td><td><strong>B</strong></td>' book/index.html

cd "$work"
mkdir validation
cd validation
"$drama" init
mkdir src/sub
echo '- [A](sub/a.md)' >> src/SUMMARY.md
cat > src/introduction.md <<'END'
[Forward](sub/a.md#setup-1)
[Offline](https://example.invalid)
`[skip](missing.md)`
~~~
[ignore](#missing)
~~~
END
printf '# Setup\n# Setup\n[Local](#setup) ![asset](../ok.png)\n' > src/sub/a.md
touch src/ok.png
PATH=/nonexistent "$drama" check
test ! -e book
"$drama" build
cp -r book before
echo '- [Missing](lost.md)' >> src/SUMMARY.md
printf '[x](#no)\n![y](gone.png)\n[z](other.md)\n' >> src/sub/a.md
reject "$drama" check
grep -Fq 'SUMMARY.md:5: missing chapter: lost.md' err
grep -Fq 'sub/a.md:4: missing anchor: #no' err
grep -Fq 'sub/a.md:5: missing asset: gone.png' err
grep -Fq 'sub/a.md:6: missing chapter: other.md' err
grep -Fq '4 errors' err
diff -r before book

cd "$work"
mkdir aliases
cd aliases
"$drama" init
mkdir src/a
printf '# Summary\n- [First](a/README.md)\n' > src/SUMMARY.md
printf '# First\n[image](../asset.png)\n' > src/a/README.md
touch src/asset.png
"$drama" check
"$drama" build
grep -Fq 'href="asset.png"' book/index.html
grep -Fq 'href="../asset.png"' book/a/index.html
printf '[Missing](index.md)\n[Outside](../../outside)\n' >> src/a/README.md
reject "$drama" check
grep -Fq 'missing chapter: index.md' err
grep -Fq 'invalid target: ../../outside' err

# All reading content and navigation must exist without running scripts.
grep -Fq 'href="../_drama/reader.css"' book/a/index.html
grep -Fq 'href="#drama-main"' book/index.html
grep -Fq 'aria-current="page"' book/index.html
grep -Fq '<h1 id="first">First</h1>' book/index.html
grep -Fq '"a/index.html"' book/_drama/index.js
test -s book/_drama/reader.js

cd "$work"
mkdir includes
cd includes
"$drama" init
mkdir src/chapters
echo '- [Examples](chapters/example.md)' >> src/SUMMARY.md
printf 'skip\n<x>\n&y\nlast\n' > src/sample.txt
echo '## Included heading' > src/section.md
cat > src/chapters/example.md <<'END'
{{#include ../section.md}}
~~~text
{{#include ../sample.txt:2:3}}
~~~
END
"$drama" check
"$drama" build
grep -Fq 'id="included-heading"' book/chapters/example.html
grep -Fq '&lt;x&gt;' book/chapters/example.html
grep -Fq '&amp;y' book/chapters/example.html
if grep -q 'skip$\|last$' book/chapters/example.html; then exit 1; fi
ln -s ../book.toml src/linked
for target in missing ../book.toml linked sample.txt:3:2 sample.txt:0 sample.txt:10; do
    echo "{{#include $target}}" > src/introduction.md
    reject "$drama" build
    reject "$drama" check
done
