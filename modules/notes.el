;;; notes.el --- Org-mode: modern rendering, focused writing, list QoL  -*- lexical-binding: t; -*-
;;; Commentary:
;; The org-mode experience: org-modern + olivetti, smart RET list continuation,
;; TAB/S-TAB promote-demote, depth-cycled bullets, bulletless checkboxes, and no
;; line-number gutter in prose.  See README.md for the full org keymap.
;;; Code:

;; ───────────────────────────────────
;; SECTION 1: ORG-MODE CORE
;; ───────────────────────────────────

(require 'org)

(setq org-directory "~/org/"
      org-default-notes-file "~/org/inbox.org"
      org-startup-indented t        ; Clean indented view
      org-startup-folded 'showall   ; Open files fully expanded
      org-hide-leading-stars t      ; Hide extra * on headers
      org-hide-emphasis-markers t   ; Hide *bold* markers when cursor away
      org-pretty-entities t         ; Render LaTeX symbols inline
      org-ellipsis " ▾"             ; Folded section indicator
      org-return-follows-link t     ; RET opens links
      ;; Don't insert blank lines between list items (stops the "extra space"
      ;; that crept in after editing checkbox/numbered lists).
      org-blank-before-new-entry '((heading . auto) (plain-list-item . nil))
      ;; Don't auto-indent text to align under lists/headlines. org-indent-mode
      ;; already provides the visual indent; this stops real alignment spaces
      ;; from "locking" your cursor at a list's indent after you exit it.
      org-adapt-indentation nil
      ;; Bullet/list nesting = 4 spaces per level (base 2 + this). LIST-ONLY —
      ;; does not affect heading indentation.
      org-list-indent-offset 2
      ;; Disable the incremental org-element cache. It periodically throws
      ;; "Invalid search bound (wrong side of point)" parser warnings during
      ;; structural edits (promote/demote, list surgery); turning it off trades
      ;; a little speed on huge files for a quiet, correct buffer.
      org-element-use-cache nil)

;; Auto-save org buffers when idle
(add-hook 'org-mode-hook #'auto-save-visited-mode)

;; ───────────────────────────────────
;; SECTION 2: ORG-MODERN (Live Rendering)
;; ───────────────────────────────────

(use-package org-modern :ensure t :demand t)

(setq org-modern-star '("◉" "○" "◈" "◇" "✿")  ; Header level symbols
      ;; Tables are aligned + drawn by valign below (pixel-perfect even with
      ;; hidden emphasis markers / wide glyphs), so org-modern leaves them alone.
      org-modern-table nil
      org-modern-checkbox '((?X  . "✅")
                             (?-  . "⬜")
                             (?\s . "☐"))         ; Checkbox rendering
      ;; Bullets are rendered by depth in `my/org-fontify-bullets' below, not by
      ;; character — so org-modern leaves list bullets alone.
      org-modern-list nil

      org-modern-block-fringe nil
      org-modern-keyword t
      org-modern-timestamp t)

(add-hook 'org-mode-hook #'org-modern-mode)

;; ── valign: pixel-aligned tables ───────────────────────────
;; org aligns tables by COUNTING characters, which breaks when display widths
;; differ — hidden =emphasis= markers, wide glyphs (→ • ☐), variable-pitch fonts.
;; valign re-aligns by actual pixel width, so columns render clean like a
;; spreadsheet.  `:config' so a pending install never breaks org.
(use-package valign
  :ensure t
  :demand t
  :init (setq valign-fancy-bar t)          ; crisp box-drawing column separators
  :config (add-hook 'org-mode-hook #'valign-mode))

