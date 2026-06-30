;;; git.el --- Magit  -*- lexical-binding: t; -*-
;;; Commentary:
;; The visual Git UI: stage hunks, commit, push, branch, view logs — all
;; interactively. Loads on first use; SPC g g/l/b open status/log/blame (bound
;; in ultra-keybindings.el). evil-collection is gone with evil — Ultra Instinct's
;; special-buffer handling keeps Magit's own keymaps intact.
;;; Code:

(use-package magit
  :commands (magit-status magit-dispatch magit-blame magit-log-current))

(provide 'git)
;;; git.el ends here
