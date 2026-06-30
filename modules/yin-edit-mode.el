;;; yin-edit-mode.el --- EDIT (yin) mode commands  -*- lexical-binding: t; -*-
;;; Commentary:
;; ☯ YIN — everything you do in EDIT mode: a clean modern text editor where you
;; just type.  This file owns ALL the EDIT-mode command logic — motion, the
;; shift-arrow selection matrix, and editing operations (TAB / comment / drag).
;; The engine (ultra-instinct.el) owns the mode mechanism; the keys that invoke
;; these commands live in ultra-keybindings.el's YIN half.
;;
;; Add new EDIT-mode commands here.
;;; Code:

;; ── Enter YIN ───────────────
(defun ultra-edit ()
  "Switch to EDIT (yin) mode.
In a terminal (vterm) there is no EDIT layer — `i' just drops POWER back to
native terminal typing, so escape↔i toggles command↔insert in the shell too."
  (interactive)
  (ultra-power-mode -1)                     ; ☯ Turn off Yang mode
  (unless (derived-mode-p 'vterm-mode)
    (ultra-edit-mode 1)))                   ; ☯ Force turn on Yin mode (not in vterm)


;; ════════════════════════════════════
;; MOTION — move point, dropping any live selection
;; ════════════════════════════════════
;; A bare arrow in EDIT mode must also drop the shift-arrow region below, so
;; plain typing feels like a normal modern editor.

;; Character
(defun my/insert-clear-and-right ()
  "With a selection active, collapse to its END (deselect, cursor at the
right edge).  Otherwise move right one char."
  (interactive)
  (if (region-active-p)
      (let ((end (region-end))) (deactivate-mark) (goto-char end))
    (forward-char 1)))

(defun my/insert-clear-and-left ()
  "With a selection active, collapse to its BEGINNING (deselect, cursor at
the left edge).  Otherwise move left one char."
  (interactive)
  (if (region-active-p)
      (let ((beg (region-beginning))) (deactivate-mark) (goto-char beg))
    (backward-char 1)))

(defun my/insert-clear-and-up   () (interactive) (deactivate-mark) (previous-line 1))
(defun my/insert-clear-and-down () (interactive) (deactivate-mark) (next-line 1))

;; Word (Option/Meta)
(defun my/insert-jump-word-right () (interactive) (deactivate-mark) (forward-word 1))
(defun my/insert-jump-word-left  () (interactive) (deactivate-mark) (backward-word 1))

;; Structural / sexp (Control)
(defun my/insert-jump-sexp-right () (interactive) (deactivate-mark) (forward-sexp 1))
(defun my/insert-jump-sexp-left  () (interactive) (deactivate-mark) (backward-sexp 1))

;; ════════════════════════════════════
;; SELECTION — Shift + move extends a region (no modal visual state)
;; ════════════════════════════════════════════════════════════
;; Each command starts a region at point if there isn't one, then extends it by
;; the same unit its bare-arrow counterpart above moves.

;; Character / line
(defun my/insert-select-right () (interactive) (unless (region-active-p) (set-mark (point))) (forward-char 1))
(defun my/insert-select-left  () (interactive) (unless (region-active-p) (set-mark (point))) (backward-char 1))
(defun my/insert-select-up    () (interactive) (unless (region-active-p) (set-mark (point))) (previous-line 1))
(defun my/insert-select-down  () (interactive) (unless (region-active-p) (set-mark (point))) (next-line 1))

;; Word (Option/Meta)
(defun my/insert-select-opt-right () (interactive) (unless (region-active-p) (set-mark (point))) (forward-word 1))
(defun my/insert-select-opt-left  () (interactive) (unless (region-active-p) (set-mark (point))) (backward-word 1))

;; Structural / sexp (Control)
(defun my/insert-select-ctrl-right () (interactive) (unless (region-active-p) (set-mark (point))) (forward-sexp 1))
(defun my/insert-select-ctrl-left  () (interactive) (unless (region-active-p) (set-mark (point))) (backward-sexp 1))

;; Line-bound (Command/Super)
(defun my/insert-select-cmd-right () (interactive) (unless (region-active-p) (set-mark (point))) (move-end-of-line 1))
(defun my/insert-select-cmd-left  () (interactive) (unless (region-active-p) (set-mark (point))) (move-beginning-of-line 1))

;; ═══════════════════════════════════
;; EDITING OPERATIONS — TAB router, comment toggle, line drag
;; ═══════════════════════════════════
(defun my/python-fstring-snippet-tab-out-brace ()
  "Move out of `{...}' while editing the `pf' f-string snippet."
  (when (and (derived-mode-p 'python-mode)
             (fboundp 'yas-active-snippets)
             (yas-active-snippets)
             (eq (following-char) ?\})
             (save-excursion
               (re-search-backward "\\_<f[\"'][^\"'\n{]*{[^\"'\n}]*" (line-beginning-position) t)))
    (forward-char 1)
    t))

(defun my/smart-insert-tab ()
  "Jump snippet fields, expand snippets, tab out of brackets, or indent correctly."
  (interactive)
  (cond
   ;; (TAB never accepts the ghost — that's RET's job, see completion.el. TAB is
   ;; purely structure: tab-out, snippet-field nav, org, indent.)

   ;; 0. A selection is active (e.g. shift-arrow block) → indent the whole block,
   ;; keeping it selected so Tab / Shift-Tab keep shifting it (matches VISUAL > / <).
   ((use-region-p) (my/visual-indent))

   ;; 1. In `pf' f-strings, finish `{...}' before leaving the snippet field.
   ((my/python-fstring-snippet-tab-out-brace))

   ;; 2. If a snippet is active, move to the next snippet field.
   ((and (fboundp 'yas-active-snippets) (yas-active-snippets))
    (yas-next-field))

   ;; 3. Org structural line → promote / toggle (mirrors POWER's org TAB, which
   ;; reaches org-mode-map directly; in EDIT this ultra-edit-map binding shadows
   ;; it, so route through the same command). Prose lines fall through to indent.
   ((and (derived-mode-p 'org-mode)
         (fboundp 'my/org-tab-command)
         (or (org-at-heading-p) (org-at-item-p)))
    (my/org-tab-command))

   ;; (Snippets no longer expand on TAB — they expand by selecting them in the
   ;; company popup with RET, so a letter like `m' can't auto-expand `__main__'.)

   ;; 4. TAB OUT: If cursor is sitting right before a closer or quote, jump past it.
   ;; ASCII codes: right paren, right bracket, right brace, double quote, single quote.
   ((memq (following-char) '(41 93 125 34 39))
    (forward-char 1))

   ;; 5. Fallback: Python-specific spacing or standard smart indentation
   (t
    (indent-for-tab-command))))


;; ----------------------------------------------------------------
(defun my/toggle-comment-matrix ()
  "Comment or uncomment lines with `comment-or-uncomment-region'.

In EDIT mode with a selection, freezes the selection and cursor across the
toggle.  Otherwise toggles the current line in place."
  (interactive)
  (if (and (not (bound-and-true-p ultra-power-mode)) (use-region-p))
      ;; EDIT mode with a selection: toggle the spanned lines, then rebuild the
      ;; exact selection and cursor on the reflowed text so nothing deselects.
      (let* ((beg-line (line-number-at-pos (region-beginning)))
             (end-line (line-number-at-pos (region-end)))
             (curr-line (line-number-at-pos (point)))
             (curr-col (current-column))
             (anchor-top (< (mark) (point))))
        (save-excursion
          (let ((beg (save-excursion (goto-char (point-min)) (forward-line (1- beg-line)) (line-beginning-position)))
                (end (save-excursion (goto-char (point-min)) (forward-line (1- end-line)) (line-end-position))))
            (comment-or-uncomment-region beg end)))
        (let ((new-start (save-excursion (goto-char (point-min)) (forward-line (1- beg-line)) (line-beginning-position)))
              (new-end   (save-excursion (goto-char (point-min)) (forward-line (1- end-line)) (line-end-position)))
              (new-point (save-excursion (goto-char (point-min)) (forward-line (1- curr-line)) (move-to-column curr-col) (point))))
          (goto-char new-point)
          (set-mark (if anchor-top new-start new-end))
          (activate-mark)
          (setq deactivate-mark nil)))

    ;; No selection: toggle the current line in place.
    (save-excursion
      (comment-or-uncomment-region (line-beginning-position) (line-end-position)))))

(provide 'yin-edit-mode)
;;; yin-edit-mode.el ends here
