# Testing examples

Use a fence marked `sh,test` to register a shell example. Here is a small
example that checks a file in this manual.

~~~sh,test
test -f src/SUMMARY.md
~~~

Run `drama test` to list marked blocks. The build, link checker and preview
never run them. Ordinary `sh` fences are for display only.

## Running trusted examples

Read the chapters and included files first. Only use `drama test --run`
when you trust all their contents. Each block runs in its own `sh -eu`
process with your permissions and environment in the book directory.
There is no sandbox or timeout. A nonzero exit stops the run.
