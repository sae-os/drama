.PHONY: check lint tools hello

check: lint tools hello test prove test-preview reproducible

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
	(cd server && gleam run -m hello) > gleam.out; \
	printf 'Gleam: '; cat gleam.out; \
	cmp expected gleam.out

.PHONY: build test

build:
	python3 theme/embed.py
	gprbuild -p -P core/drama.gpr

test: build
	sh tests/cli.sh
	sh tests/themes.sh
	python3 tests/navigation.py
	python3 tests/technical.py
	python3 tests/metadata.py
	python3 tests/publication.py
	python3 tests/encoding.py
	python3 tests/preferences.py
	python3 tests/search.py
	node tests/search.js
	node tests/preferences.js
	sh tests/examples.sh
	sh tests/reference.sh

.PHONY: prove
prove: build
	gnatprove --subdirs=proof -P core/drama.gpr -u markdown.adb scanner.adb --prover=z3 --mode=all --checks-as-errors=on --report=all

.PHONY: preview test-preview
preview: build
	cd server && gleam build
	mkdir -p core/bin/preview
	cp server/build/dev/erlang/drama_preview/ebin/*.beam core/bin/preview/
	install -m 755 server/launch core/bin/drama-preview
	sed -i "1c\#!$$(command -v sh)" core/bin/drama-preview

test-preview: preview
	python3 tests/preview.py

.PHONY: test-books
test-books: build
	sh tests/books.sh

.PHONY: manual reproducible
manual: build
	cd manual && ../core/bin/drama check && ../core/bin/drama build

reproducible: build
	sh tests/reproducible.sh

.PHONY: test-commonmark test-gfm test-stress
test-commonmark test-gfm test-stress: build
	python3 tests/markdown.py $(@:test-%=%)

test: test-commonmark test-gfm test-stress

.PHONY: test-fuzz compatibility
test-fuzz: build
	python3 -B tests/fuzz.py

compatibility: build
	python3 -B tests/corpus.py commonmark
	python3 -B tests/corpus.py gfm

check: test-fuzz compatibility

.PHONY: bench-search
bench-search: build
	python3 tests/search_bench.py

.PHONY: stress
SEED ?= 60219
CASES ?= 10000
stress: build
	python3 -B tests/fuzz.py --seed $(SEED) --cases $(CASES)

.PHONY: bench
BENCH_BINARY ?= core/bin/drama
BENCH_SIZES ?= 100 1000 10000
BENCH_RUNS ?= 3
bench: preview
	python3 tests/search_bench.py "$(BENCH_BINARY)" --sizes $(BENCH_SIZES) --runs $(BENCH_RUNS) --preview

.PHONY: test-browsers
test-browsers: build
	sh tests/reader.sh
	python3 tests/reader_matrix.py
