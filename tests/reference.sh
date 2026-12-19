#!/bin/sh
set -eu
drama="$PWD/core/bin/drama"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
test "$(mdbook --version)" = 'mdbook v0.5.4'
"$drama" init
for dir in book site; do
    if test "$dir" = site; then
        mv src chapters
        printf '[book]\nsrc = "chapters"\n[build]\nbuild-dir = "site"\n' > book.toml
    fi
    "$drama" build
    mv "$dir" "drama-$dir"
    mdbook build
    for output in "$dir" "drama-$dir"; do
        grep -q 'Welcome to your book.' "$output/index.html"
    done
done

cat > chapters/SUMMARY.md <<'END'
# Summary
- [One](one.md)
- [Two](two.md)
END
echo '[Next](two.md#details)' > chapters/one.md
printf '# Details\n\n**bold**\n' > chapters/two.md
sed -i 's/"site"/"comparison"/' book.toml
"$drama" check
"$drama" build
mv comparison actual
mdbook build
for dir in actual comparison; do
    grep -Eq 'rel="next[^"]*" href="two.html"' "$dir/one.html"
    grep -Eq 'rel="prev[^"]*" href="one.html"' "$dir/two.html"
    grep -Fq 'href="two.html#details">Next</a>' "$dir/one.html"
    grep -Fq '<h1 id="details">' "$dir/two.html"
    grep -Fq '<strong>bold</strong>' "$dir/two.html"
done
