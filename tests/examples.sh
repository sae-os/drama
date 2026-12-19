#!/bin/sh
set -eu
drama=$PWD/core/bin/drama
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
"$drama" init
cat > src/introduction.md <<'END'
# Examples
~~~sh
touch unmarked
~~~
```sh,test
echo first >> ran
```
~~~sh,test
test "$(cat ran)" = first
echo second >> ran
~~~
END
"$drama" build
"$drama" check
PATH=/nonexistent "$drama" test > listing
grep -q 'src/introduction.md:5 sh,test' listing
if "$drama" test --wrong 2>/dev/null; then exit 1; fi
test ! -e ran
"$drama" test --run
printf 'first\nsecond\n' | cmp - ran
test ! -e unmarked

printf '~~~sh,test\nexit 7\n~~~\n' > src/introduction.md
if "$drama" test --run 2>err; then exit 1; fi
grep -q 'src/introduction.md:1: example failed (exit 7)' err
printf '~~~sh,test\ntouch partial\n~~~\n~~~sh,test\nexit 0\n' > src/introduction.md
if "$drama" test --run 2>err; then exit 1; fi
test ! -e partial
grep -q 'unclosed' err
