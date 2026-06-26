;; ========================================================================
;; ANDREW'S EMACS CONFIGURATION
;; ========================================================================

;; ─────────────────────────────────────────
;; SECTION 1: EARLY INIT — PERFORMANCE & ENVIRONMENT
;; ─────────────────────────────────────────

;; Garbage collection: raise threshold during startup, restore after
(setq gc-cons-threshold (* 50 1024 1024))
(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (* 8 1024 1024))))

;; Core behavior
(setq confirm-kill-emacs nil)           ; No exit confirmation prompt
(setq frame-inhibit-implied-resize t)
(setq org-directory "~/org/")

;; Line numbers
(setq display-line-numbers-type t)
(global-display-line-numbers-mode 1)

;; Recent files
(recentf-mode 1)
(setq recentf-max-saved-items 25)

;; ────────────────────────────────────────
;; SECTION 2: LOAD PATH DECLARATIONS
;; ────────────────────────────────────────

(require 'package)
;; Installed packages live in elpa/ (gitignored), fetched from MELPA on first run.
(setq package-user-dir (expand-file-name "elpa" user-emacs-directory))
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)
(unless package-archive-contents (package-refresh-contents))

;; use-package is built into Emacs 29+. Auto-install everything from MELPA.
(require 'use-package)
(setq use-package-always-ensure t)

;; Local feature modules (dashboard, fonts, notes, …) still load from here.
(add-to-list 'load-path (expand-file-name "modules" user-emacs-directory))

;; which-key: shows available keybindings as you type (built into Emacs 30).
(use-package which-key :ensure nil :config (which-key-mode 1))

;; Pulled in by feature modules — installed now, loaded on demand.
(use-package olivetti :defer t)
(use-package org-modern :defer t)

;; ────────────────────────────────────────
;; SECTION 3: EVIL MODE
;; ────────────────────────────────────────

;; These MUST be set before (require 'evil)
(setq evil-want-keybinding nil)
(setq evil-want-integration t)

(use-package evil)
(evil-mode 1)

;; Force Evil into Elisp buffers
(add-hook 'emacs-lisp-mode-hook #'evil-normalize-keymaps)
(evil-set-initial-state 'emacs-lisp-mode 'normal)

;; Cursor colors per state
(setq evil-emacs-state-cursor  '("red" box)
      evil-normal-state-cursor '("green" box)
      evil-insert-state-cursor '("orange" bar))

;; ────────────────────────────────────────
;; SECTION 4: THEME & VISUALS
;; ────────────────────────────────────────

;; tokyo-night isn't on MELPA — install it from GitHub via package-vc.
;; NOTE: package-vc registers it under the REPO name (tokyo-night-emacs), so the
;; guard must check that name — otherwise it re-installs and blocks startup with
;; an "Overwrite previous checkout?" prompt on every launch.
(unless (package-installed-p 'tokyo-night-emacs)
  (package-vc-install "https://github.com/bbatsov/tokyo-night-emacs"))
(use-package tokyo-night-theme :ensure nil)
(load-theme 'tokyo-night t)

;; Window dividers
(setq window-divider-default-places t
      window-divider-default-bottom-width 3
      window-divider-default-right-width 3)
(window-divider-mode 1)

;; Face overrides
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(mode-line ((t (:background "#14334A" :foreground "#A8B1D6" :box nil))))
 '(mode-line-inactive ((t (:background "#3E425C" :foreground "#A8B1D6" :box nil))))
 '(vertical-border ((t (:foreground "#8945AD" :background "#8945AD"))))
 '(window-divider ((t (:foreground "#0E5352" :background "#8945AD"))))
 '(window-divider-first-pixel ((t (:foreground "#8945AD"))))
 '(window-divider-last-pixel ((t (:foreground "#8945AD")))))

;; ────────────────────────────────────────
;; SECTION 5: SCROLLING & LINE WRAPPING
;; ────────────────────────────────────────

(pixel-scroll-precision-mode 1)

(setq-default truncate-lines nil)
(global-visual-line-mode 1)

(setq hscroll-margin 0
      hscroll-step 1
      auto-hscroll-mode nil
      pixel-scroll-precision-interpolate-page nil)

;; Silence trackpad side-scroll
(global-set-key [wheel-left]  #'ignore)
(global-set-key [wheel-right] #'ignore)

;; ────────────────────────────────────────
;; SECTION 6: NATIVE UTILITIES
;; ────────────────────────────────────────
(tool-bar-mode -1)
(context-menu-mode 1)
(electric-pair-mode 1)
(setq-default electric-pair-inhibit-adjacent-pairs t)

(setq shift-select-mode t)
(delete-selection-mode 1)

;; Evil respects native deletion in insert mode
(with-eval-after-load 'evil
  (put 'evil-self-insert 'delete-selection t)
  (put 'evil-delete-backward-char-and-join 'delete-selection 'supersede))

;; ────────────────────────────────────────
;; SECTION 7: FONTS & TYPOGRAPHY
;; ────────────────────────────────────────
;; s-= / s-- / s-0 are owned by fonts.el (persistent global scaling)
(require 'fonts)

;; ────────────────────────────────────────
;; SECTION 8: COMPLETION — YASNIPPET + COMPANY (MINIMAL)
;; ────────────────────────────────────────

;; Yasnippet: your personal snippets only
(use-package yasnippet)
(setq yas-snippet-dirs '("~/.config/emacs/snippets"))
(yas-global-mode 1)

;; Company: snippets + single-word suggestions only
(use-package company)
(setq company-idle-delay 0.2
      company-minimum-prefix-length 1
      company-tooltip-align-annotations t
      company-backends '(company-yasnippet company-keywords))
(global-company-mode 1)

(with-eval-after-load 'company
  (define-key company-active-map (kbd "C-j")     #'company-select-next)
  (define-key company-active-map (kbd "C-k")     #'company-select-previous)
  (define-key company-active-map (kbd "RET")     #'company-complete-selection)
  (define-key company-active-map (kbd "<return>") #'company-complete-selection)
  (define-key company-active-map (kbd "TAB")     nil)
  (define-key company-active-map (kbd "<tab>")   nil))

;; ────────────────────────────────────────
;; SECTION 9: MINIBUFFER — VERTICO + CONSULT
;; ────────────────────────────────────────

(use-package vertico)
(vertico-mode 1)

(use-package consult)

;; ────────────────────────────────────────
;; SECTION 9b: GIT — MAGIT
;; ────────────────────────────────────────
;; The visual Git UI: stage hunks, commit, push, branch, view logs — all
;; interactively. Loads on first use. SPC g g opens the status buffer.
(use-package magit
  :commands (magit-status magit-dispatch magit-blame magit-log-current))
(with-eval-after-load 'evil
  (define-key evil-normal-state-map (kbd "SPC g g") #'magit-status)
  (define-key evil-normal-state-map (kbd "SPC g l") #'magit-log-current)
  (define-key evil-normal-state-map (kbd "SPC g b") #'magit-blame))

;; ────────────────────────────────────────
;; SECTION 10: YASNIPPET TAB ROUTER (INSERT MODE)
;; ────────────────────────────────────────

(defun my/smart-insert-tab ()
  "Jump snippet fields, expand snippets, or indent."
  (interactive)
  (cond
   ((yas-active-snippets) (yas-next-field))
   (t (unless (yas-expand)
        (if (derived-mode-p 'python-mode 'python-ts-mode)
            (insert "    ")
          (tab-to-tab-stop))))))

(with-eval-after-load 'evil
  (define-key evil-insert-state-map (kbd "TAB")   #'my/smart-insert-tab)
  (define-key evil-insert-state-map (kbd "<tab>") #'my/smart-insert-tab))

;; ────────────────────────────────────────
;; SECTION 11: INSERT MODE ARROW KEY SELECTION MATRIX
;; ────────────────────────────────────────

(with-eval-after-load 'evil

  ;; Level 1: Character movement & selection
  (defun my/insert-select-right () (interactive) (unless (region-active-p) (set-mark (point))) (forward-char 1))
  (defun my/insert-select-left  () (interactive) (unless (region-active-p) (set-mark (point))) (backward-char 1))
  (defun my/insert-select-up    () (interactive) (unless (region-active-p) (set-mark (point))) (previous-line 1))
  (defun my/insert-select-down  () (interactive) (unless (region-active-p) (set-mark (point))) (next-line 1))

  (defun my/insert-clear-and-right ()
    "With a selection active, collapse to its END (deselect, cursor at the
right edge). Otherwise move right one char."
    (interactive)
    (if (region-active-p)
        (let ((end (region-end))) (deactivate-mark) (goto-char end))
      (forward-char 1)))
  (defun my/insert-clear-and-left ()
    "With a selection active, collapse to its BEGINNING (deselect, cursor at
the left edge). Otherwise move left one char."
    (interactive)
    (if (region-active-p)
        (let ((beg (region-beginning))) (deactivate-mark) (goto-char beg))
      (backward-char 1)))
  (defun my/insert-clear-and-up    () (interactive) (deactivate-mark) (previous-line 1))
  (defun my/insert-clear-and-down  () (interactive) (deactivate-mark) (next-line 1))

  ;; Level 2: Word movement & selection (Option/Meta key)
  (defun my/insert-jump-word-right    () (interactive) (deactivate-mark) (forward-word 1))
  (defun my/insert-jump-word-left     () (interactive) (deactivate-mark) (backward-word 1))
  (defun my/insert-select-opt-right   () (interactive) (unless (region-active-p) (set-mark (point))) (forward-word 1))
  (defun my/insert-select-opt-left    () (interactive) (unless (region-active-p) (set-mark (point))) (backward-word 1))

  ;; Level 3: Structural expression movement & selection (Control key)
  (defun my/insert-jump-sexp-right    () (interactive) (deactivate-mark) (forward-sexp 1))
  (defun my/insert-jump-sexp-left     () (interactive) (deactivate-mark) (backward-sexp 1))
  (defun my/insert-select-ctrl-right  () (interactive) (unless (region-active-p) (set-mark (point))) (forward-sexp 1))
  (defun my/insert-select-ctrl-left   () (interactive) (unless (region-active-p) (set-mark (point))) (backward-sexp 1))

  ;; Level 4: Line-bound movement & selection (Command/Super key)
  (defun my/insert-select-cmd-right () (interactive) (unless (region-active-p) (set-mark (point))) (move-end-of-line 1))
  (defun my/insert-select-cmd-left  () (interactive) (unless (region-active-p) (set-mark (point))) (move-beginning-of-line 1))

  ;; --- Bindings ---
  ;; Level 1
  (define-key evil-insert-state-map (kbd "S-<right>") #'my/insert-select-right)
  (define-key evil-insert-state-map (kbd "S-<left>")  #'my/insert-select-left)
  (define-key evil-insert-state-map (kbd "S-<up>")    #'my/insert-select-up)
  (define-key evil-insert-state-map (kbd "S-<down>")  #'my/insert-select-down)
  (define-key evil-insert-state-map (kbd "<right>")   #'my/insert-clear-and-right)
  (define-key evil-insert-state-map (kbd "<left>")    #'my/insert-clear-and-left)
  (define-key evil-insert-state-map (kbd "<up>")      #'my/insert-clear-and-up)
  (define-key evil-insert-state-map (kbd "<down>")    #'my/insert-clear-and-down)

  ;; Level 2
  (define-key evil-insert-state-map (kbd "M-<right>")   #'my/insert-jump-word-right)
  (define-key evil-insert-state-map (kbd "M-<left>")    #'my/insert-jump-word-left)
  (define-key evil-insert-state-map (kbd "M-S-<right>") #'my/insert-select-opt-right)
  (define-key evil-insert-state-map (kbd "M-S-<left>")  #'my/insert-select-opt-left)

  ;; Level 3 — block (sexp) jump/select stays on C-<arrow> in INSERT mode.
  ;; (In normal mode, C-<arrow> hops windows instead — see Section 13.)
  (define-key evil-insert-state-map (kbd "C-<right>")   #'my/insert-jump-sexp-right)
  (define-key evil-insert-state-map (kbd "C-<left>")    #'my/insert-jump-sexp-left)
  (define-key evil-insert-state-map (kbd "C-S-<right>") #'my/insert-select-ctrl-right)
  (define-key evil-insert-state-map (kbd "C-S-<left>")  #'my/insert-select-ctrl-left)

  ;; Level 4
  (define-key evil-insert-state-map (kbd "s-S-<right>") #'my/insert-select-cmd-right)
  (define-key evil-insert-state-map (kbd "s-S-<left>")  #'my/insert-select-cmd-left))

;; ────────────────────────────────────────
;; SECTION 12: LINE DRAGGING (drag-stuff)
;; ────────────────────────────────────────

(use-package drag-stuff)

(with-eval-after-load 'evil
  (define-key evil-insert-state-map (kbd "C-s-<up>")   #'drag-stuff-up)
  (define-key evil-insert-state-map (kbd "C-s-<down>") #'drag-stuff-down))

;; ────────────────────────────────────────
;; SECTION 13: LEADER KEYBINDINGS (SPC)
;; ────────────────────────────────────────

(with-eval-after-load 'evil

  ;; Window management
  (define-key evil-normal-state-map (kbd "SPC w v") #'split-window-right)
  (define-key evil-normal-state-map (kbd "SPC w s") #'split-window-below)
  (define-key evil-normal-state-map (kbd "SPC w w") #'other-window)

  ;; Buffer management
  (define-key evil-normal-state-map (kbd "SPC b d") #'kill-current-buffer)
  (define-key evil-normal-state-map (kbd "SPC b b") #'consult-buffer)

  ;; Config reload
  (define-key evil-normal-state-map (kbd "SPC h r r") #'my/reload-init-file)

  ;; Vterm runner
  (define-key evil-normal-state-map (kbd "SPC r r") #'my/run-regular)
  (define-key evil-normal-state-map (kbd "SPC r i") #'my/run-interactive)
  (define-key evil-normal-state-map (kbd "SPC o t") #'my/toggle-vterm-drawer))

;; Window focus via Ctrl+Arrow — global + normal + terminal, so you can hop
;; between treemacs, the terminal, and your buffers from anywhere.
(dolist (b '(("C-<left>" . windmove-left) ("C-<right>" . windmove-right)
             ("C-<up>" . windmove-up)     ("C-<down>" . windmove-down)))
  (global-set-key (kbd (car b)) (cdr b))
  (define-key evil-normal-state-map (kbd (car b)) (cdr b)))
(with-eval-after-load 'vterm
  (dolist (b '(("C-<left>" . windmove-left) ("C-<right>" . windmove-right)
               ("C-<up>" . windmove-up)     ("C-<down>" . windmove-down)))
    (define-key vterm-mode-map (kbd (car b)) (cdr b))))


;; ────────────────────────────────────────
;; 7. CUSTOM WORKSPACE EDITING UTILITIES (COMMENT MATRIX ENGINE)
;; ────────────────────────────────────────
(defun my/toggle-comment-matrix ()
  "Comment or uncomment lines with `comment-or-uncomment-region'.

Insert mode freezes the active selection and cursor across the toggle.
Otherwise toggles the current line in place.  Visual mode is left to
Evil's own default behavior — this command is not bound there."
  (interactive)
  (if (and (eq evil-state 'insert) (use-region-p))
      ;; INSERT MODE with a selection: toggle the spanned lines, then rebuild the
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

    ;; NORMAL MODE / no selection: toggle the current line in place.
    (save-excursion
      (comment-or-uncomment-region (line-beginning-position) (line-end-position)))))

;; Bind Cmd + / in insert state only, for now. With no normal or global binding,
;; nothing leaks into visual state (visual enables motion+normal, not insert), so
;; visual mode keeps its default behavior without needing an explicit shadow.
;; Normal- and visual-mode commenting will be added separately, spacemacs-style.
(with-eval-after-load 'evil
  (define-key evil-insert-state-map (kbd "s-/") #'my/toggle-comment-matrix))





; ────────────────────────────────────────
;; SECTION 14: VTERM RUNNER
;; ────────────────────────────────────────

(use-package vterm :defer t :commands (vterm))

(defun my/run-current-file-in-vterm (interactive-mode)
  "Save and execute the current buffer in a horizontal vterm split."
  (interactive "P")
  (let* ((file-path (buffer-file-name))
         (extension (file-name-extension file-path))
         (run-command (cond
                       ((and (string= extension "py") interactive-mode)
                        (format "python3 -i \"%s\"" file-path))
                       ((string= extension "py") (format "python3 \"%s\"" file-path))
                       ((string= extension "sh") (format "bash \"%s\"" file-path))
                       ((string= extension "js") (format "node \"%s\"" file-path))
                       (t (error "No runtime mapped for extension: %s" extension))))
         (vterm-buf (get-buffer "*vterm-runner*")))
    (save-buffer)
    (if (and vterm-buf (get-buffer-window vterm-buf))
        (select-window (get-buffer-window vterm-buf))
      (progn
        (split-window-below)
        (other-window 1)
        (if vterm-buf
            (switch-to-buffer vterm-buf)
          (setq vterm-buf (vterm "*vterm-runner*")))))
    (vterm-send-string "clear\n")
    (vterm-send-string (concat run-command "\n"))))

(defun my/toggle-vterm-drawer ()
  "Toggle the vterm runner pane on and off."
  (interactive)
  (let ((runner-win (get-buffer-window "*vterm-runner*")))
    (if runner-win
        (delete-window runner-win)
      (let ((vterm-buf (get-buffer "*vterm-runner*")))
        (split-window-below)
        (other-window 1)
        (if vterm-buf
            (switch-to-buffer vterm-buf)
          (vterm "*vterm-runner*"))))))

(defun my/run-regular      () (interactive) (my/run-current-file-in-vterm nil))
(defun my/run-interactive  () (interactive) (my/run-current-file-in-vterm t))

;; ────────────────────────────────────────
;; SECTION 15: MACRO RECORDING (F2/F3)
;; ────────────────────────────────────────

(setq-default my/macro-active nil)

(setq-default mode-line-format
              '("%e"
                mode-line-front-space
                (:eval (if my/macro-active
                           (propertize " [REC] "
                                       'face '(:background "#ff3333"
                                               :foreground "#ffffff"
                                               :bold t))
                         ""))
                mode-line-mule-info
                mode-line-client
                mode-line-modified
                mode-line-remote
                mode-line-frame-identification
                mode-line-buffer-identification
                "   "
                mode-line-position
                (vc-mode vc-mode)
                "  "
                mode-line-modes
                mode-line-misc-info
                mode-line-end-spaces))

(defun my/toggle-macro-recording ()
  "Start or stop macro recording with mode-line indicator."
  (interactive)
  (if defining-kbd-macro
      (progn
        (end-kbd-macro nil)
        (setq my/macro-active nil)
        (force-mode-line-update)
        (message "Macro recording STOPPED."))
    (progn
      (setq command-error-function (lambda (_data _context _caller) nil))
      (start-kbd-macro nil)
      (setq my/macro-active t)
      (force-mode-line-update)
      (message "Macro recording STARTED..."))))

(add-hook 'evil-macro-start-hook
          (lambda () (setq my/macro-active t) (force-mode-line-update)))
(add-hook 'evil-macro-end-hook
          (lambda ()
            (setq command-error-function #'command-error-default-function)
            (setq my/macro-active nil)
            (force-mode-line-update)))

(defun my/execute-last-macro-with-count ()
  "Execute last macro, respecting numeric prefix count."
  (interactive)
  (let ((count (or current-prefix-arg 1)))
    (execute-kbd-macro last-kbd-macro count)))

(define-key evil-normal-state-map [f2] #'my/toggle-macro-recording)
(define-key evil-visual-state-map [f2] #'my/toggle-macro-recording)
(define-key evil-insert-state-map [f2] #'my/toggle-macro-recording)
(define-key evil-normal-state-map [f3] #'my/execute-last-macro-with-count)
(define-key evil-visual-state-map [f3] #'my/execute-last-macro-with-count)
(define-key evil-insert-state-map [f3] #'my/execute-last-macro-with-count)

;; ────────────────────────────────────────
;; SECTION 16: CONFIG RELOAD
;; ────────────────────────────────────────

(defun my/reload-init-file ()
  "Reload init.el."
  (interactive)
  (load-file user-init-file)
  (message "Config reloaded."))

;; ────────────────────────────────────────
;; SECTION 17: TREEMACS SIDEBAR
;; ────────────────────────────────────────

(use-package treemacs)

(with-eval-after-load 'treemacs
  (setq treemacs-position          'right
        treemacs-width             30
        treemacs-show-hidden-files t
        treemacs-silent-filewatch  t
        treemacs-indentation       2)
  (treemacs-follow-mode -1)
  (setq treemacs-project-follow-mode nil)
  (treemacs-filewatch-mode t)

  ;; Mouse controls (treemacs defaults): down-click selects, double-click opens.
  ;; The old [mouse-1] -> treemacs-single-click-action was a void function and rang
  ;; the bell on every click — clear it explicitly and use the real handlers.
  (require 'treemacs-mouse-interface)
  (define-key treemacs-mode-map [mouse-1]        nil)
  (define-key treemacs-mode-map [down-mouse-1]   #'treemacs-leftclick-action)
  (define-key treemacs-mode-map [double-mouse-1] #'treemacs-doubleclick-action)
  (define-key treemacs-mode-map [mouse-3]        #'treemacs-rightclick-menu))

;; Evil ignores Treemacs so single-key navigation works
(with-eval-after-load 'evil
  (evil-set-initial-state 'treemacs-mode 'emacs))

;; F4: toggle sidebar
(defun my/toggle-fixed-sidebar ()
  "Toggle Treemacs sidebar."
  (interactive)
  (require 'treemacs)
  (let ((sidebar-window (treemacs-get-local-window)))
    (if sidebar-window
        (delete-window sidebar-window)
      (progn
        (treemacs)
        (treemacs-select-window)))))

(with-eval-after-load 'evil
  (define-key evil-normal-state-map (kbd "<f4>") #'my/toggle-fixed-sidebar))

;; ────────────────────────────────────────
;; SECTION 18: MODULAR REQUIRES
;; ────────────────────────────────────────

(require 'python-settings)
(require 'help-menu)
(require 'notes)
(require 'dashboard)

;; ────────────────────────────────────────
;; SECTION 19: PERSONAL / LOCAL OVERRIDES
;; ────────────────────────────────────────
;; Machine-specific settings (private workspaces, org dir, etc.) live in
;; personal.el, which is gitignored and never shared. See personal.el.example
;; for the template. Loaded last so it overrides any default above. Optional —
;; the config works fine without it (dashboard then shows only this folder).
(let ((personal (expand-file-name "personal.el" user-emacs-directory)))
  (when (file-exists-p personal)
    (load personal nil 'nomessage)))
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(package-selected-packages nil)
 '(package-vc-selected-packages
   '((tokyo-night-emacs :vc-backend Git :url
			"https://github.com/bbatsov/tokyo-night-emacs"))))