;; ── Custom list rendering — depth-cycled bullets + bulletless checkboxes ──
;; We render bullets ourselves (org-modern-list is nil), so the glyph reflects
;; nesting DEPTH rather than the bullet character: • (level 1) → ◦ (2) → ▪ (3+).
;; Checkboxes hide the "- " org requires and show a lone box. Headings are never
;; touched — the matcher is guarded by `org-at-item-p', and `* heading' is not a
;; list item. Runs AFTER org-modern (append `t') so its display props win.
(defvar my/org-bullet-glyphs '("•" "◦" "▪")
  "Bullet glyphs by list depth — level 1, level 2, level 3-and-deeper.")

(defun my/org-bullet-glyph (indent)
  "Glyph for a list bullet indented INDENT columns (4 spaces per level)."
  (nth (min (/ indent 4) (1- (length my/org-bullet-glyphs))) my/org-bullet-glyphs))

(defun my/org-fontify-bullets (limit)
  "Font-lock matcher: show plain list bullets as depth-cycled glyphs.
Skips checkboxes (shown as boxes) and never touches headings."
  (let (hit)
    (while (and (not hit) (re-search-forward "^\\([ \t]*\\)\\([-+*]\\) " limit t))
      (let ((beg (match-beginning 2)) (end (match-end 2)) (indent (length (match-string 1))))
        (when (and (save-excursion (goto-char beg) (org-at-item-p))
                   (not (looking-at-p "\\[[ X-]\\]")))   ; not a checkbox
          (put-text-property beg end 'display (my/org-bullet-glyph indent))
          (setq hit t))))
    hit))

(defun my/org-prettify-lists ()
  "Install custom bullet glyphs + bulletless-checkbox font-lock in this buffer."
  (unless (memq 'display font-lock-extra-managed-props)
    (setq-local font-lock-extra-managed-props
                (cons 'display font-lock-extra-managed-props)))
  (font-lock-add-keywords nil
    '((my/org-fontify-bullets)
      ("^[ \t]*\\([-+*] \\)\\[[ X-]\\]"   ; the "- " in front of a checkbox
       1 '(face nil display "") t))       ; → hidden, leaving a lone box
    'append)
  (font-lock-flush))
(add-hook 'org-mode-hook #'my/org-prettify-lists t)

;; ── No company in prose ─────────────────────────────────────
;; Notes are prose, not code. Company's popup was hijacking RET (you press Enter
;; to start a new list/checkbox item — not to accept a completion), so turn it
;; off in Org. Yasnippet TAB-expansion still works.
(defun my/org-disable-company ()
  "Turn company off in Org so its popup can't steal RET."
  (when (fboundp 'company-mode) (company-mode -1)))
(add-hook 'org-mode-hook #'my/org-disable-company)

;; ── No line numbers in prose ────────────────────────────────
;; Org is focused writing (olivetti centers the column); a line-number gutter
;; fights that.  An org-mode-hook alone isn't enough — re-running
;; `global-display-line-numbers-mode' (e.g. on `SPC h r') re-enables it in
;; already-open buffers.  So exempt Org at the source: advise the global mode's
;; turn-on fn to skip Org.  Code buffers keep their numbers.
(defun my/no-line-numbers-in-org ()
  "Return nil in Org so `global-display-line-numbers-mode' skips the buffer."
  (not (derived-mode-p 'org-mode)))
(advice-remove 'display-line-numbers--turn-on #'my/no-line-numbers-in-org)
(advice-add 'display-line-numbers--turn-on :before-while #'my/no-line-numbers-in-org)
;; Clean up any Org buffers that already show numbers (e.g. a prior reload).
(dolist (buf (buffer-list))
  (with-current-buffer buf
    (when (derived-mode-p 'org-mode) (display-line-numbers-mode -1))))

;; ── Checkbox QoL: hop out of a freshly-typed box ────────────
;; With electric-pair, typing "- [ " yields "- [ |]" — cursor trapped before the
;; `]'.  When that space completes a fresh, empty "- [ ]", jump past the box and
;; add a space so you can type the item immediately (matches what RET does for
;; the next box).
(defun my/org-checkbox-electric-space ()
  "Advance past a just-completed `- [ ]' so you can start typing the item."
  (when (and (eq last-command-event ?\s)        ; the char just typed was SPACE
             (eq (char-after) ?\])              ; cursor sits right before ]
             (save-excursion
               (beginning-of-line)
               (looking-at-p "[ \t]*[-+*] \\[ \\]")))  ; a fresh empty checkbox
    (forward-char 1)   ; move past ]
    (insert " ")))     ; -> "- [ ] |"
(defun my/org-enable-checkbox-electric-space ()
  "Install `my/org-checkbox-electric-space' buffer-locally in Org."
  (add-hook 'post-self-insert-hook #'my/org-checkbox-electric-space nil t))
(add-hook 'org-mode-hook #'my/org-enable-checkbox-electric-space)

;; ───────────────────────────────────
;; SECTION 3: OLIVETTI (Focused Writing Layout)
;; ───────────────────────────────────

(use-package olivetti :ensure t :demand t)

(setq olivetti-body-width 88)   ; Comfortable reading column width

(add-hook 'org-mode-hook #'olivetti-mode)

;; ───────────────────────────────────
;; SECTION 4: ORG CAPTURE TEMPLATES
;; ───────────────────────────────────

(setq org-capture-templates
      '(("n" "Quick Note" entry
         (file "~/org/inbox.org")
         "* %?\n  %U\n"
         :empty-lines 1)

        ("t" "Task" entry
         (file "~/org/tasks.org")
         "* TODO %?\n  %U\n"
         :empty-lines 1)

        ("j" "Journal Entry" entry
         (file+datetree "~/org/journal.org")
         "* %?\n  %U\n"
         :empty-lines 1)))

;; ───────────────────────────────────
;; SECTION 5: KEYBINDINGS
;; ───────────────────────────────────

;; SPC o n/a/i are bound in ultra-keybindings.el's POWER leader.

;; ── Smart RET: auto-continue headings / lists / checkboxes ──
(defun my/org-empty-structure-p ()
  "Non-nil when point is on a heading or list item that has no content —
e.g. a bare \"- \", \"1. \", \"- [ ] \", or \"* \" you just created."
  (cond
   ((org-at-heading-p) (not (org-string-nw-p (org-get-heading t t t t))))
   ((org-at-item-p)
    (save-excursion
      (beginning-of-line)
      (looking-at-p "[ \t]*\\(?:[-+*]\\|[0-9]+[.)]\\)[ \t]+\\(?:\\[[ X-]\\][ \t]*\\)?$")))))

(defun my/org-ordered-item-p ()
  "Non-nil when the current line is an ordered list item (\"1. \", \"2) \", …)."
  (save-excursion
    (beginning-of-line)
    (looking-at-p "^[ \t]*[0-9]+[.)][ \t]")))

(defun my/org-insert-ordered-item ()
  "Insert a fresh ordered item after the current one, continuing the numbering.
We build it by hand because `org-meta-return' merges a numbered item that abuts
an unordered list into that list and silently turns it into a \"- \" bullet."
  (let (indent num term)
    (save-excursion
      (beginning-of-line)
      (looking-at "^\\([ \t]*\\)\\([0-9]+\\)\\([.)]\\)")
      (setq indent (match-string 1)
            num    (string-to-number (match-string 2))
            term   (match-string 3)))
    ;; insert at point so RET mid-item splits it (tail flows into the new item)
    (insert "\n" indent (number-to-string (1+ num)) term " ")))

(defun my/org-insert-checkbox-item ()
  "Insert a fresh PLAIN checkbox item after the current one, at the same indent.
Always a bare \"- [ ] \" — even when the current item is numbered — so checkboxes
never inherit a list number (they render as a lone box, not \"3. ☐\")."
  (let (indent)
    (save-excursion
      (beginning-of-line)
      (looking-at "^\\([ \t]*\\)")
      (setq indent (match-string 1)))
    ;; insert at point so RET mid-item splits it (tail flows into the new item)
    (insert "\n" indent "- [ ] ")))

(defun my/org-insert-bullet-item ()
  "Insert a fresh unordered item after the current one, reusing its bullet char
and indent.  Done by hand — `org-meta-return' reparses the whole contiguous list
and would convert an adjacent numbered list to bullets."
  (let (indent bullet)
    (save-excursion
      (beginning-of-line)
      (looking-at "^\\([ \t]*\\)\\([-+*]\\)")
      (setq indent  (match-string 1)
            bullet  (match-string 2)))
    ;; insert at point so RET mid-item splits it (tail flows into the new item)
    (insert "\n" indent bullet " ")))

(defun my/org-smart-return ()
  "RET that auto-continues structure in Org.

After a heading, bullet, numbered item, or checkbox, RET creates a fresh one of
the same kind (new checkboxes start unchecked, and stay plain boxes even inside
a numbered list).  Press RET on an empty one — you made it but typed nothing —
and the marker is removed, leaving an ordinary blank line.  Anywhere else RET
behaves like `org-return' (normal newline, table nav, link following)."
  (interactive)
  (cond
   ;; Empty marker → wipe it, drop back to a plain line.
   ((and (or (org-at-heading-p) (org-at-item-p)) (my/org-empty-structure-p))
    (delete-region (line-beginning-position) (line-end-position)))
   ;; Checkbox (even a numbered one) → fresh PLAIN "- [ ] " box, never numbered.
   ((org-at-item-checkbox-p) (my/org-insert-checkbox-item))
   ;; Ordered item → continue numbering by hand (see `my/org-insert-ordered-item').
   ((my/org-ordered-item-p) (my/org-insert-ordered-item))
   ;; Plain bullet item → reuse its bullet, by hand (don't reflow neighbors).
   ((org-at-item-p) (my/org-insert-bullet-item))
   ;; Heading → new heading of the same level.
   ((org-at-heading-p) (org-meta-return))
   ;; Everything else → normal Org return.
   (t (org-return))))

;; ── TAB / S-TAB: promote, demote, toggle (no Cmd-arrow hierarchy) ──
(defun my/org-tab-command ()
  "Org TAB: toggle a checkbox, demote a heading / indent a list item, else
fall back to org's normal TAB (folding on headlines, next field in tables)."
  (interactive)
  (cond
   ((org-at-item-checkbox-p) (org-toggle-checkbox))
   ;; ignore-errors → quiet no-op at the limit (e.g. a list item can't indent
   ;; past its parent).
   ((org-at-heading-p) (ignore-errors (org-demote-subtree)))
   ((org-at-item-p)    (ignore-errors (org-indent-item-tree)))
   (t (org-cycle))))

(defun my/org-shifttab-command ()
  "Org S-TAB: toggle a checkbox, promote a heading / outdent a list item, else
fall back to org's normal S-TAB (global visibility cycling)."
  (interactive)
  (cond
   ((org-at-item-checkbox-p) (org-toggle-checkbox))
   ;; ignore-errors → quiet no-op at the limit (e.g. a level-1 heading can't
   ;; promote any higher; a top-level item can't outdent).
   ((org-at-heading-p) (ignore-errors (org-promote-subtree)))
   ((org-at-item-p)    (ignore-errors (org-outdent-item-tree)))
   (t (org-shifttab))))

;; ── Clickable checkboxes (works in EDIT and POWER) ──────────
(defun my/org-checkbox-click (event)
  "Toggle an Org checkbox when you click directly on its [ ] box.

Clicks anywhere else behave normally — point is set by the click and only a
click that lands on the box itself flips it.  Mode-agnostic, so it works the
same in POWER (yang) as in EDIT (yin)."
  (interactive "e")
  (mouse-set-point event)
  (when (org-at-item-checkbox-p)
    (let ((p (point)))
      (save-excursion
        (beginning-of-line)
        (when (and (re-search-forward "\\[[ X-]\\]" (line-end-position) t)
                   (>= p (match-beginning 0)) (<= p (match-end 0)))
          (org-toggle-checkbox))))))

;; ── Cmd+B / I / U emphasis (org-buffer-local, not modal) ──
(defun my/org-bold      () "Toggle *bold* on the region/word (vim-free, Cmd+B)." (interactive) (org-emphasize ?*))
(defun my/org-italic    () "Toggle /italic/ (Cmd+I)."    (interactive) (org-emphasize ?/))
(defun my/org-underline () "Toggle _underline_ (Cmd+U)." (interactive) (org-emphasize ?_))

;; Org buffer controls (plain org-mode-map, not modal).
;; NOTE: no s-<arrow> bindings here — Cmd+arrows are left to their global meaning
;; (top/bottom of buffer, start/end of line) since that's the muscle memory.
;; Structure editing lives on TAB / S-TAB instead.  TAB works directly in POWER
;; (yang); in EDIT (yin) it's routed through `my/smart-insert-tab'.
(with-eval-after-load 'org
  (define-key org-mode-map (kbd "RET")        #'my/org-smart-return)
  (define-key org-mode-map (kbd "<return>")   #'my/org-smart-return)
  (define-key org-mode-map [mouse-1]          #'my/org-checkbox-click)  ; click the box to toggle
  (define-key org-mode-map (kbd "TAB")        #'my/org-tab-command)     ; promote / toggle
  (define-key org-mode-map (kbd "<tab>")      #'my/org-tab-command)
  (define-key org-mode-map (kbd "<backtab>")  #'my/org-shifttab-command) ; demote / toggle
  (define-key org-mode-map (kbd "S-<tab>")    #'my/org-shifttab-command)
  ;; Folding lives on Ctrl+Tab now that TAB/S-TAB do promote/demote.
  (define-key org-mode-map (kbd "C-<tab>")     #'org-cycle)     ; fold/unfold this section
  (define-key org-mode-map (kbd "C-S-<tab>")   #'org-shifttab)  ; fold/unfold the whole file
  (define-key org-mode-map (kbd "C-<backtab>") #'org-shifttab)  ; (macOS Shift+Tab variant)
  (define-key org-mode-map (kbd "C-<return>")  #'org-todo)      ; cycle TODO / DONE
  (define-key org-mode-map (kbd "s-<return>") #'org-insert-heading-respect-content)
  (define-key org-mode-map (kbd "s-b") #'my/org-bold)
  (define-key org-mode-map (kbd "s-i") #'my/org-italic)
  (define-key org-mode-map (kbd "s-u") #'my/org-underline))

(provide 'notes)
