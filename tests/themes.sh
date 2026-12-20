#!/bin/sh
set -eu
cli=${DRAMA_CLI:-"$PWD/core/bin/drama"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
"$cli" init
mkdir src/sub
echo '- [Guide](sub/guide.md)' >>src/SUMMARY.md
printf '# Guide\n\n`demo`\n\n![Example](image.png)\n' >src/sub/guide.md
printf 'image' >src/sub/image.png
"$cli" build
cp book/index.html original
cp book.toml default
configure() {
    cp default book.toml
    printf '\n[theme]\ndirectory = "%s"\n' "$1" >>book.toml
}
reject() {
    for cmd in check build; do
        if "$cli" "$cmd" 2>err; then exit 1; fi
        grep -F "$1" err
        cmp book/index.html good
        test ! -e book.drama-tmp
    done
}
mkdir -p skin/assets/icons
echo 'body {color: red}' >skin/theme.css
echo 'throw Error("browser only")' >skin/theme.js
echo '<svg/>' >skin/logo.svg
cp skin/logo.svg skin/favicon.svg
cp skin/logo.svg skin/assets/icons/a.svg
echo private >skin/notes
configure skin
"$cli" check
"$cli" build
cp book/index.html good
for file in theme.css logo.svg favicon.svg theme.js; do
    grep -q "../_drama/theme/$file" book/sub/guide.html
    cmp skin/$file book/_drama/theme/$file
done
cmp skin/assets/icons/a.svg book/_drama/theme/assets/icons/a.svg
test ! -e book/_drama/theme/notes
mkdir -p src/_drama/theme
reject reserved
rmdir src/_drama/theme
ln -s ../../default skin/assets/link
reject link
unlink skin/assets/link
for path in src src/sub book book/foo book.drama-tmp; do
    configure "$path"
    reject overlap
done
for path in ../skin /tmp; do
    configure "$path"
    reject unsafe
done
configure missing
reject missing
cp default book.toml
"$cli" build
cmp original book/index.html
test ! -e book/_drama/theme

configure skin
cp book/index.html good
echo '{{bogus}}' >skin/page.html
reject 'unknown slot'
echo '{{article}}{{article}}' >skin/page.html
reject 'duplicate slot'
echo '{{title}}' >skin/page.html
reject 'missing slot'
echo '{{' >skin/page.html
reject unterminated
cat >skin/page.html <<'HTML'
<!doctype html>
<html><head><meta charset="utf-8"><title>{{title}}</title>{{assets}}</head>
<body>{{header}}<div class="layout">{{navigation}}{{article}}</div>
<aside>{{outline}}</aside>{{footer}}</body></html>
HTML
sed -i 's/My Book/Tea \& Coffee/' book.toml
"$cli" check
"$cli" build
page=book/sub/guide.html
grep -Fq '<title>Tea &amp; Coffee</title>' "$page"
grep -Fq '<footer>Tea &amp; Coffee</footer>' "$page"
grep -Fq '<a href="#guide">Guide</a>' "$page"
grep -Fq 'href="../introduction.html"' "$page"
test ! -e book/_drama/theme/page.html
mkdir repeat
cp -R src skin book.toml repeat
(cd repeat && "$cli" build)
diff -r book repeat/book
