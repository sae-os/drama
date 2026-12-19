#!/bin/sh
set -eu
cli=$PWD/core/bin/drama
repos=${PROJECTS:-$(dirname "$PWD")}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

book() (
    project=$1
    shift
    mkdir -p "$work/$project/src"
    cd "$work/$project"
    printf '[book]\ntitle = "%s"\n' "$project" > book.toml
    echo '# Summary' > src/SUMMARY.md
    for name do
        cp "$repos/$project/docs/$name.md" src/
        echo "- [$name]($name.md)" >> src/SUMMARY.md
    done
    "$cli" check
    "$cli" build
    for name do
        test -s "book/$name.html"
        grep -Fq "href=\"$name.html\"" book/index.html
    done
    echo "$project: $# chapters"
)

book saeos display-api native-builds status
book mess manifest audit performance benchmarks
book yolo local planning running workspaces configuration
