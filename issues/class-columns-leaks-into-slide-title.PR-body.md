# Drop `columns` class from heading attrs to fix Quarto Reveal title leak

## What's wrong

When an org headline carries `:REVEAL_EXTRA_ATTR: class="columns"`,
`org-qmd-headline` falls into the `heading-classes` branch and appends
` {.columns}` to the markdown heading. In Quarto Reveal.js this is broken
twice over:

1. `.columns` on a `<section>` element is not a recognised layout
   directive — Quarto Reveal's documented columns idiom is a wrapping
   `::: {.columns}` div around `::: {.column}` children.
2. The `{.columns}` text **renders as part of the slide title** in at
   least some Reveal themes (observed: `utsc-courses-revealjs`).

This silently broke 105 column slides across 22 lectures in a course
source originally written for `org-re-reveal` (where
`class="columns"` is the native column trigger).

## The fix

One-line: drop `columns` from the heading-attr class list inside
`org-qmd-headline`. The full code-comment explains the rationale and
points users at the structural alternative (`#+begin_columns`).

```diff
-         (heading-classes (if is-twoc (remove "twoc" classes) classes))
+         ;; Drop `columns' from heading attrs: it has no semantics on a
+         ;; Quarto Reveal slide-section element, and leaks as literal title
+         ;; text in some themes.  Users wanting a working columns layout
+         ;; should wrap their `#+begin_column' siblings in
+         ;; `#+begin_columns' / `#+end_columns', which the generic
+         ;; special-block handler translates to `::: {.columns}'.
+         (heading-classes (remove "columns"
+                                  (if is-twoc (remove "twoc" classes) classes)))
```

Other classes (`text-heavy`, `smaller`, etc.) are untouched; the `twoc`
branch is untouched; the default delegation to `org-md-headline` is
untouched.

## Test case

Added `test-columns.org` with three headings:

| Heading                                                                                | Expected output                                  |
|----------------------------------------------------------------------------------------|--------------------------------------------------|
| `* Columns slide` (`class="columns"`)                                                  | `# Columns slide` (no attrs)                     |
| `* Columns plus another class` (`class="columns text-heavy"`)                          | `# … {.text-heavy}` (columns dropped)            |
| `* No reveal_extra_attr at all`                                                        | Default delegation                               |

Verified locally via `Emacs --batch -l ox-qmd.el …` export — all three
match.

## Background reading

See `issues/class-columns-leaks-into-slide-title.md` in this branch for
the full diagnostic, including:

- a richer auto-wrap alternative that mirrors the `twoc` branch by
  automatically wrapping `#+begin_column` children in `::: {.columns}`
  (rejected here in favour of the minimal one-liner);
- a separate doubled-`{.columns}` artifact on third-level headlines
  (`***`) that the same fix happens to silence — root cause not yet
  traced.

## Migration note for legacy sources

Org files that previously relied on `class="columns"` to trigger
org-re-reveal's section-level columns layout must now wrap their column
blocks structurally:

```diff
 ** My slide
-:PROPERTIES:
-:REVEAL_EXTRA_ATTR: class="columns"
-:END:
 
+#+begin_columns
 #+ATTR_HTML: :style width:60%
 #+begin_column
 Left content.
 #+end_column

 #+ATTR_HTML: :style width:40%
 #+begin_column
 Right content.
 #+end_column
+#+end_columns
```

This is the standard Quarto Reveal pattern and produces
`::: {.columns}` → `::: {.column width=60%}` → `::: {.column width=40%}`
via the generic special-block handler.
