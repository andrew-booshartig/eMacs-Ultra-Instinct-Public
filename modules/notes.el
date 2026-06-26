;; -*- lexical-binding: t; -*-
;; ========================================================================
;; MODULE: NOTES — ORG-MODE WITH MODERN RENDERING & FOCUSED LAYOUT
;; ========================================================================

;; ────────────────────────────────────────────────────────────
;; SECTION 1: ORG-MODE CORE
;; ────────────────────────────────────────────────────────────

(require 'org)

(setq org-directory "~/org/"
      org-default-notes-file "~/org/inbox.org"
      org-startup-indented t        ; Clean indented view
      org-startup-folded 'showall   ; Open files fully expanded
      org-hide-leading-stars t      ; Hide extra * on headers
      org-hide-emphasis-markers t   ; Hide *bold* markers when cursor away
      org-pretty-entities t         ; Render LaTeX symbols inline
      org-ellipsis " ▾"             ; Folded section indicator
      org-return-follows-link t)    ; RET opens links

;; Auto-save org buffers when idle
(add-hook 'org-mode-hook #'auto-save-visited-mode)

;; ────────────────────────────────────────────────────────────
;; SECTION 2: ORG-MODERN (Live Rendering)
;; ────────────────────────────────────────────────────────────

(require 'org-modern)

(setq org-modern-star '("◉" "○" "◈" "◇" "✿")  ; Header level symbols
      org-modern-table t                          ; Clean table rendering
      org-modern-checkbox '((?X  . "✅")
                             (?-  . "⬜")
                             (?\s . "☐"))         ; Checkbox rendering
      org-modern-list '((?- . "•")
                         (?+ . "◦")
                         (?* . "▸"))

      org-modern-block-fringe nil
      org-modern-keyword t
      org-modern-timestamp t)

(add-hook 'org-mode-hook #'org-modern-mode)

;; ────────────────────────────────────────────────────────────
;; SECTION 3: OLIVETTI (Focused Writing Layout)
;; ────────────────────────────────────────────────────────────

(require 'olivetti)

(setq olivetti-body-width 88)   ; Comfortable reading column width

(add-hook 'org-mode-hook #'olivetti-mode)

;; ────────────────────────────────────────────────────────────
;; SECTION 4: ORG CAPTURE TEMPLATES
;; ────────────────────────────────────────────────────────────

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

;; ────────────────────────────────────────────────────────────
;; SECTION 5: KEYBINDINGS
;; ────────────────────────────────────────────────────────────

(with-eval-after-load 'evil

  ;; Global note access
  (define-key evil-normal-state-map (kbd "SPC o n") #'org-capture)
  (define-key evil-normal-state-map (kbd "SPC o a") #'org-agenda)
  (define-key evil-normal-state-map (kbd "SPC o i")
              (lambda () (interactive) (find-file "~/org/inbox.org")))

  ;; Org buffer controls
  (with-eval-after-load 'org
    (define-key org-mode-map (kbd "s-<return>") #'org-insert-heading-respect-content)
    (define-key org-mode-map (kbd "s-<up>")     #'org-move-subtree-up)
    (define-key org-mode-map (kbd "s-<down>")   #'org-move-subtree-down)
    (define-key org-mode-map (kbd "s-<right>")  #'org-demote-subtree)
    (define-key org-mode-map (kbd "s-<left>")   #'org-promote-subtree)))

   ;; Fix Bullet tabs
(add-hook 'org-mode-hook
          (lambda ()
            (define-key evil-insert-state-local-map (kbd "TAB") #'org-indent-item)
            (define-key evil-insert-state-local-map (kbd "<tab>") #'org-indent-item)
            (define-key evil-insert-state-local-map (kbd "S-<tab>") #'org-outdent-item)))

(provide 'notes)
