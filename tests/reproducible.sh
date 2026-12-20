#!/bin/sh
set -eu
cli=${DRAMA_CLI:-"$PWD/core/bin/drama"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export LC_ALL=C
for run in first second; do
    if [ "$run" = first ]; then export TZ=UTC0; else export TZ=JST-9; fi
    mkdir "$tmp/$run"
    cp -R manual/book.toml manual/src "$tmp/$run/"
    chmod -R u+w "$tmp/$run/src"
    if [ "$run" = second ]; then touch -t 200101010000 "$tmp/$run/src/"*.md; fi
    (
        cd "$tmp/$run"
        "$cli" check
        "$cli" build
        test -s book/index.html
        cd book
        find . -type f -print0 | sort -z | xargs -0 sha256sum > "$tmp/$run.sha256"
    )
done
diff -u "$tmp/first.sha256" "$tmp/second.sha256"
sha256sum "$tmp/first.sha256" | cut -d' ' -f1
