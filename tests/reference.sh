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
