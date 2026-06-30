;;; init.el --- Andrew's Emacs configuration  -*- lexical-binding: t; -*-
;;; Commentary:
;; A thin loader.  All real configuration lives in modules/ — each file owns one
;; concern and ends with (provide 'name).  This file only: boots the package
;; system, puts modules/ on the load-path, then requires the modules in order.
;;
;;   ui            theme, frame chrome, scrolling, line numbers, minimap
;;   editor        editing defaults (pairs, selection, recentf, hot-reload)
;;   fonts         persistent global font scaling (s-= / s-- / s-0)
;;   completion    yasnippet, company, vertico/consult, which-key
;;   git           magit
;;   macros        F2/F3 keyboard-macro recording + REC indicator
;;   vterm-runner  run the current file in a vterm drawer
;;   sidebar       treemacs file explorer + icons (F4)
;;   python-settings / help-menu / notes / dashboard   feature modules
;;   ultra-instinct  the two-mode (yin/yang) editing engine — replaces evil,
;;                   and itself loads yin-edit-mode / yang-power-mode /
;;                   ultra-keybindings
;;
;; Startup-perf + pre-frame tuning lives in early-init.el.  Machine-local
;; overrides live in personal.el (gitignored).  Custom's output lives in
;; custom.el.  See README.md for the full keymap and design notes.
;;; Code:

;; ────────────────────────────────────────
;; BOOTSTRAP — package system + load-path
;; ────────────────────────────────────────

(require 'package)
;; Installed packages live in elpa/ (gitignored), fetched from MELPA on first run.
(setq package-user-dir (expand-file-name "elpa" user-emacs-directory))
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)
(unless package-archive-contents
  (condition-case err
      (package-refresh-contents)
    (error
     (message "Package archive refresh failed: %s" (error-message-string err)))))

;; use-package is built into Emacs 29+. Auto-install everything from MELPA.
(require 'use-package)
(setq use-package-always-ensure t)

;; Every module lives here.
(add-to-list 'load-path (expand-file-name "modules" user-emacs-directory))

;; ────────────────────────────────────────
;; MODULES — load order matters
;; ────────────────────────────────────────

(require 'ui)             ; theme + frame chrome first, so faces are right early
(require 'editor)         ; editing defaults
(require 'fonts)          ; global font scaling
(require 'completion)     ; snippets, company, minibuffer, which-key
(require 'templates)      ; tempel structural-snippet bank (SPC i)
(require 'git)            ; magit
(require 'macros)         ; F2/F3 macro recording
(require 'vterm-runner)   ; run-current-file drawer
(require 'sidebar)        ; treemacs explorer + icons (before dashboard: F4)
(require 'python-settings)
(require 'help-menu)
(require 'notes)
(require 'dashboard)
(require 'ultra-instinct) ; two-mode engine — loads its own movement/visual/
                          ; editing/keybindings layers; binds every modal key
(require 'ex-commands)    ; vim/neovim `:' ex-command engine for POWER mode

;; ────────────────────────────────────────
;; PERSONAL / LOCAL OVERRIDES
;; ────────────────────────────────────────
;; Machine-specific settings (private workspaces, org dir, etc.) live in
;; personal.el, which is gitignored and never shared. See personal.el.example
;; for the template. Loaded last so it overrides any default above. Optional —
;; the config works fine without it (dashboard then shows only this folder).
(let ((personal (expand-file-name "personal.el" user-emacs-directory)))
  (when (file-exists-p personal)
    (load personal nil 'nomessage)))

;; Custom's auto-generated settings go to their own file, never this one.
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(when (file-exists-p custom-file)
  (load custom-file nil 'nomessage))

;; Re-apply the mode cursor color on every (re)load. `load-theme' resets the
;; cursor and ultra-instinct's own sync runs only on first `require' — so on
;; `SPC h r r' reloads the cursor would otherwise stay theme-default (gray)
;; until you toggle modes. This re-runs each load and fixes it.
(when (fboundp 'ultra--sync-cursor)
  (ultra--sync-cursor)
  (add-hook 'emacs-startup-hook #'ultra--sync-cursor))
