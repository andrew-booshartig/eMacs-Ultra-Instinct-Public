;;; sidebar.el --- Treemacs file sidebar + nerd-icons  -*- lexical-binding: t; -*-
;;; Commentary:
;; The right-hand Treemacs file explorer (toggle with F4), dressed in Doom-style
;; nerd-icons.  All icon-color tuning lives in the ICON COLORS section at the

;; ── Treemacs ─────────────
(use-package treemacs
  :ensure t
  :custom
  (treemacs-space-between-root-nodes nil))

(defun my/treemacs-disable-line-numbers ()
  "Disable line numbers in Treemacs buffers."
  (display-line-numbers-mode -1))

(add-hook 'treemacs-mode-hook #'my/treemacs-disable-line-numbers)

;; ── Icons (nerd-icons) ─────────
;; ONE-TIME SETUP: run  M-x nerd-icons-install-fonts , then restart Emacs.
;; Tofu boxes (□) instead of icons = the Nerd Font isn't installed yet.
;; To go back to plain text icons: comment out the treemacs-load-theme line.
(use-package nerd-icons)
(use-package treemacs-nerd-icons
  :after (treemacs nerd-icons)
  :config (treemacs-load-theme "nerd-icons"))

;; ── Treemacs behavior ─────────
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
  ;; The old [mouse-1] -> treemacs-single-click-action was a void function and
  ;; rang the bell on every click — clear it and use the real handlers.
  (require 'treemacs-mouse-interface)
  (define-key treemacs-mode-map [mouse-1]        nil)
  (define-key treemacs-mode-map [down-mouse-1]   #'treemacs-leftclick-action)
  (define-key treemacs-mode-map [double-mouse-1] #'treemacs-doubleclick-action)
  (define-key treemacs-mode-map [mouse-3]        #'treemacs-rightclick-menu))

;; Treemacs is read-only, so Ultra Instinct leaves it in its native keymap
;; automatically (no POWER mode, no EDIT-mode keys).

;; F4: toggle the sidebar.
;; The FIRST F4 of a session opens it fully collapsed with focus in the tree, so
;; you can arrow straight to a folder.  Every F4 after that is a plain show/hide
;; that preserves the session's expansion + selection (Treemacs keeps its buffer
;; alive between toggles).  The flag resets only on a full Emacs restart — and
;; survives `SPC h r' reloads, since `defvar' won't re-init an already-bound var.
(defvar my/sidebar-collapsed-once nil
  "Non-nil after the first sidebar open has collapsed all projects.")


(defun my/toggle-fixed-sidebar ()
  "Toggle the Treemacs sidebar and handle automatic cursor focus securely across dashboards."
  (interactive)
  (require 'treemacs)
  (let* ((sidebar-buf (treemacs-get-local-buffer))
         (sidebar-win (and sidebar-buf (get-buffer-window sidebar-buf))))
    (cond
     ;; State 1: Sidebar is open AND your cursor is already inside it -> Hide it completely
     ((eq (selected-window) sidebar-win)
      (delete-window sidebar-win))
     
     ;; State 2: Sidebar is closed OR it's open while you are coding -> Open/Focus it instantly
     (t
      (treemacs-select-window)
      (unless my/sidebar-collapsed-once
        (treemacs-collapse-all-projects)
        (goto-char (point-min))
        (setq my/sidebar-collapsed-once t))))))


;; ═══════════════════════════════════
;; ICON COLORS  ← change everything here
;; ═══════════════════════════════════
;; nerd-icons colors every icon through a small palette of named faces.
;; Edit a BASE color below and all icons of that hue update.  The light/dark/alt
;; shades inherit their base (see the cascade just under), so these 10 knobs
;; recolor the entire sidebar.  Defaults below are the tokyo-night palette.
;;
;;   tokyo-night reference:
;;     red #f7768e   orange #ff9e64   yellow #e0af68   green #9ece6a
;;     cyan #7dcfff  blue #7aa2f7     purple #bb9af7   pink #ff75a0
;;     maroon #cb7676  silver #9aa5ce
(custom-set-faces
 ;; ── STRUCTURE & DIAGNOSTICS (treemacs reuses these for sidebar state) ──

 ;; FOLDERS, the open/close arrows, and the generic/unknown file icon — plus the
 ;; project root (a darker shade of this). Also colors: TOML, Jupyter (.ipynb),
 ;; Kotlin, HTML, MATLAB, Lisp.
 '(nerd-icons-orange ((t (:foreground "#185A1F"))))   ; was tokyo-night orange #ff9e64

 ;; ERROR-state files (treemacs). Also: Haskell, Erlang, Svelte, Racket, Pug, sbt.
 '(nerd-icons-red    ((t (:foreground "#f7768e"))))   ; was tokyo-night red #f7768e

 ;; WARNING-state files (treemacs). Also: JSON, INI/.env/config, Crystal, AWK, QML.
 '(nerd-icons-yellow ((t (:foreground "#e0af68"))))   ; was tokyo-night yellow #e0af68

 ;; INFO-state files (treemacs), and the largest file group: C, Go, Ada, Elm,
 ;; Nix, PowerShell.
 '(nerd-icons-blue   ((t (:foreground "#7aa2f7"))))   ; was tokyo-night blue #7aa2f7

 ;; ── FILE-TYPE COLORS ──

 ;; Node, Nushell, Clojure, Fennel, CUDA, GIF, ledger.
 '(nerd-icons-green  ((t (:foreground "#9ece6a"))))   ; was tokyo-night green #9ece6a

 ;; Dockerfile, plain text (.txt), Groovy, fonts (.woff), ebuild.
 '(nerd-icons-cyan   ((t (:foreground "#7dcfff"))))   ; was tokyo-night cyan #7dcfff

 ;; Shell scripts (bash/sh), Java, Julia, C/C++ headers (.h/.hpp), Emacs Lisp (.el).
 '(nerd-icons-purple ((t (:foreground "#bb9af7"))))   ; was tokyo-night purple #bb9af7

 ;; SCSS stylesheets and AppleScript (.scpt).
 '(nerd-icons-pink   ((t (:foreground "#ff75a0"))))   ; was tokyo-night pink #ff75a0

 ;; Rust (.rs), CoffeeScript, and .log files.
 '(nerd-icons-maroon ((t (:foreground "#cb7676"))))   ; was tokyo-night maroon #cb7676

 ;; Config/meta files: .editorconfig, Gradle, SQL, Jinja2, DLL, .DS_Store.
 '(nerd-icons-silver ((t (:foreground "#9aa5ce")))))  ; was tokyo-night silver #9aa5ce

;; ── PER-LANGUAGE ICON HEX OVERRIDES ──
;; Force one language/file extension to a specific icon color without changing
;; every other icon that shares its default palette face.  Add or edit rows here:
;;
;;   ("extension" . "#HEX")
;;
;; Examples:
;;   ("py" . "#3776ab")   ; Python
;;   ("js" . "#f7df1e")   ; JavaScript
(defvar my/sidebar-language-icon-colors
  '(("py"    . "#3776ab")
    ("pyc"   . "#3776ab")
    ("ipynb" . "#f37626")
    ("js"    . "#f7df1e")
    ("jsx"   . "#61dafb")
    ("ts"    . "#3178c6")
    ("tsx"   . "#61dafb")
    ("html"  . "#e34f26")
    ("css"   . "#1572b6")
    ("el"    . "#7f5ab6")
    ("rs"    . "#dea584")
    ("go"    . "#00add8"))
  "Alist mapping file extensions to forced nerd-icons foreground hex colors.")

(defun my/sidebar--language-icon-face (extension hex)
  "Return a custom nerd-icons face for EXTENSION colored HEX."
  (let ((face (intern (format "my/sidebar-nerd-icon-%s" extension))))
    (unless (facep face)
      (make-face face))
    (set-face-attribute face nil :foreground hex)
    face))

(defun my/sidebar--plist-put (plist prop value)
  "Return PLIST with PROP set to VALUE."
  (let ((tail (memq prop plist)))
    (if tail
        (progn (setcar (cdr tail) value) plist)
      (append plist (list prop value)))))

(defun my/sidebar-apply-language-icon-colors ()
  "Apply `my/sidebar-language-icon-colors' to nerd-icons extension entries."
  (dolist (entry my/sidebar-language-icon-colors)
    (let* ((extension (car entry))
           (hex (cdr entry))
           (icon-entry (assoc extension nerd-icons-extension-icon-alist)))
      (when icon-entry
        (setcdr (cddr icon-entry)
                (my/sidebar--plist-put
                 (cdddr icon-entry)
                 :face
                 (my/sidebar--language-icon-face extension hex)))))))

;; Cascade: l*/d*/*-alt shades inherit their base color above, so you only ever
;; tweak the 10 bases.  (Add a name here if you introduce a new base color.)
(with-eval-after-load 'nerd-icons
  (dolist (base '("red" "orange" "yellow" "green" "cyan"
                  "blue" "purple" "pink" "maroon" "silver"))
    (dolist (variant (list (concat "l" base) (concat "d" base) (concat base "-alt")))
      (let ((vface (intern (concat "nerd-icons-" variant)))
            (bface (intern (concat "nerd-icons-" base))))
        (when (facep vface)
          (set-face-attribute vface nil :inherit bface :foreground 'unspecified)))))
  (my/sidebar-apply-language-icon-colors))

(provide 'sidebar)
;;; sidebar.el ends here
