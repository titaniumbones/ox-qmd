;;; ox-qmd.el --- Quarto Markdown Back-End for Org Export Engine -*- lexical-binding: t; -*-

;; Copyright (C) 2014-2017 Lars Tveito, 2024 Matt Price

;; Author: Lars Tveito, Matt Price
;; Keywords: org, wp, markdown, quarto, qmd

;; This file is not part of GNU Emacs.

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Commentary:

;; This library implements a Quarto Markdown back-end for Org
;; exporter, based on the `md' back-end.

;;; Code:

(require 'ox-md)
(require 'ox-publish)


;;; User-Configurable Variables

(defgroup org-export-qmd nil
  "Options specific to Quarto Markdown export back-end."
  :tag "Org Quarto Markdown"
  :group 'org-export
  :version "24.4"
  :package-version '(Org . "8.0"))

(defcustom org-qmd-default-author "Matt Price"
  "Default author name for Quarto Markdown documents."
  :group 'org-export-qmd
  :type 'string)

(defcustom org-qmd-default-background-image "./images/background.png"
  "Default background image path for RevealJS presentations."
  :group 'org-export-qmd
  :type 'string)

(defcustom org-qmd-default-theme "default"
  "Default theme for RevealJS presentations."
  :group 'org-export-qmd
  :type 'string)

(defcustom org-qmd-default-slide-number t
  "Default slide number setting for RevealJS presentations."
  :group 'org-export-qmd
  :type 'boolean)

(defcustom org-qmd-default-transition "slide"
  "Default transition type for RevealJS presentations."
  :group 'org-export-qmd
  :type 'string)

(defcustom org-qmd-default-footer ""
  "Default footer text for RevealJS presentations."
  :group 'org-export-qmd
  :type 'string)

(defcustom org-qmd-default-bibliography "../Rise of the Machines.bib"
  "Default bibliography file path for documents."
  :group 'org-export-qmd
  :type 'string)

(defcustom org-qmd-default-format "revealjs"
  "Default Quarto format key emitted in the YAML frontmatter.
Override per-file with `#+QMD_FORMAT:'.  Common values:
- \"revealjs\"                — built-in Quarto Reveal.js format
- \"utsc-courses-revealjs\"   — UTSC Courses extension format
- \"html\", \"pdf\", etc.     — non-presentation formats"
  :group 'org-export-qmd
  :type 'string)


;; citations filter
(defun org-pandoc-citation-filter (backend)
  "Export filter to convert Org-mode citations to Pandoc format."
  (when (org-export-derived-backend-p backend 'md 'markdown 'pandoc)
    (goto-char (point-min))
    (while (re-search-forward "\\[cite:\\(@[^]]+\\)\\]" nil t)
      (replace-match "[\\1]"))))
(add-hook 'org-export-before-parsing-functions #'org-pandoc-citation-filter)
;;; Define Back-End

(org-export-define-derived-backend 'qmd 'md
  :filters-alist '((:filter-parse-tree . org-md-separate-elements))
  :options-alist '((:with-cite-processors nil)
                   (:org-qmd-custom "ORG_QMD_CUSTOM" nil nil)
                   (:qmd-bibliography "BIBLIOGRAPHY" nil org-qmd-default-bibliography)
                   (:qmd-background-image "BACKGROUND_IMAGE" nil org-qmd-default-background-image)
                   (:qmd-theme "THEME" nil org-qmd-default-theme)
                   (:qmd-slide-number "SLIDE_NUMBER" nil org-qmd-default-slide-number)
                   (:qmd-transition "TRANSITION" nil org-qmd-default-transition)
                   (:qmd-footer "FOOTER" nil org-qmd-default-footer)
                   (:qmd-format "QMD_FORMAT" nil org-qmd-default-format))
  :menu-entry
  '(?Q "Export to Quarto Markdown"
       ((?q "To temporary buffer"
            (lambda (a s v b) (org-qmd-export-as-markdown a s v)))
        (?Q "To file" (lambda (a s v b) (org-qmd-export-to-markdown a s v)))
        (?O "To file and open"
            (lambda (a s v b)
              (if a (org-qmd-export-to-markdown t s v)
                (org-open-file (org-qmd-export-to-markdown nil s v)))))))
  :translate-alist '((inner-template . org-qmd-inner-template)
                     (plain-text . org-qmd-plain-text)
                     (paragraph . org-qmd-paragraph)
                     (link . org-qmd-link)
                     (strike-through . org-qmd-strike-through)
                     (example-block . org-qmd-example-block)
                     (src-block . org-qmd-src-block)
                     (special-block . org-qmd-special-block)
                     (headline . org-qmd-headline)
                     (table-cell . org-qmd-table-cell)
                     (table-row . org-qmd-table-row)
                     (table . org-qmd-table)))


;;; Utility Functions

