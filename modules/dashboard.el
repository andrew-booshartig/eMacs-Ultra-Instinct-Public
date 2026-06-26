;;; dashboard.el --- Andrew's startup homescreen  -*- lexical-binding: t; -*-
;; ========================================================================
;; ANDREW'S STARTUP DASHBOARD (HAND-ROLLED HOMESCREEN)
;; ========================================================================
;; A custom splash buffer shown at startup. No external package.
;; One left-aligned column, centered as a block: every row shares a left edge.
;; Banner shows assets/shenron-banner.png if present, else a text fallback.

;; ── Configuration ──────────────────────────────────────────
(defvar my/dashboard-banner-image
  (expand-file-name "assets/shenron-banner.png" user-emacs-directory)
  "Path to the banner image. Falls back to text if it does not exist.")

(defvar my/dashboard-projects
  (list (expand-file-name "~/.config/emacs"))
  "Directories listed under the Projects section. Each entry is a path string.")

(defvar my/dashboard-recent-count 6
  "How many recent files to show.")

(defvar my/dashboard-max-width 52
  "Maximum display width of a content line before truncation.")

(defconst my/dashboard-quick-keys
  '(("Switch buffer"   . "SPC b b")
    ("Run file"        . "SPC r r")
    ("Terminal drawer" . "SPC o t")
    ("Toggle sidebar"  . "F4")
    ("Toggle comment"  . "s-/")
    ("Reload config"   . "SPC h r r"))
  "Rows for the Quick Keys section: (DESCRIPTION . KEY).")

