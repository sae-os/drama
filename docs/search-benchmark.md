# Local search benchmark

Run `make bench-search` in the Nix development shell with Chromium on PATH.
To test an earlier executable run `python3 tests/search_bench.py /path/to/drama`.
This is a local diagnostic with no CI timing thresholds.

The fixture repeats three Usage headings with command examples, multilingual
text and one unique token per chapter. Each row uses one clean build and
three fresh Chromium profiles. Setup measures navigation start through
DOMContentLoaded, including book parsing. Each query uses three warmups and
20 timed input events per profile. Timings cover synchronous input handling
through forced layout, excluding paint. Values below are medians of the three
profiles' individual medians and p95s in milliseconds.

Linux x86-64, AMD Ryzen 7 PRO 8840HS, Chromium 158.0.8127.88.
Baseline 9f47928 compared with the section reader at the same corpus sizes.

| Reader | Chapters | Build (s) | JS bytes | gzip bytes | Setup (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original | 100 | 0.036 | 24995 | 1286 | 71.7 |
| Sections | 100 | 0.042 | 33985 | 1653 | 85.2 |
| Original | 1000 | 0.876 | 252695 | 12029 | 93.8 |
| Sections | 1000 | 0.961 | 343585 | 13746 | 122.3 |

| Reader | Chapters | Common median / p95 | Rare median / p95 | Absent median / p95 |
| --- | ---: | ---: | ---: | ---: |
| Original | 100 | 1.7 / 2.5 | 0.2 / 0.4 | 0.2 / 0.3 |
| Sections | 100 | 1.0 / 2.3 | 0.3 / 0.4 | 0.2 / 0.2 |
| Original | 1000 | 13.7 / 16.2 | 0.6 / 0.7 | 0.6 / 0.8 |
| Sections | 1000 | 1.8 / 4.2 | 0.7 / 1.1 | 0.3 / 0.6 |

The common query is `workspace`, the rare one is `token-00042` and
`unmatched-query` is absent. Common searches benefit from rendering only the
first ten results. The original reader rendered every matching chapter.
Section metadata costs additional bytes and initialization work. These short,
repetitive chapters compress well. Measure real books before extrapolating.