(defun org-qmd-format-attributes (element)
  "Convert ATTR_HTML and ATTR_QMD attributes to Pandoc-style attributes.
Returns a string in the format {.class #id key=value} or empty string if no attributes."
  (let* ((attr-html (org-export-read-attribute :attr_html element))
         (attr-qmd (org-export-read-attribute :attr_qmd element))
         (attributes (append attr-html attr-qmd))
         (class (plist-get attributes :class))
         (id (plist-get attributes :id))
         (style (plist-get attributes :style))
         (result-parts '()))
    
    ;; Add class attributes (prefix with .)
    (when class
      (dolist (cls (split-string class))
        (push (concat "." cls) result-parts)))
    
    ;; Add id attribute (prefix with #)
    (when id
      (push (concat "#" id) result-parts))
    
    ;; Parse style attribute for width, height, etc.
    (when style
      (let ((style-pairs (split-string style ";")))
        (dolist (pair style-pairs)
          (when (string-match "\\s-*\\([^:]+\\):\\s-*\\([^;]+\\)" pair)
            (let ((key (match-string 1 pair))
                  (value (match-string 2 pair)))
              (push (format "%s=%s" key value) result-parts))))))
    
    ;; Add other key-value attributes
    (let ((plist attributes))
      (while plist
        (let ((key (car plist))
              (value (cadr plist)))
          (when (and value
                     (not (member key '(:class :id :style))))
            (let ((key-str (substring (symbol-name key) 1))) ; Remove the :
              (push (format "%s=%s" key-str value) result-parts))))
        (setq plist (cddr plist))))
    
    ;; Format the result
    (if result-parts
        (format "{%s}" (string-join (reverse result-parts) " "))
      "")))

(defun org-qmd--parse-class-attr (extra-attr)
  "Extract the list of class names from a REVEAL_EXTRA_ATTR string.
EXTRA-ATTR looks like `class=\"foo bar\"`.  Returns a list of class
names (strings) or nil if no class attribute is present."
  (when (and extra-attr
             (string-match "class=\"\\([^\"]*\\)\"" extra-attr))
    (split-string (match-string 1 extra-attr) "[ \t]+" t)))

(defun org-qmd--heading-attr-string (classes)
  "Format CLASSES as a Quarto heading attribute string.
Returns ` {.foo .bar}` for non-empty CLASSES, or an empty string."
  (if classes
      (concat " {" (mapconcat (lambda (c) (concat "." c)) classes " ") "}")
    ""))

;;; Transcode Functions

;;;; Headline

(defun org-qmd-headline (headline contents info)
  "Transcode HEADLINE element into Quarto Markdown format.
CONTENTS is the headline contents.  INFO is a plist used as
a communication channel.

Recognises the `twoc' class on the headline's REVEAL_EXTRA_ATTR as a
trigger for a Quarto columns layout, with one column per
`#+begin_slideblock' child (any number; widths are 60/40 for two
columns and equal otherwise).  Any other classes in the attribute
(for example `smaller' or `text-heavy') are emitted on the heading
itself as ` {.foo .bar}` so Quarto/Reveal.js styles can target them."
  (let* ((level (org-export-get-relative-level headline info))
         (title (org-export-data (org-element-property :title headline) info))
         (reveal-extra-attr (org-element-property :REVEAL_EXTRA_ATTR headline))
         (classes (org-qmd--parse-class-attr reveal-extra-attr))
         (is-twoc (member "twoc" classes))
         ;; Drop `columns' from heading attrs: it has no semantics on a
         ;; Quarto Reveal slide-section element, and leaks as literal title
         ;; text in some themes.  Users wanting a working columns layout
         ;; should wrap their `#+begin_column' siblings in
         ;; `#+begin_columns' / `#+end_columns', which the generic
         ;; special-block handler translates to `::: {.columns}'.
         (heading-classes (remove "columns"
                                  (if is-twoc (remove "twoc" classes) classes)))
         (heading-attrs (org-qmd--heading-attr-string heading-classes)))
    (cond
     ;; twoc: render columns layout for any number of slideblocks
     (is-twoc
      (let* ((slideblocks (org-element-map headline 'special-block
                            (lambda (block)
                              (when (string= (org-element-property :type block) "slideblock")
                                block))
                            info))
             (notes-blocks (org-element-map headline 'special-block
                             (lambda (block)
                               (when (string= (org-element-property :type block) "notes")
                                 block))
                             info))
             (n (length slideblocks))
             ;; Preserve the historical 60/40 split for two columns;
             ;; distribute evenly for three or more.
             (col-widths (cond ((= n 2) '(60 40))
                               ((> n 0) (make-list n (floor (/ 100.0 n))))
                               (t nil)))
             (notes-content (when (>= (length notes-blocks) 1)
                              (org-export-data
                               (org-element-contents (nth 0 notes-blocks))
                               info))))
        (concat
         (make-string level ?#)
         " "
         title
         heading-attrs
         "\n\n"
         "::: {.columns}\n\n"
         (mapconcat
          (lambda (idx)
            (let* ((slideblock (nth idx slideblocks))
                   ;; A slideblock under a twoc headline is unwrapped into its
                   ;; column div, so any #+attr_html / #+attr_qmd on the block
                   ;; itself would normally be lost.  Hoist its classes/ids onto
                   ;; the .column wrapper so e.g. `#+ATTR_HTML: :class fragment'
                   ;; on a slideblock fragments the whole column.
                   (extra (org-qmd-format-attributes slideblock))
                   (extra-inner (if (string= extra "")
                                    ""
                                  (concat " " (substring extra 1 -1)))))
              (concat
               (format "::: {.column%s width=%d%%}\n"
                       extra-inner (nth idx col-widths))
               (or (org-export-data
                    (org-element-contents slideblock)
                    info)
                   "")
               ":::\n\n")))
          (number-sequence 0 (1- n))
          "")
         ":::\n\n"
         (when notes-content
           (concat "::: {.notes}\n" notes-content ":::\n\n")))))
     ;; Heading carries other classes: post-process the markdown heading
     ;; so the class attributes appear after the title.
     (heading-classes
      (let ((md-output (org-md-headline headline contents info)))
        (if md-output
            (replace-regexp-in-string
             "^\\(#+ [^\n]*\\)$"
             (lambda (m) (concat m heading-attrs))
             md-output nil nil nil)
          md-output)))
     ;; Default: delegate to the Markdown backend.
     (t (org-md-headline headline contents info)))))

