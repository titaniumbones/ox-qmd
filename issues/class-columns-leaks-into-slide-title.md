# `class="columns"` leaks `{.columns}` into Quarto Reveal slide titles

## Summary

When an org headline carries `:REVEAL_EXTRA_ATTR: class="columns"`, ox-qmd
emits the rendered Quarto heading as `# Slide title {.columns}`. In Quarto
Reveal.js (and at minimum the `utsc-courses-revealjs` theme), the
`{.columns}` is **rendered as literal text in the slide title** rather than
applied as a section-level class, because Quarto Reveal does not use
`.columns` on a section element as a layout directive — the documented
columns idiom is the wrapping `::: {.columns}` div around `::: {.column}`
children.

Net effect for downstream users:

- Visual regression: `{.COLUMNS}` (or theme-cased equivalent) appears
  appended to every column slide's title.
- No working columns layout: the `.columns` class on the section element
  has no Quarto Reveal semantics; columns inside don't lay out as columns
  unless the user also wraps them in a `::: {.columns}` div.
- Doubled emission in nested cases: I observed
  `## A "Universal" Passport System {.columns} {.columns}` on a third-level
  org headline (`***`) — needs separate investigation; the simple fix
  below removes both anyway.

## Reproduction

`repro.org`:

```org
* Test deck
:PROPERTIES:
:EXPORT_FILE_NAME: repro
:END:

** Two-column slide
:PROPERTIES:
:REVEAL_EXTRA_ATTR: class="columns"
:END:

#+ATTR_HTML: :style width:60%
#+begin_column
Left content.
#+end_column

#+ATTR_HTML: :style width:40%
#+begin_column
Right content.
#+end_column
```

`M-x org-qmd-export-to-markdown` produces:

```md
# Two-column slide {.columns}

::: {.column width=60%}
Left content.
:::

::: {.column width=40%}
Right content.
:::
```

…where the `{.columns}` on line 1 (a) appears as title text in the
rendered deck and (b) does not produce a working columns layout (the inner
column divs need to be wrapped in `::: {.columns}` to lay out).

## Root cause

`org-qmd-headline` (in `ox-qmd.el`) has explicit special-case handling for
`class="twoc"` that emits a proper `::: {.columns}` wrapper around
auto-generated `::: {.column}` blocks. Every other class falls into the
generic `heading-classes` branch, which appends `{.foo .bar}` to the
markdown heading via `replace-regexp-in-string`:

```elisp
(heading-classes
  (let ((md-output (org-md-headline headline contents info)))
    (if md-output
        (replace-regexp-in-string
         "^\\(#+ [^\n]*\\)$"
         (lambda (m) (concat m heading-attrs))
         md-output nil nil nil)
      md-output)))
```

This is fine for arbitrary CSS hooks (e.g. `class="text-heavy"`,
`class="smaller"`) where the user *wants* a `.text-heavy` class to land on
the section. It is wrong for `class="columns"`, because:

1. `.columns` on a section is not a Quarto Reveal layout directive.
2. The legacy org-re-reveal idiom used `class="columns"` on the slide
   itself to trigger columns layout; ox-qmd inherits the property but
   doesn't translate the idiom.

## Why this matters for legacy content

Sources originally written for `org-re-reveal` commonly carry
`:REVEAL_EXTRA_ATTR: class="columns"` on every multi-column slide,
together with `#+begin_column` / `#+end_column` blocks (or
`#+ATTR_HTML: :style width:60%` siblings). In my HISA02 course source,
this affected **105 slides** across 22 lectures — a silent breakage on
every column slide once the project migrated from org-re-reveal HTML
output to ox-qmd → Quarto Reveal.

## Proposed fix (minimal — one line)

Strip the `columns` class from `heading-classes` so it doesn't leak as a
header attribute, and let the user supply structural columns layout via
`#+begin_columns` / `#+end_columns` (which already works because the
generic special-block handler emits `::: {.columns}` for any unknown
block type).

In `org-qmd-headline`, change the `heading-classes` binding from:

```elisp
(heading-classes (if is-twoc (remove "twoc" classes) classes))
```

to:

```elisp
(heading-classes (remove "columns" (if is-twoc (remove "twoc" classes) classes)))
```

That's it. The `twoc` branch is untouched. The `is-twoc` flag already
gates auto-wrapping. Any user who wants an actual `.columns` section class
on the heading (unlikely, given the Quarto idiom) has a workaround:
`class="columns-literal"` or similar.

## Proposed fix (richer — auto-wrap, opt-in)

If you'd rather have `class="columns"` *also* trigger automatic
`::: {.columns}` wrapping around the headline's `#+begin_column` children
(symmetric with the `twoc` behaviour for `#+begin_slideblock`), add a
new branch to the `cond` in `org-qmd-headline`. Sketch:

```elisp
(is-columns
 (let* ((column-blocks (org-element-map headline 'special-block
                         (lambda (b)
                           (when (string= (org-element-property :type b) "column")
                             b))
                         info))
        (notes-blocks (org-element-map headline 'special-block
                        (lambda (b)
                          (when (string= (org-element-property :type b) "notes")
                            b))
                        info))
        (notes-content (when notes-blocks
                         (org-export-data
                          (org-element-contents (car notes-blocks)) info)))
        (col-contents (mapconcat
                       (lambda (b)
                         (or (org-qmd-special-block
                              b
                              (org-export-data (org-element-contents b) info)
                              info)
                             ""))
                       column-blocks "")))
   (concat
    (make-string level ?#) " " title heading-attrs "\n\n"
    "::: {.columns}\n\n"
    col-contents
    ":::\n\n"
    (when notes-content
      (concat "::: {.notes}\n" notes-content ":::\n\n")))))
```

with `is-columns` computed alongside `is-twoc`:

```elisp
(is-columns (member "columns" classes))
(heading-classes (cond (is-twoc      (remove "twoc"    classes))
                       (is-columns   (remove "columns" classes))
                       (t            classes)))
```

This is closer to the twoc precedent but introduces more new code. For a
"works for me" exporter (per README) I'd ship the one-line fix first.

## Test case

Add to `test-twoc.org` (or as a new `test-columns.org`):

```org
#+TITLE: class="columns" should not leak into the heading

* Columns slide
:PROPERTIES:
:REVEAL_EXTRA_ATTR: class="columns"
:END:

#+begin_columns
#+ATTR_HTML: :style width:60%
#+begin_column
Left.
#+end_column

#+ATTR_HTML: :style width:40%
#+begin_column
Right.
#+end_column
#+end_columns
```

Expected qmd output: the heading is `# Columns slide` (no `{.columns}`),
and the body emits `::: {.columns}` wrapping two `::: {.column}` divs.

## Related observation: doubled emission

On a third-level org headline (`***`) carrying
`:REVEAL_EXTRA_ATTR: class="columns"`, the qmd output is
`## Title {.columns} {.columns}` — the attribute appears twice. The
one-line fix above silences this because both copies of `columns` are
stripped, but the underlying duplication is its own bug, worth a separate
issue if you have the cycles. I haven't traced where the second copy
comes from; might be a regex backtracking artifact in the
`replace-regexp-in-string` on `^#+ [^\n]*$` interacting with how
`org-md-headline` formats nested headings.

---

Drafted 2026-05-13 from a HISA02 course-content migration. Happy to
turn either fix into a PR if useful.
