# Quarto Markdown exporter for Org Mode

This is a small exporter based on the Markdown exporter already existing in
Org mode. It allows exporting Org documents to Quarto Markdown (QMD) format for use with [Quarto](https://quarto.org/), a scientific and technical publishing system.

**This is a "works for me" exporter.** It supports Quarto-specific features, which will be expanded as needed. PRs are more than welcome, and I'd love to see this evolve into a more broadly useful project.

## Quarto Features Supported:

- Code blocks with extended attributes
- Divs and spans using Quarto syntax
- Admonition blocks (note, warning, important, tip, caution)
- Tables
- Basic YAML front matter with HTML, PDF, and RevealJS formats
- RevealJS slide background images (via REVEAL_DEFAULT_SLIDE_BACKGROUND property)

## Installation

Not available anywhere yet -- you'll need to load manually for now.

## Usage

This package adds an Org mode export backend for Quarto Markdown. You
can read more about [Org mode exporting here.](http://orgmode.org/manual/Exporting.html)

Exporting to Quarto Markdown is available through Org
mode's [export dispatcher](http://orgmode.org/manual/The-export-dispatcher.html#The-export-dispatcher)
once `ox-qmd` is loaded. Alternatively, exporting can be triggered by calling the
(autoloaded) function `M-x org-qmd-export-to-markdown`.

If you want to automatically load `ox-qmd` along with Org mode, then you can
add this snippet to your Emacs configuration:

```emacs-lisp
(eval-after-load "org"
  '(require 'ox-qmd nil t))
```

## Quarto Markdown Syntax

Quarto Markdown extends standard Markdown with features useful for technical documents. Some key features include:

### Code Blocks

```{python}
import numpy as np
print("Hello Quarto!")
```

### Callout Blocks (Admonitions)

::: {.note}
**Note**

This is a note callout block.
:::

::: {.warning}
**Warning**

This is a warning callout block.
:::

### Divs and Spans

::: {.custom-div #div-id}
This is a custom div.
:::

[This is a span]{.custom-class}

## Customization

### File-Level Keywords

The exporter supports several Org file keywords that control Quarto document metadata. These keywords work both for full document exports and subtree exports. Keywords are case-insensitive (e.g., both `#+AUTHOR:` and `#+author:` work).

Available keywords:
- `#+AUTHOR:` - Document author (default: "Matt Price")
- `#+BIBLIOGRAPHY:` - Path to bibliography file(s), comma-separated for multiple files
- `#+BACKGROUND_IMAGE:` - Background image for RevealJS presentations (default: "./images/background.png")
- `#+THEME:` - RevealJS theme (default: "default")
- `#+SLIDE_NUMBER:` - Show slide numbers in RevealJS (default: t)
- `#+TRANSITION:` - RevealJS transition type (default: "slide")
- `#+FOOTER:` - Footer text for RevealJS presentations

Example usage in an Org file:

```org
#+TITLE: My Presentation
#+AUTHOR: Jane Doe
#+BIBLIOGRAPHY: references.bib, additional-refs.bib
#+THEME: moon
#+BACKGROUND_IMAGE: ./assets/bg.jpg
#+SLIDE_NUMBER: t
#+TRANSITION: fade
#+FOOTER: Conference 2024

* First Section
Content here...
```

For subtree exports, you can also set these as properties on the headline:

```org
* Presentation Subtree
:PROPERTIES:
:EXPORT_FILE_NAME: my-presentation
:AUTHOR: Jane Doe
:BIBLIOGRAPHY: references.bib
:THEME: moon
:END:

Content here...
```

### Default Values

You can customize default values for these keywords by modifying the corresponding variables:
- `org-qmd-default-author`
- `org-qmd-default-bibliography`
- `org-qmd-default-background-image`
- `org-qmd-default-theme`
- `org-qmd-default-slide-number`
- `org-qmd-default-transition`
- `org-qmd-default-footer`

### Advanced Customization

You can further customize the front matter by modifying the `org-qmd-front-matter` function.