;;; front-matter
(defun org-qmd-front-matter (info)
  "Add FRONT MATTER YAML to document for Quarto.
This includes basic metadata needed for Quarto documents.
INFO is a plist used as a communication channel."
  (let* ((title (org-export-data (plist-get info :title) info))
         (author (org-export-data (plist-get info :author) info))
         (background-image (plist-get info :qmd-background-image))
         (theme (plist-get info :qmd-theme))
         (slide-number (plist-get info :qmd-slide-number))
         (transition (plist-get info :qmd-transition))
         (footer (plist-get info :qmd-footer))
         (bibliography (plist-get info :qmd-bibliography))
         (format-key (or (plist-get info :qmd-format) "revealjs"))
         (reveal-background (org-element-property
                             :REVEAL_DEFAULT_SLIDE_BACKGROUND
                             (plist-get info :input-file)))
         (custom-css (plist-get info :org-qmd-custom)))
    (format "---
title: \"%s\"
author: %s
lightbox: true
format:
  %s:
    toc: false
    background-image: %s
    theme: %s
    slide-number: %s
    chalkboard: true
    transition: %s
    footer: \"%s\"%s
bibliography: \"%s\"
---

"
            (or title "Quarto Document")
            author
            format-key
            (or reveal-background background-image)
            theme
            (if (eq slide-number t) "true" (if slide-number (format "%s" slide-number) "false"))
            transition
            footer
            (if custom-css
                (format "\n    css: %s" custom-css)
              "")
            bibliography)))

;;;; Plain Text

(defun org-qmd-plain-text (text info)
  "Transcode a TEXT string into Quarto Markdown format.
TEXT is the string to transcode.  INFO is a plist holding
contextual information. Don't use smart quotes here."
  ;; The below series of replacements in `text' is order sensitive.
  ;; Protect `, *, _, and \
  (setq text (replace-regexp-in-string "[`*_\\]" "\\\\\\&" text))
  ;; Protect ambiguous #.  This will protect # at the beginning of
  ;; a line, but not at the beginning of a paragraph.  See
  ;; `org-md-paragraph'.
  (setq text (replace-regexp-in-string "\n#" "\n\\\\#" text))
  ;; Protect ambiguous !
  (setq text (replace-regexp-in-string "\\(!\\)\\[" "\\\\!" text nil nil 1))
  
  ;; Handle special strings, if required.
  (when (plist-get info :with-special-strings)
    (setq text (org-html-convert-special-strings text)))
  ;; Handle break preservation, if required.
  (when (plist-get info :preserve-breaks)
    (setq text (replace-regexp-in-string "[ \t]*\n" "  \n" text)))
  ;; Return value.
  text)

;;;; Paragraph

(defun org-qmd--image-only-paragraph-p (paragraph)
  "Return non-nil when PARAGRAPH's only non-whitespace child is an inline image.
In that case the link transcoder attaches the paragraph's #+attr_* as the
image's inline Quarto attributes, so the paragraph transcoder must skip the
trailing-attribute form to avoid emitting duplicates."
  (let ((non-ws (seq-remove (lambda (c) (and (stringp c) (string-blank-p c)))
                            (org-element-contents paragraph))))
    (and (= (length non-ws) 1)
         (let ((c (car non-ws)))
           (and (eq (org-element-type c) 'link)
                (org-export-inline-image-p c org-html-inline-image-rules))))))

(defun org-qmd-paragraph (paragraph contents info)
  "Transcode PARAGRAPH element into Quarto Markdown format.
CONTENTS is the paragraph contents.  INFO is a plist used as a
communication channel."
  (unless (plist-get info :preserve-breaks)
    (setq contents (concat (mapconcat 'identity (split-string contents) " ") "\n")))
  (let ((first-object (car (org-element-contents paragraph)))
        (attributes (org-qmd-format-attributes paragraph))
        (image-only (org-qmd--image-only-paragraph-p paragraph)))
    ;; If paragraph starts with a #, protect it.
    (when (and (stringp first-object) (string-match "\\`#" first-object))
      (setq contents (replace-regexp-in-string "\\`#" "\\#" contents nil t)))
    ;; Add Pandoc attributes if present, except when this is an image-only
    ;; paragraph -- org-qmd-link has already emitted them inline on the image.
    (cond
     ((string= attributes "") contents)
     (image-only contents)
     (t (concat contents attributes "\n")))))

