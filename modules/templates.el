;;; templates.el --- Structural snippet bank (tempel)  -*- lexical-binding: t; -*-
;;; Commentary:
;; The on-demand "memory bank" of LARGER structural templates — lists, functions,
;; classes, data types — reached by one unified browser (`SPC i`): type to filter
;; (`list`, `func`…), arrows to pick, then fill the editable fields.
;;
;; Deliberately SEPARATE from the yasnippet+company auto-fill (`pr`/`pf`): tempel
;; never feeds company, so these never pop up while you type.  Definitions live in
;; ~/.config/emacs/templates (Lisp; grouped by mode — `fundamental-mode` = global).
;; While a template is active, TAB/S-TAB jump fields (tempel's own transient map).
;;; Code:

(use-package tempel
  :ensure t
  :init
  (setq tempel-path (expand-file-name "templates" user-emacs-directory)))
;; `SPC i' → `tempel-insert' (the unified browser) is bound in ultra-keybindings.el.

(provide 'templates)
;;; templates.el ends here
