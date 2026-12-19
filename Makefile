.PHONY: check lint tools hello

check: lint tools hello test prove

lint:
	reuse lint

tools:
	gnatmake --version
	gprbuild --version
	gnatprove --version
	gleam --version
	erl -version
	rebar3 version

hello:
	@set -eu; \
	work=$$(mktemp -d); \
	trap 'rm -rf "$$work"' EXIT; \
	cp -r core server "$$work/"; \
	cd "$$work"; \
	printf 'Hello, world!\n' > expected; \
	gprbuild -q -p -P core/hello.gpr -cargs -gnat2022; \
	core/obj/hello > ada.out; \
	printf 'Ada: '; cat ada.out; \
	cmp expected ada.out; \
	(cd server && gleam run) > gleam.out; \
	printf 'Gleam: '; cat gleam.out; \
	cmp expected gleam.out

.PHONY: build test

build:
	python3 theme/embed.py
	gprbuild -p -P core/drama.gpr

test: build
	sh tests/cli.sh
	sh tests/reference.sh

.PHONY: prove
prove: build
	gnatprove --subdirs=proof -P core/drama.gpr -u markdown.adb scanner.adb --prover=z3 --mode=all --checks-as-errors=on --report=all