;;;; Src Block

(defun org-qmd-src-block (src-block _contents info)
  "Transcode SRC-BLOCK element into Quarto Markdown format.
_CONTENTS is nil.  INFO is a plist used as a communication
channel."
  (let* ((lang (org-element-property :language src-block))
         (code (org-export-format-code-default src-block info))
         (attr (org-export-read-attribute :attr_qmd src-block))
         (label (org-element-property :name src-block))
         (options (or (plist-get attr :options) ""))
         (attributes (org-qmd-format-attributes src-block))
         (header (if (and lang label)
                     (format "```{%s, label=\"%s\"%s}\n" lang label (if (string= options "") "" (concat ", " options)))
                   (if lang
                       (format "```{%s%s}\n" lang (if (string= options "") "" (concat ", " options)))
                     "```\n")))
         (footer "```"))
    
    (concat header code footer
            (if (string= attributes "") "" (concat "\n" attributes)))))

;;;; Example Block

(defalias 'org-qmd-example-block #'org-qmd-src-block)

;;;; Strike-Through

(defun org-qmd-strike-through (_strike-through contents _info)
  "Transcode _STRIKE-THROUGH from Org to Quarto Markdown.
CONTENTS is the text with strike-through markup.  _INFO is a plist
holding contextual information."
  (format "~~%s~~" contents))

;;;; Table-Common

(defvar width-cookies nil)
(defvar width-cookies-table nil)

(defconst qmd-table-left-border "|")
(defconst qmd-table-right-border " |")
(defconst qmd-table-separator " |")

