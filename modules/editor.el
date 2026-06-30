;;; editor.el --- Sane editing defaults  -*- lexical-binding: t; -*-
;;; Commentary:
;; Buffer/editing behaviour that isn't part of the Ultra Instinct modal engine:
;; pair insertion, native shift-selection + delete-selection, recent files, and
;; the config-reload command.  Visual settings live in ui.el; modal keys live in
;; the ultra-*.el modules.
;;; Code:

;; No confirmation prompt on quit.
(setq confirm-kill-emacs nil)

;; Recent files (SPC b b surfaces them via consult).
(recentf-mode 1)
(setq recentf-max-saved-items 25)

;; Auto-close brackets/quotes; don't pair right next to an existing pair.
(electric-pair-mode 1)
(setq-default electric-pair-inhibit-adjacent-pairs t)

;; Native modern selection: Shift extends a region, typing replaces it. This is
;; what Ultra Instinct's EDIT (yin) mode relies on for shift-arrow selection.
(setq shift-select-mode t)
(delete-selection-mode 1)

;; ── Hot reload (the SPC h … ladder) ────────────────────────
;; A ladder of reload scopes, lightest → heaviest.  `require' in init.el is a
;; no-op once a module is loaded, so to re-pick-up a module we `load'/`eval' it
;; directly.  Key layout lives in ultra-keybindings.el under SPC h.

(defun my/reload-this-file ()
  "Re-evaluate the current Elisp buffer — the fast single-file hot reload.
Applies the buffer as it stands; no save required."
  (interactive)
  (if (derived-mode-p 'emacs-lisp-mode 'lisp-data-mode)
      (progn (eval-buffer) (message "Reloaded %s" (buffer-name)))
    (user-error "Not an Elisp buffer — nothing to reload")))

(defun my/reload-module (module)
  "Reload one local MODULE by name (completing-read over modules/)."
  (interactive
   (let ((names (mapcar #'file-name-base
                        (directory-files
                         (expand-file-name "modules" user-emacs-directory)
                         nil "\\.el\\'"))))
     (list (completing-read "Reload module: " names nil t))))
  (load (expand-file-name (concat module ".el")
                          (expand-file-name "modules" user-emacs-directory))
        nil 'nomessage)
  (message "Reloaded module %s" module))

(defun my/reload-init ()
  "Re-run init.el only — bootstrap, the (require …) lines (which pull in any
NEW module), personal.el, custom.el, cursor resync.  Already-loaded modules are
NOT re-evaluated; use `my/reload-this-file' or `my/reload-all' for those."
  (interactive)
  (load-file user-init-file)
  (message "Reloaded init.el"))

(defun my/reload-all ()
  "Reload EVERYTHING — every file in modules/, then init.el.  The big hammer:
guarantees any change anywhere is picked up."
  (interactive)
  (dolist (file (directory-files
                 (expand-file-name "modules" user-emacs-directory) t "\\.el\\'"))
    (condition-case err
        (load file nil 'nomessage)
      (error (message "Reload: %s — %s" (file-name-nondirectory file)
                      (error-message-string err)))))
  (load-file user-init-file)
  (message "Reloaded all modules + init.el"))

(provide 'editor)
;;; editor.el ends here
