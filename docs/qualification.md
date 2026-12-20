# Reader qualification

## Repeat the checks

Use an x86-64 Linux development shell. The normal checks include short,
deterministic parser, publication and preview regressions. Heavy tests
are local. Use an isolated, disk-backed TMPDIR with at least 17 GB free
for the largest book. Check user quotas as well as free space.

~~~sh
nix develop
make check
make manual
make test-books
make stress SEED=60219 CASES=10000
make test-browsers
make bench BENCH_SIZES="100 1000 10000" BENCH_RUNS=3
nix flake check
nix build --no-link .#core .#preview .#manual
~~~

The books test expects sibling saeos, mess and yolo checkouts under PROJECTS,
which defaults to the parent directory. Browser tests require Chromium,
ChromeDriver, Firefox and geckodriver on PATH. Use matching drivers. Optionally
point DRAMA_WIKI_BOOK at a disposable built SaeWiki fixture with a KCONFIG_SEED
example. The browser matrix serves copies on loopback under a local-only
content policy. It checks responsive layouts, visible search matches and
resource origins. Chromium additionally covers keyboard navigation, forced
colors, simulated 200% zoom, print, clipboard, diagrams, math and disabled
scripts. These automated checks cannot establish screen-reader usability.

For a historical core binary without a preview helper, run
`python3 tests/search_bench.py /path/to/drama --sizes 100 1000`.
For a matching preview installation use `make bench BENCH_BINARY=/path/to/drama`.
Keep stdout for measurements and stderr for browser diagnostics. Direct Python
invocation emits JSON lines. Only records with a browser field contain a
completed search trial. Ignore records with warmup set. A timeout or missing
result is a failed measurement. The large run always uses one sample.

## Local results

Reference builds were the original bundled reader (94667d2), the merged
reader (df84a4b) and the candidate with reusable menus. Linux x86-64,
Ryzen 7 PRO 8840HS, GNAT 15.3, Chromium 158.0.8127.88. Each synthetic
chapter has a cross-link, multilingual text, three repeated headings, code
and a unique search token. At 100 and 1,000 chapters the table reports
medians of three trials after a warmup. At 10,000 the two references ran
concurrently and the candidate ran separately. Single samples are indicative.
There are no CI timing gates.

All times below are seconds. Reload measures an edit until the new HTML is
served over loopback, including polling. A dash indicates no measurement.

| Reader | Chapters | Check | Clean build | Repeat | Reload |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original | 100 | 0.011 | 0.025 | 0.030 | — |
| Merged | 100 | 0.013 | 0.038 | 0.045 | 0.532 |
| Candidate | 100 | 0.013 | 0.026 | 0.034 | 0.535 |
| Original | 1,000 | 0.077 | 1.219 | 1.224 | — |
| Merged | 1,000 | 0.100 | 1.168 | 1.216 | 1.848 |
| Candidate | 1,000 | 0.112 | 0.269 | 0.288 | 0.837 |
| Original | 10,000 | 0.825 | 107.806 | 108.134 | — |
| Merged | 10,000 | 0.830 | 112.522 | 112.939 | — |
| Candidate | 10,000 | 0.832 | 8.772 | 21.854 | 8.176 |

Peak clean-build RSS uses Linux wait4 in KiB. A child can inherit a high
water mark from its launcher, which limits comparisons on small inputs.
Index and site sizes are bytes. Gzip measures the index alone.

| Chapters | Candidate RSS | Index | Gzip | Site |
| --- | ---: | ---: | ---: | ---: |
| 100 | 29,888 | 34,585 | 1,661 | 625,509 |
| 1,000 | 31,096 | 349,585 | 13,756 | 45,592,208 |
| 10,000 | 69,512 | 3,535,585 | 131,434 | 4,595,767,207 |

The merged reader and candidate produced the same sizes. At 10,000 chapters
the merged clean build peaked at 68,100 KiB and the original at 67,744 KiB.
The menu is reused across pages with the same relative prefix. Breadcrumbs
advance in summary order. Each HTML page still contains a complete chapter
menu, so total output grows quadratically for flat books.

Browser times are milliseconds. Setup measures navigation through the
DOMContentLoaded callback. Each query reports median / p95 of 20 input
events after three warmups, including synchronous layout. The rare query
must find the expected chapter. The absent query must return no link.

| Reader | Chapters | Setup | Common | Rare | Absent |
| --- | ---: | ---: | ---: | ---: | ---: |
| Candidate | 100 | 106.9 | 1.3 / 2.3 | 0.5 / 0.7 | 0.3 / 0.4 |
| Candidate | 1,000 | 131.8 | 1.9 / 3.7 | 0.7 / 0.9 | 0.4 / 0.6 |
| Original | 10,000 | 439.1 | 159.7 / 191.5 | 5.0 / 7.3 | 5.1 / 6.6 |
| Merged | 10,000 | 3,636.6 | 11.4 / 18.8 | 5.3 / 7.9 | 3.3 / 5.5 |
| Candidate | 10,000 | 6,040.4 | 11.1 / 18.2 | 3.5 / 5.9 | 2.3 / 3.3 |

Large-book startup remains expensive. The single 10,000-page setup readings
cannot establish a causal change. Profile cold page loads separately from
disk-intensive builds before changing the reader or menu format.

## Regression evidence

- A read-only asset directory previously caused a rebuild to delete published
  pages before failing. The regression checks both rebuild and cleanup. Other
  fixtures cover stale inventories, occupied staging, links and collisions.
- Invalid UTF-8 previously passed validation. Malformed text now fails with
  a location and preview retains the previous page until recovery.
- 10,000 generated cases passed with seed 60219. No article HTML changed
  across 652 CommonMark and 670 GFM examples. Normalized matches remained
  245 and 251 respectively.
- Chromium 158 and Firefox 162 passed at 360, 768 and 1440 CSS pixels across
  both built-in layouts, the example theme and a frozen SaeWiki export
  (bea9fb7). The 15-chapter site matched its pinned build byte for byte.
  The packaged manual also matched the merged reader's manual.
- The packaged core built a fresh themed book. The installed preview served it.
  The dev-tools checks passed with a temporary input override on x86-64.
  AArch64 package names were evaluated only. Publish a permanent pin after
  verifying the signed upstream revision.