(defun org-qmd-table-col-width (table column info)
  "Return width of TABLE at given COLUMN.
INFO is a plist used as communication channel.  Width of a column
is determined either by inquerying `width-cookies' in the column,
or by the maximum cell with in the column."
  (let ((cookie (when (hash-table-p width-cookies)
                  (gethash column width-cookies))))
    (if (and (eq table width-cookies-table)
             (not (eq nil cookie)))
        cookie
      (progn
        (unless (and (eq table width-cookies-table)
                     (hash-table-p width-cookies))
          (setq width-cookies (make-hash-table))
          (setq width-cookies-table table))
        (let ((max-width 0)
              (specialp (org-export-table-has-special-column-p table)))
          (org-element-map
              table
              'table-row
            (lambda (row)
              (setq max-width
                    (max (length
                          (org-export-data
                           (org-element-contents
                            (elt (if specialp (car (org-element-contents row))
                                   (org-element-contents row))
                                 column))
                           info))
                         max-width)))
            info)
          (puthash column max-width width-cookies))))))

(defun org-qmd-make-hline-builder (table info char)
  "Return a function to build horizontal line in TABLE with given CHAR.
INFO is a plist used as a communication channel."
  (lambda (col)
    (let ((max-width (max 3 (org-qmd-table-col-width table col info))))
      (when (< max-width 1)
        (setq max-width 1))
      (make-string max-width char))))

;;;; Table-Cell

(defun org-qmd-table-cell (table-cell contents info)
  "Transcode TABLE-CELL element from Org into Quarto Markdown.
CONTENTS is content of the cell.  INFO is a plist used as a
communication channel."
  (let* ((table (org-export-get-parent-table table-cell))
         (column (cdr (org-export-table-cell-address table-cell info)))
         (width (org-qmd-table-col-width table column info))
         (left-border (if (org-export-table-cell-starts-colgroup-p table-cell info) "| " " "))
         (right-border " |")
         (data (or contents "")))
    (setq contents
          (concat data
                  (make-string (max 0 (- width (string-width data)))
                               ?\s)))
    (concat left-border contents right-border)))

;;;; Table-Row

(defun org-qmd-table-row (table-row contents info)
  "Transcode TABLE-ROW element from Org into Quarto Markdown.
CONTENTS is cell contents of TABLE-ROW.  INFO is a plist used as a
communication channel."
  (let ((table (org-export-get-parent-table table-row)))
    (when (and (eq 'rule (org-element-property :type table-row))
               ;; In QMD, rule is valid only at second row.
               (eq 1 (cl-position
                      table-row
                      (org-element-map table 'table-row 'identity info))))
      (let* ((table (org-export-get-parent-table table-row))
             (build-rule (org-qmd-make-hline-builder table info ?-))
             (cols (cdr (org-export-table-dimensions table info))))
        (setq contents
              (concat qmd-table-left-border
                      (mapconcat (lambda (col) (funcall build-rule col))
                                 (number-sequence 0 (- cols 1))
                                 qmd-table-separator)
                      qmd-table-right-border))))
    contents))

;;;; Special Block

(defun org-qmd-special-block (special-block contents info)
  "Transcode a SPECIAL-BLOCK element from Org to Quarto divs.
CONTENTS holds the contents of the block.  INFO is a plist
holding contextual information."
  (let* ((block-type (org-element-property :type special-block))
         (qmd-attributes (org-export-read-attribute :attr_qmd special-block))
         (title (plist-get qmd-attributes :title))
         (id (org-element-property :ID special-block))
         (class (plist-get qmd-attributes :class))
         (attr-str "")
         (pandoc-attributes (org-qmd-format-attributes special-block))
         (parent (org-export-get-parent special-block))
         (parent-type (org-element-type parent))
         (parent-props (when parent (org-element-property :REVEAL_EXTRA_ATTR parent)))
         (is-twoc-parent (member "twoc" (org-qmd--parse-class-attr parent-props))))
    
    ;; Skip processing if this is a slideblock or notes inside a twoc headline
    ;; These will be handled by the headline processor
    (if (and is-twoc-parent 
             parent-type 
             (eq parent-type 'headline)
             (or (string= block-type "slideblock")
                 (string= block-type "notes")))
        ""  ;; Return empty string if this is a special block in a twoc headline
      ;; Otherwise, proceed with normal processing:
      (progn
        (when id (setq attr-str (concat attr-str " #" id)))
        (when class (setq attr-str (concat attr-str " ." class)))
        
        (let ((div-attrs (if (string= pandoc-attributes "")
                             (if (string= attr-str "") "" (concat " " attr-str))
                           (substring pandoc-attributes 1 -1)))) ; Remove { }
          (cond
           ;; Handle admonition blocks
           ((member block-type '("note" "warning" "important" "tip" "caution"))
            (format "::: {.%s%s}\n%s%s\n:::\n" 
                    block-type 
                    (if (string= div-attrs "") "" (concat " " div-attrs))
                    (if title (format "**%s**\n\n" title) "")
                    (or contents "")))
           ;; Handle slideblock blocks
           ((string= block-type "slideblock")
            (format "::: {.%s%s}\n%s%s\n:::\n" 
                    block-type 
                    (if (string= div-attrs "") "" (concat " " div-attrs))
                    (if title (format "**%s**\n\n" title) "")
                    (or contents "")))
           ;; Handle notes blocks
           ((string= block-type "notes")
            (format "::: {.notes%s}\n%s%s\n:::\n" 
                    (if (string= div-attrs "") "" (concat " " div-attrs))
                    (if title (format "**%s**\n\n" title) "")
                    (or contents "")))
           ;; Handle column blocks (e.g., #+begin_column)
           ((string= block-type "column")
            (format "::: {.column%s}\n%s%s\n:::\n" 
                    (if (string= div-attrs "") "" (concat " " div-attrs))
                    (if title (format "**%s**\n\n" title) "")
                    (or contents "")))
           ;; Handle other div blocks
           (t
            (format "::: {%s%s}\n%s%s\n:::\n"
                    (if (string= block-type "div") "" (concat "." block-type))
                    (if (string= div-attrs "") "" (concat " " div-attrs))
                    (if title (format "**%s**\n\n" title) "")
                    (or contents "")))))))))

;;;; Table

(defun org-qmd-table (table contents info)
  "Transcode TABLE element into Quarto Markdown table.
CONTENTS is the contents of the table.  INFO is a plist holding
contextual information."
  (let* ((rows (org-element-map table 'table-row 'identity info))
         (no-header (or (<= (length rows) 1)))
         (cols (cdr (org-export-table-dimensions table info)))
         (build-dummy-header
          (lambda ()
            (let ((build-empty-cell (org-qmd-make-hline-builder table info ?\s))
                  (build-rule (org-qmd-make-hline-builder table info ?-))
                  (columns (number-sequence 0 (- cols 1))))
              (concat qmd-table-left-border
                      (mapconcat (lambda (col) (funcall build-empty-cell col))
                                 columns
                                 qmd-table-separator)
                      qmd-table-right-border "\n" qmd-table-left-border
                      (mapconcat (lambda (col) (funcall build-rule col))
                                 columns
                                 qmd-table-separator)
                      qmd-table-right-border "\n")))))
    (concat (and no-header (funcall build-dummy-header))
            (replace-regexp-in-string "\n\n" "\n" contents))))

;;;; Table of contents

(defun org-qmd-format-toc (headline info)
  "Return an appropriate table of contents entry for HEADLINE."
  (let* ((title (org-export-data
                 (org-export-get-alt-title headline info) info))
         (level (1- (org-element-property :level headline)))
         (indent (concat (make-string (* level 2) ? )))
         (anchor (or (org-element-property :CUSTOM_ID headline)
                     (org-export-get-reference headline info))))
    (concat indent "- [" title "]" "(#" anchor ")")))


;;;; links
(defun org-qmd-link (link desc info)
  "Transcode LINK object into Markdown format.
DESC is the description part of the link, or the empty string.
INFO is a plist holding contextual information.  See
`org-export-data'."
  (let* ((link-org-files-as-md
	  (lambda (raw-path)
	    ;; Treat links to `file.org' as links to `file.md'.
	    (if (string= ".org" (downcase (file-name-extension raw-path ".")))
		(concat (file-name-sans-extension raw-path) ".md")
	      raw-path)))
	 (type (org-element-property :type link))
	 (raw-path (org-element-property :path link))
	 (path (cond
		((string-equal  type "file")
		 (org-export-file-uri (funcall link-org-files-as-md raw-path)))
		(t (concat type ":" raw-path)))))
    (cond
     ;; Link type is handled by a special function.
     ((org-export-custom-protocol-maybe link desc 'md info))
     ((member type '("custom-id" "id" "fuzzy"))
      (let ((destination (if (string= type "fuzzy")
			     (org-export-resolve-fuzzy-link link info)
			   (org-export-resolve-id-link link info))))
	(pcase (org-element-type destination)
	  (`plain-text			; External file.
	   (let ((path (funcall link-org-files-as-md destination)))
	     (if (not desc) (format "<%s>" path)
	       (format "[%s](%s)" desc path))))
	  (`headline
	   (format
	    "[%s](#%s)"
	    ;; Description.
	    (cond ((org-string-nw-p desc))
		  ((org-export-numbered-headline-p destination info)
		   (mapconcat #'number-to-string
			      (org-export-get-headline-number destination info)
			      "."))
		  (t (org-export-data (org-element-property :title destination)
				      info)))
	    ;; Reference.
	    (or (org-element-property :CUSTOM_ID destination)
		(org-export-get-reference destination info))))
	  (_
	   (let ((description
		  (or (org-string-nw-p desc)
		      (let ((number (org-export-get-ordinal destination info)))
			(cond
			 ((not number) nil)
			 ((atom number) (number-to-string number))
			 (t (mapconcat #'number-to-string number ".")))))))
	     (when description
	       (format "[%s](#%s)"
		       description
		       (org-export-get-reference destination info))))))))
     ((org-export-inline-image-p link org-html-inline-image-rules)
      (let* ((path (cond ((not (string-equal type "file"))
			 (concat type ":" raw-path))
			((not (file-name-absolute-p raw-path)) raw-path)
			(t (expand-file-name raw-path))))
	    (caption (or 
		      ;; Try to get caption from the link's parent paragraph
		      (org-export-data
		       (org-export-get-caption
			(org-element-parent-element link))
		       info)
		      ;; Try to get caption from link itself
		      (org-export-data
		       (org-export-get-caption link)
		       info)
		      ;; Use description as fallback
		      desc))
            (parent (org-element-parent-element link))
            ;; Only inherit the paragraph's #+attr_* onto the image when the
            ;; image is the sole content of that paragraph -- otherwise the
            ;; attrs were meant for the paragraph, not the image.
            (attributes (when (and parent
                                   (eq (org-element-type parent) 'paragraph)
                                   (org-qmd--image-only-paragraph-p parent))
                          (org-qmd-format-attributes parent)))
            ;; Detect images inside `#+begin_r-stack ... #+end_r-stack`.
            ;; If the user did not attach their own #+attr_qmd / #+attr_html,
            ;; auto-apply `.fragment .fade-in-then-out` so only one image is
            ;; visible at a time as fragments advance. Users can opt out of
            ;; the auto-class by attaching any attrs to the image themselves.
            (enclosing-block (org-element-lineage link '(special-block)))
            (in-r-stack (and enclosing-block
                             (string= (org-element-property :type enclosing-block)
                                      "r-stack")))
            (has-user-attrs (and attributes (not (string= attributes ""))))
            (img-attrs (cond
                        ((and in-r-stack (not has-user-attrs))
                         "{.fragment .fade-in-then-out}")
                        (has-user-attrs attributes)
                        (t ""))))
	(concat (format "![%s](%s)"
                        (or caption "")
                        path)
                img-attrs)))
     ((string= type "coderef")
      (format (org-export-get-coderef-format path desc)
	      (org-export-resolve-coderef path info)))
     ((string= type "radio")
      (let ((destination (org-export-resolve-radio-link link info)))
	(if (not destination) desc
	  (format "<a href=\"#%s\">%s</a>"
		  (org-export-get-reference destination info)
		  desc))))
     (t (if (not desc) (format "<%s>" path)
	  (format "[%s](%s)" desc path))))))

;; function to find exportable subtree
(defun org-qmd--get-valid-subtree ()
  "Return the Org element for a subtree that has the right property.
The condition to check validity is that the EXPORT_FILE_NAME
property is defined for the subtree element.
As this function is intended to be called inside a valid lecture
post subtree, doing so also moves the point to the beginning of
the heading of that subtree.
Return nil if a valid Hugo post subtree is not found.  The point
will be moved in this case too."
  (catch 'break
    (while :infinite
      (let* ((entry (org-element-at-point))
             (fname (org-string-nw-p (org-element-property :EXPORT_FILE_NAME entry)))
             level)
        (when fname
          (throw 'break entry))
        ;; Keep on jumping to the parent heading if the current
        ;; entry does not have an EXPORT_FILE_NAME property.
        (setq level (org-up-heading-safe))
        ;; If no more parent heading exists, break out of the loop
        ;; and return nil
        (unless level
          (throw 'break nil))))))

;; function to export a qmd lecture
(defun org-qmd-wim ()
      "this has nothing to do with org-lms and is completely dependent on my own workflow.
  Export to qmd and return the file path."
      (interactive)
      (save-window-excursion
        (widen)
        (save-excursion
          (let ((subtree (org-qmd--get-valid-subtree)))
            ;; set async to true cause why not?
            (org-qmd-export-to-markdown nil t)))))

(defun org-qmd--open-preview-when-ready (&optional tries)
  "Poll for `quarto-mode--preview-url' and open it in a browser.
quarto-mode parses the Browse-at URL out of the preview subprocess
output but never opens a browser; this poller does. Gives up after
~30 seconds."
  (let ((tries (or tries 0)))
    (cond
     ((and (boundp 'quarto-mode--preview-url)
           quarto-mode--preview-url)
      (browse-url (url-recreate-url quarto-mode--preview-url)))
     ((> tries 60)
      (message "org-qmd: quarto preview never reported a URL"))
     (t
      (run-with-timer 0.5 nil
                      #'org-qmd--open-preview-when-ready (1+ tries))))))

(defun org-qmd-wim-with-preview ()
  "Export to QMD using org-qmd-wim and start quarto-preview if not already running.
This wrapper function:
1. Calls org-qmd-wim to export the current subtree to QMD
2. Switches to the exported QMD file and reverts it
3. Runs quarto-preview if not already running for this file
4. Opens the preview URL in a browser once quarto reports it
5. Switches back to the original org file"
  (interactive)
  (let ((original-buffer (current-buffer))
        (qmd-file (org-qmd-wim)))

    (if (not qmd-file)
        (message "Error: org-qmd-wim did not return a file path")
      ;; Switch to the QMD buffer and revert
      (let ((qmd-buffer (find-file-noselect qmd-file)))
        (with-current-buffer qmd-buffer
          (revert-buffer t t t)
          ;; Run quarto-preview if not already running
          (unless (and (boundp 'quarto-mode--preview-process)
                       quarto-mode--preview-process
                       (process-live-p quarto-mode--preview-process))
            ;; Clear any stale URL from a previous preview so the
            ;; poller doesn't open the old port before the new server
            ;; is listening.
            (when (boundp 'quarto-mode--preview-url)
              (setq quarto-mode--preview-url nil))
            (quarto-preview)
            (org-qmd--open-preview-when-ready)))

        ;; Switch back to original buffer
        (switch-to-buffer original-buffer)))))

;;;; Footnote section

(defun org-qmd-footnote-section (info)
  "Format the footnote section.
INFO is a plist used as a communication channel."
  (and-let* ((fn-alist (org-export-collect-footnote-definitions info)))
    (format
     "## Footnotes\n\n%s\n"
     (mapconcat (pcase-lambda (`(,n ,_type ,def))
                  (format
                   "%s %s\n"
                   (format (plist-get info :html-footnote-format)
                           (org-html--anchor
                            (format "fn.%d" n)
                            n
                            (format " class=\"footnum\" href=\"#fnr.%d\"" n)
                            info))
                   (org-trim (org-export-data def info))))
                fn-alist "\n"))))



;;;; Template

(defun org-qmd-get-pandoc-options (info)
  "Extract Pandoc options from the document.
INFO is a plist used as a communication channel."
  (let* ((tree (plist-get info :parse-tree))
         (pandoc-options nil))
    (org-element-map tree 'keyword
      (lambda (keyword)
        (when (string= (org-element-property :key keyword) "PANDOC_OPTIONS")
          (setq pandoc-options (org-element-property :value keyword))))
      info t)
    pandoc-options))

(defun org-qmd-inner-template (contents info)
  "Return body of document after converting it to Quarto Markdown syntax.
CONTENTS is the transcoded contents string.  INFO is a plist
holding export options."
  (let* ((depth (plist-get info :with-toc))
         (headlines (and depth (org-export-collect-headlines info depth)))
         (toc-string (or (mapconcat (lambda (headline)
                                      (org-qmd-format-toc headline info))
                                    headlines "\n")
                         ""))
         (toc-tail (if headlines "\n\n" ""))
         (front-matter (org-qmd-front-matter info))
         (pandoc-options (org-qmd-get-pandoc-options info))
         (pandoc-options-line (if pandoc-options
                                 (format "---\nexecute:\n  pandoc:\n    %s\n---\n\n" 
                                         pandoc-options)
                               ""))
         ;; Check if References section exists in the content
         (has-references-section (string-match-p "^# References$" contents)))
    (concat 
     front-matter
     pandoc-options-line
     toc-string toc-tail
     contents 
     ;; Add empty References section if it doesn't exist
     (if has-references-section "" "\n\n# References\n\n")
     (or (org-qmd-footnote-section info) ""))))


;;; Interactive function

;;;###autoload
(defun org-qmd-export-as-markdown (&optional async subtreep visible-only)
  "Export current buffer to a Quarto Markdown buffer.

If narrowing is active in the current buffer, only export its
narrowed part.

If a region is active, export that region.

A non-nil optional argument ASYNC means the process should happen
asynchronously.  The resulting buffer should be accessible
through the `org-export-stack' interface.

When optional argument SUBTREEP is non-nil, export the sub-tree
at point, extracting information from the headline properties
first.

When optional argument VISIBLE-ONLY is non-nil, don't export
contents of hidden elements.

Export is done in a buffer named \"*Org QMD Export*\", which will
be displayed when `org-export-show-temporary-export-buffer' is
non-nil."
  (interactive)
  (org-export-to-buffer 'qmd "*Org QMD Export*"
    async subtreep visible-only nil nil (lambda () (text-mode))))

;;;###autoload
(defun org-qmd-convert-region-to-md ()
  "Convert the region to Quarto Markdown.
This can be used in any buffer, this function assume that the
current region has org-mode syntax.  For example, you can write
an itemized list in org-mode syntax in a Markdown buffer and use
this command to convert it."
  (interactive)
  (org-export-replace-region-by 'qmd))

;;;###autoload
(defun org-qmd-export-to-markdown (&optional async subtreep visible-only)
  "Export current buffer to a Quarto Markdown file.

If narrowing is active in the current buffer, only export its
narrowed part.

If a region is active, export that region.

A non-nil optional argument ASYNC means the process should happen
asynchronously.  The resulting file should be accessible through
the `org-export-stack' interface.

When optional argument SUBTREEP is non-nil, export the sub-tree
at point, extracting information from the headline properties
first.

When optional argument VISIBLE-ONLY is non-nil, don't export
contents of hidden elements.

Return output file's name."
  (interactive)
  (let ((outfile (org-export-output-file-name ".qmd" subtreep)))
    (org-export-to-file 'qmd outfile async subtreep visible-only)))

;;;###autoload
(defun org-qmd-publish-to-qmd (plist filename pub-dir)
  "Publish an org file to Quarto Markdown.
FILENAME is the filename of the Org file to be published.  PLIST
is the property list for the given project.  PUB-DIR is the
publishing directory.
Return output file name."
  (org-publish-org-to 'qmd filename ".qmd" plist pub-dir))




;; Test function for twoc layout
(defun org-qmd-test-twoc-layout ()
  "Test the twoc layout functionality with a sample headline."
  (interactive)
  (let* ((org-export-with-toc nil)
         (org-export-with-section-numbers nil)
         (test-org-string "* Two-Column Slide
:PROPERTIES:
:REVEAL_EXTRA_ATTR: class=\"twoc\"
:END:

** slideblock
Content for the first column (60% width).

- Bullet point 1
- Bullet point 2
- Bullet point 3

** slideblock
Content for the second column (40% width).

Example image description

** notes
These are speaker notes that won't appear in the slide.
")
         (temp-buffer (get-buffer-create "*Org QMD Test*"))
         (result nil))
    (with-current-buffer temp-buffer
      (erase-buffer)
      (insert test-org-string)
      (org-mode)
      (setq result (org-export-as 'qmd nil nil nil))
      (kill-buffer))
    (with-current-buffer (get-buffer-create "*QMD Test Result*")
      (erase-buffer)
      (insert result)
      (markdown-mode)
      (switch-to-buffer-other-window (current-buffer)))))

(provide 'ox-qmd)

;;; ox-qmd.el ends here
