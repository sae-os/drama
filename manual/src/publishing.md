# Publishing metadata and link previews

Start with a book created by `drama init`. Add these sections to `book.toml`,
replacing the example address with the public HTTPS directory of your site.
Local builds never contact that address.

~~~toml
[metadata]
base-url = "https://example.org/docs/"
language = "en"
title-template = "{page} | {book}"
description = "Field notes on building an operating system."
author = "Documentation team"
author-type = "Organization"
theme-color = "#ff873d"
robots = "index,follow"
json-ld = "on"

[social]
open-graph = "on"
locale = "en_US"
x-card = "summary_large_image"

[discovery]
sitemap = "on"
robots-txt = "on"
~~~

These sections are optional. Existing books retain their original output.
Public links, social cards, structured data and discovery files require
`base-url`. Use an HTTPS host without credentials, a port, query or fragment.
The first chapter and its index alias share the directory URL.
Other chapters keep their nested HTML paths.

The tab title uses the label in SUMMARY.md for `{page}` and the book title
for `{book}`. For a custom theme add `{{head-metadata}}` once inside the
head before `{{assets}}`. Write `<html{{language}}>` to let DRAMA supply
the language attribute. Keep `{{metadata}}` for the visible edition line.

## Page overrides

Place this at the start of a chapter. The example assumes a public image
at `src/assets/boot.png` with the default source directory.

~~~text
---
description: Boot the kernel in QEMU and inspect the serial console.
social-title: Your first boot
type: article
published: 2026-01-12
updated: 2026-02-01
image: assets/boot.png
image-alt: The guest shell after a successful boot
---
~~~

The page description takes priority. Otherwise DRAMA extracts opening
prose, including the next paragraph for very short introductions, then
falls back to the site description if there is no prose. Page `author`
and `robots` override site values. Set the optional site-wide `author-type`
to `Person` or `Organization` only when it applies to all bylines.

JSON-LD describes the site and each public page using Schema.org.
The default page type is WebPage. Use `type: article` for a technical
guide to emit TechArticle with any explicit page dates. Wiki templates
with visible breadcrumbs also emit a BreadcrumbList for linked paths.
DRAMA never uses the build clock for these dates.

## Social images

To use one supplied image, add `image = "assets/cover.png"` and
`image-alt = "Field Notes cover"` under `[social]`. Use a path relative
to the source root. Supported extensions are PNG, JPEG, GIF and WebP.
DRAMA checks the file path and extension. Check the image itself before
publishing. X uses the `twitter:` tag names. Choose `summary`,
`summary_large_image` or `off`. A large card without an image falls
back to a summary.

For automatic cards, add the following settings. DRAMA's development
shell provides the optional `drama-card` helper. From a DRAMA checkout,
`nix shell .#core .#cards` provides the CLI and helper together.
For another flake, add both packages to the build inputs. The core
package alone supports supplied images.

~~~toml
[social.images]
generate = "on"
background = "#161616"
foreground = "#eeeeee"
accent = "#ff873d"
watermark = "original"
watermark-opacity = 15
~~~

An explicit page image overrides generation. Otherwise a generated image
takes precedence over the shared image. Generation writes a 1200 by 630
PNG per public chapter under `_drama/social/`. Both aliases share a card.
The optional `logo = "logo.svg"` names a PNG or simple SVG relative to
the configured theme directory. Use self-contained artwork. External
references, scripts and embedded stylesheets are unsupported.

The helper uses Python with Pillow, resvg and DejaVu Sans from the pinned Nix packages.
The title and description share a vertically centered area. Transparent
logos also appear on the right in their original colors at 15% opacity.
Use `watermark = "accent"` for a single-color silhouette or `"off"` for
a wider text area. Set `watermark-opacity` to an integer from 0 to 100.
Zero disables the watermark. The header logo always keeps its colors.
Opaque logos stay in the header.
It wraps and shortens text to fit. Check the output for missing glyphs
when using scripts outside the font's coverage. A supplied image can
use any typeface. A failed render leaves the previous site in place.

## Publication checks

Run `drama check` and `drama build`. Inspect the generated HTML head,
images and sitemap before deploying. Social sites choose how to display
a preview and may cache it. Section anchors share the page preview.

Draft pages and pages marked `robots: noindex` stay out of the sitemap,
social cards and JSON-LD. They still appear in the output. Keep private
material outside the published source tree. The error page gets noindex.

The optional robots.txt allows crawling and links to the sitemap when
enabled. Crawlers look for this file at the host root. For a site under
a subdirectory, coordinate with the host owner to add the sitemap URL
to the existing root robots.txt. DRAMA performs no submissions or tracking.
