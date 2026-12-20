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
There are no regular expressions or fuzzy matches. Leading and trailing
spaces are ignored. Internal spaces matter. Matching uses Unicode NFC
and lowercase conversion. Accents remain significant.

Exact chapter titles come first, then exact headings. Prefixes follow,
then substrings, with titles ahead of headings in each group. Body text
and code come last. Ties follow the chapter list and section order.
Repeated matches in one destination share a result.

## If search is unavailable

If scripts are disabled or the generated index is missing, follow the
chapter links. Rebuild the book and publish the entire output directory
together to keep the search index and heading links in sync.
