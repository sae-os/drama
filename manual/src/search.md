# Offline search

Press `/` while reading to focus search. Try a chapter title, part of
a heading or a literal command such as `drama build`. Search runs in
your browser. Opening the book directly from disk works without a server.

## Open a result

Use the Down and Up arrows to move between the field, results and
**Show more**. Press Enter in the field to open the first result or
activate a focused link. Tab moves normally. Escape clears the list.
Use Back to return to the previous location.

A chapter title opens the chapter. A section match jumps to its heading.
Text before the first heading opens the top of the page. An excerpt shows
the match in context. Results appear ten at a time.

## Find technical terms

Search treats punctuation literally. Try `--port` or `getpgrp()`.
Search does not interpret regular expressions. Leading and trailing
spaces are ignored. Internal spaces matter. Matching uses Unicode NFC
and lowercase conversion. Accents remain significant.

Exact chapter titles come first, then exact headings. Prefixes follow,
then substrings, with titles ahead of headings in each group. Body text
and code follow. Ties follow the chapter list and section order.
Repeated matches in one destination share a result.

## Find a misspelled word

Try `workspcae` for `workspace` or `make defconfg` for `make defconfig`.
Close matches appear below literal results. Titles and headings come
before body text, with closer spellings first in each group. When the top result
corrects a typo, select **Did you mean** to search for the suggested
spelling. Enter in the search field still opens the first result.

Words of five to seven characters allow one edit. Longer words allow two.
Adding, removing or replacing a character counts as one edit, as does
swapping adjacent characters. A query allows two edits total.
Words under five characters receive no spelling corrections. Queries containing punctuation
or longer than 80 UTF-16 units use literal matching only.

## Search with several words

For a heading called **Policy and ownership files**, try `policy ownership`,
`ownership policy`, `pol own` or `polcy ownershp`. The reader highlights
the matched words separately. Skipping or reordering words does not
trigger a spelling suggestion.

Use two to eight words separated by single spaces. Each word needs a
distinct match within one section. The chapter title can supply part of
the match. Prefixes must have at least three characters. Literal results
still come first. Among additional results, the reader favors matches in
titles and headings, fewer edits, whole words, query order and shorter gaps.
Longer lists of words use the original consecutive phrase search.

## Configure search

These are the defaults in `book.toml`.

~~~toml
[search]
fuzzy = true
suggestions = true
max-results = 10
~~~

Set `fuzzy = false` for literal search only. Set `suggestions = false`
to hide the correction button while keeping close matches. Choose
`max-results` from 1 to 100 to control how many results appear per batch.
**Show more** loads the next batch.

## If search is unavailable

If scripts are disabled or the generated index is missing, follow the
chapter links. Rebuild the book and publish the entire output directory
together to keep the search index and heading links in sync.