;; ── Faces (tokyo-night palette, theme-independent) ─────────
(defface my/dashboard-banner  '((t :foreground "#bb9af7" :weight bold)) "Banner.")
(defface my/dashboard-heading '((t :foreground "#7aa2f7")) "Section label.")
(defface my/dashboard-item    '((t :foreground "#c0caf5")) "List item / button.")
(defface my/dashboard-key     '((t :foreground "#9ece6a")) "Key binding.")
(defface my/dashboard-desc    '((t :foreground "#565f89")) "Muted text.")

;; ── Layout state ───────────────────────────────────────────
(defvar my/dashboard--left 0
  "Left margin (columns) shared by every content row; centers the block.")

(defun my/dashboard--truncate (s)
  "Truncate S to `my/dashboard-max-width', keeping the tail behind an ellipsis."
  (if (> (string-width s) my/dashboard-max-width)
      (concat "…" (substring s (- (length s) (- my/dashboard-max-width 1))))
    s))

(defun my/dashboard--qk-widths ()
  "Return (MAX-LABEL . MAX-KEY) display widths across the quick-keys rows."
  (cons (apply #'max (mapcar (lambda (r) (string-width (car r))) my/dashboard-quick-keys))
        (apply #'max (mapcar (lambda (r) (string-width (cdr r))) my/dashboard-quick-keys))))

(defun my/dashboard--block-width ()
  "Width of the widest content row, so the column can be centered."
  (let* ((qk   (my/dashboard--qk-widths))
         (qkw  (+ (car qk) 2 (cdr qk)))
         (files (when (bound-and-true-p recentf-list)
                  (mapcar (lambda (f) (string-width (my/dashboard--truncate (abbreviate-file-name f))))
                          (seq-take recentf-list my/dashboard-recent-count))))
         (dirs  (mapcar (lambda (p) (string-width (my/dashboard--truncate (abbreviate-file-name p))))
                        my/dashboard-projects))
         (fixed (mapcar #'string-width
                        '("RECENT FILES" "PROJECTS" "QUICK KEYS" "ORG & SCRATCH"
                          "Open agenda" "Org directory" "Scratch buffer"))))
    (apply #'max qkw (append files dirs fixed))))

;; ── Insert helpers (all share the left margin) ─────────────
(defun my/dashboard--pad () (make-string my/dashboard--left ?\s))

(defun my/dashboard--center (s)
  "Insert string S centered on its own display width (for banner/footer)."
  (insert (make-string (max 0 (/ (- (frame-width) (string-width s)) 2)) ?\s) s "\n"))

(defun my/dashboard--heading (text)
  "Insert an uppercase muted section label TEXT at the block's left edge."
  (insert "\n" (my/dashboard--pad)
          (propertize (upcase text) 'face 'my/dashboard-heading) "\n"))

(defun my/dashboard--button (label action help)
  "Insert a clickable LABEL at the left edge, running ACTION, with HELP echo."
  (let ((label (my/dashboard--truncate label)))
    (insert (my/dashboard--pad))
    (insert-text-button label
                        'action action
                        'follow-link t
                        'face 'my/dashboard-item
                        'mouse-face 'highlight
                        'help-echo help)
    (insert "\n")))

;; ── Banner ─────────────────────────────────────────────────
(defun my/dashboard--insert-banner ()
  (insert "\n")
  (if (and (display-graphic-p)
           (image-type-available-p 'png)
           (file-exists-p my/dashboard-banner-image))
      (let* ((fw     (frame-pixel-width))
             (target (min 900 (round (* 0.6 fw))))
             (img    (create-image my/dashboard-banner-image 'png nil :width target))
             (pad    (max 0 (/ (- fw target) 2))))
        (insert (propertize " " 'display `(space :width (,pad))))
        (insert-image img)
        (insert "\n"))
    (my/dashboard--center (propertize "λ  A N D R E W ' S   E M A C S  λ"
                                      'face 'my/dashboard-banner)))
  (insert "\n")
  (my/dashboard--center (propertize "tokyo-night · evil · vertico · yasnippet"
                                    'face 'my/dashboard-desc))
  (insert "\n"))

;; ── Sections ───────────────────────────────────────────────
(defun my/dashboard--section-recent ()
  (my/dashboard--heading "Recent Files")
  (if (bound-and-true-p recentf-list)
      (dolist (f (seq-take recentf-list my/dashboard-recent-count))
        (my/dashboard--button (abbreviate-file-name f)
                              (lambda (_) (find-file f))
                              (format "Open %s" f)))
    (insert (my/dashboard--pad)
            (propertize "(no recent files yet)" 'face 'my/dashboard-desc) "\n")))

(defun my/dashboard--section-projects ()
  (my/dashboard--heading "Projects")
  (if my/dashboard-projects
      (dolist (p my/dashboard-projects)
        (my/dashboard--button (abbreviate-file-name p)
                              (lambda (_) (dired p))
                              (format "Open %s" p)))
    (insert (my/dashboard--pad)
            (propertize "(none configured)" 'face 'my/dashboard-desc) "\n")))

(defun my/dashboard--section-quick-keys ()
  "Insert the quick-keys cheatsheet.  Keys align to one column two cells past
the longest description, via a display `space' so the column is exact no matter
the font.  The column is recomputed from the entries, so it stays aligned when
rows are added or removed."
  (my/dashboard--heading "Quick Keys")
  (let ((keycol (+ my/dashboard--left (car (my/dashboard--qk-widths)) 2)))
    (dolist (r my/dashboard-quick-keys)
      (insert (my/dashboard--pad)
              (propertize (car r) 'face 'my/dashboard-item)
              (propertize " " 'display `(space :align-to ,keycol))
              (propertize (cdr r) 'face 'my/dashboard-key)
              "\n"))))

(defun my/dashboard--section-agenda ()
  (my/dashboard--heading "Org & Scratch")
  (my/dashboard--button "Open agenda"
                        (lambda (_) (org-agenda nil "a"))
                        "Open the org agenda")
  (when (and (boundp 'org-directory) org-directory (file-directory-p org-directory))
    (my/dashboard--button "Org directory"
                          (lambda (_) (dired org-directory))
                          "Open org-directory in dired"))
  (my/dashboard--button "Scratch buffer"
                        (lambda (_) (switch-to-buffer "*scratch*"))
                        "Jump to *scratch*"))

(defun my/dashboard--footer ()
  (insert "\n")
  (my/dashboard--center
   (propertize "j/k move · RET open · g refresh · q quit" 'face 'my/dashboard-desc)))

;; ── Navigation ─────────────────────────────────────────────
(defun my/dashboard-next () "Move to next button." (interactive) (forward-button 1 t nil t))
(defun my/dashboard-prev () "Move to previous button." (interactive) (backward-button 1 t nil t))

(defvar my/dashboard-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "g")         #'my/dashboard-open)
    (define-key map (kbd "q")         #'quit-window)
    (define-key map (kbd "j")         #'my/dashboard-next)
    (define-key map (kbd "k")         #'my/dashboard-prev)
    (define-key map (kbd "n")         #'my/dashboard-next)
    (define-key map (kbd "p")         #'my/dashboard-prev)
    (define-key map (kbd "TAB")       #'my/dashboard-next)
    (define-key map (kbd "<backtab>") #'my/dashboard-prev)
    (define-key map (kbd "RET")       #'push-button)
    (define-key map (kbd "<f4>")      #'my/toggle-fixed-sidebar)
    ;; Window focus with C-<arrow> works here too, despite Emacs state — so you
    ;; can C-<right> straight from the dashboard into the F4 file explorer.
    (define-key map (kbd "C-<left>")  #'windmove-left)
    (define-key map (kbd "C-<right>") #'windmove-right)
    (define-key map (kbd "C-<up>")    #'windmove-up)
    (define-key map (kbd "C-<down>")  #'windmove-down)
    map)
  "Keymap for `my/dashboard-mode'.")

(define-derived-mode my/dashboard-mode special-mode "Dashboard"
  "Major mode for Andrew's startup dashboard."
  (setq-local cursor-type nil)
  (setq-local truncate-lines t)
  (setq-local mode-line-format nil)
  (buffer-disable-undo))

;; ── Build / open ───────────────────────────────────────────
(defun my/dashboard-buffer ()
  "Build and return the *dashboard* buffer."
  (let ((buf (get-buffer-create "*dashboard*")))
    (with-current-buffer buf
      (my/dashboard-mode)
      ;; Kill line numbers last, so global-display-line-numbers-mode can't re-add them.
      (setq-local display-line-numbers nil)
      ;; Center the whole block: one shared left margin for every row.
      (setq my/dashboard--left (max 0 (/ (- (frame-width) (my/dashboard--block-width)) 2)))
      (let ((inhibit-read-only t))
        (erase-buffer)
        (my/dashboard--insert-banner)
        (my/dashboard--section-recent)
        (my/dashboard--section-projects)
        (my/dashboard--section-quick-keys)
        (my/dashboard--section-agenda)
        (my/dashboard--footer)
        ;; Vertical centering: pad the top so the block sits mid-frame.
        (let* ((content (count-lines (point-min) (point-max)))
               (top (max 0 (/ (- (frame-height) content 4) 2))))
          (goto-char (point-min))
          (insert (make-string top ?\n)))
        (goto-char (point-min))
        (forward-button 1 t nil t)))
    buf))

(defun my/dashboard-open ()
  "Open the dashboard in the current window."
  (interactive)
  (switch-to-buffer (my/dashboard-buffer)))

;; ── Wiring ─────────────────────────────────────────────────
;; Show at startup; reopen with SPC b h (home) or SPC d.
;; Emacs state so single keys navigate the dashboard itself.
(setq initial-buffer-choice #'my/dashboard-buffer)

(with-eval-after-load 'evil
  (evil-set-initial-state 'my/dashboard-mode 'emacs)
  (define-key evil-normal-state-map (kbd "SPC b h") #'my/dashboard-open)
  (define-key evil-normal-state-map (kbd "SPC d")   #'my/dashboard-open))

(provide 'dashboard)
