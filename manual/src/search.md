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
before body text, with closer spellings first in each group. When there
are only close matches, select **Did you mean** to search for the suggested
spelling. Enter in the search field still opens the first result.

Words of five to seven characters allow one edit. Longer words allow two.
Adding, removing or replacing a character counts as one edit, as does
swapping adjacent characters. A phrase allows two edits total and keeps
word order. Shorter words must match exactly. Queries containing punctuation
or longer than 80 UTF-16 units use literal matching only.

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
