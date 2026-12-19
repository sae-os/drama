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
grep -Fxq '<h1>Introduction</h1>' book/index.html
grep -Fxq '<p>Welcome to your book.</p>' book/index.html

cat > src/introduction.md <<'MARKDOWN'
## മലയാളം & <HTML>
"Hello" 'world'
🌍

###### End
####### Plain
MARKDOWN
"$drama" build
grep -Fxq '<h2>മലയാളം &amp; &lt;HTML&gt;</h2>' book/index.html
grep -Fxq '<p>&quot;Hello&quot; &#39;world&#39; 🌍</p>' book/index.html
grep -Fxq '<h6>End</h6>' book/index.html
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
