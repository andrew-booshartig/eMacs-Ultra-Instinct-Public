;;; completion.el --- Completion, snippets, minibuffer  -*- lexical-binding: t; -*-
;;; Commentary:
;; The completion stack:
;;   in-buffer   yasnippet (personal snippets) + company (snippets + keywords)
;;   minibuffer  vertico + consult + orderless + marginalia


;; ── which-key — live keybinding hints ──────────────────────
(use-package which-key :ensure nil :config (which-key-mode 1))

;; ── Yasnippet — personal snippets only ─────────────────────
(use-package yasnippet)
(setq yas-snippet-dirs '("~/.config/emacs/snippets"))
(yas-global-mode 1)
(defun my/yas-clear-highlights-after-exit ()
  "Clear active highlights immediately after leaving a snippet."
  (deactivate-mark)
  (when (fboundp 'redisplay) (redisplay)))

(with-eval-after-load 'yasnippet
  ;; Fix visual glitch: clear active highlights immediately upon exiting a snippet
  (add-hook 'yas-after-exit-snippet-hook #'my/yas-clear-highlights-after-exit))


;; ── Company — the popup is YOUR SNIPPETS ONLY ──────────────

(use-package company)
(setq company-idle-delay 0.2
      company-minimum-prefix-length 1
      company-tooltip-align-annotations t
      company-backends '(company-yasnippet)         ; ← ONLY your snippets
      ;; Tooltip only — no inline preview here; the ghost is completion-preview's job.
      company-frontends '(company-pseudo-tooltip-frontend
                          company-echo-metadata-frontend)
      ;; Numbered candidates shown in the tooltip; the pick modifier is set with
      ;; `setopt' below (it has a :set that rebinds the keys — plain setq is ignored).
      company-show-quick-access t)
(global-company-mode 1)

;; RET expands the highlighted snippet. TAB never expands one — it falls through to
;; the normal TAB (snippet-field nav / indent), so a letter can't auto-expand a snippet.
(defun my/company-tab ()
  "In the snippet popup: drop it and run the normal TAB (snippets expand with RET)."
  (interactive)
  (company-abort)
  (my/smart-insert-tab))

(defun my/toggle-predictive-text ()
  "Toggle inline predictive text in the current buffer."
  (interactive)
  (if (bound-and-true-p completion-preview-mode)
      (progn
        (when (and (fboundp 'completion-preview-hide)
                   (bound-and-true-p completion-preview-active-mode))
          (completion-preview-hide))
        (completion-preview-mode -1)
        (message "Predictive text off"))
    (completion-preview-mode 1)
    (message "Predictive text on")))

(with-eval-after-load 'company
  ;; Pick numbered candidates with Cmd+1…Cmd+9 instead of Meta (problems.md #8).
  ;; `setopt' (not setq) so company's :set re-binds the quick-access keys.
  (setopt company-quick-access-modifier 'super)
  ;; Menu navigation on Command (Cmd+j / Cmd+k), not Control (problems.md #8).
  (define-key company-active-map (kbd "s-j")      #'company-select-next)
  (define-key company-active-map (kbd "s-k")      #'company-select-previous)
  (define-key company-active-map (kbd "C-j")      nil)   ; free up Control
  (define-key company-active-map (kbd "C-k")      nil)
  (define-key company-active-map (kbd "RET")      #'company-complete-selection)
  (define-key company-active-map (kbd "<return>") #'company-complete-selection)
  (define-key company-active-map (kbd "TAB")      #'my/company-tab)
  (define-key company-active-map (kbd "<tab>")    #'my/company-tab))

;; ── Ghost word-completion from THIS file (dabbrev) ─────────
;; A gray inline suggestion drawn only from words you've already typed in the
;; buffer (so you can't misspell a variable). RET accepts it; TAB stays
;; structural via `my/smart-insert-tab'.
(require 'dabbrev)
(setq completion-preview-minimum-symbol-length 2)

;; ☯ STRICT FILE LOCK: Force dabbrev to look ONLY at the current active buffer.
;; No background buffers, no open documentation, no system dictionary bleeding.
(setq dabbrev-check-other-buffers nil
      dabbrev-check-all-buffers nil
      dabbrev-search-around nil)

(defun my/dabbrev-capf ()
  "Like `dabbrev-capf', but initialize dabbrev's globals first.
Bare `dabbrev-capf' errors (`looking-at' on nil) until `dabbrev-expand' has run
once in the session, which silently kills the ghost — this guarantees it works."
  (dabbrev--reset-global-variables)
  (let* ((source-buffer (current-buffer))
         (source-name (buffer-name source-buffer))
         (res (let ((completion-styles '(basic)))
                (dabbrev-capf))))
    (when (consp res)
      (let ((table (nth 2 res)))
        (setf (nth 2 res)
              (lambda (string pred action)
                (when (buffer-live-p source-buffer)
                  (with-current-buffer source-buffer
                    (let ((completion-styles '(basic))
                          ;; Dabbrev normally adds the current file path as a
                          ;; fake search buffer. That leaks path words like the
                          ;; username into ghost suggestions.
                          (buffer-file-name nil)
                          (dabbrev-search-these-buffers-only (list source-name))
                          (dabbrev-check-other-buffers nil)
                          (dabbrev-check-all-buffers nil)
                          (dabbrev--check-other-buffers nil)
                          (dabbrev--check-all-buffers nil))
                      (funcall table string pred action)))))))
      res)))

(defun my/dabbrev-ghost-setup ()
  "Make completion-preview suggest only in-buffer words (dabbrev)."
  (add-hook 'completion-at-point-functions #'my/dabbrev-capf -50 t)
  (completion-preview-mode 1))

(add-hook 'prog-mode-hook #'my/dabbrev-ghost-setup)
(add-hook 'text-mode-hook #'my/dabbrev-ghost-setup)

(defun my/completion-preview-before-symbol-p ()
  "Non-nil when point is inside or before an existing symbol."
  (looking-at-p "\\(?:\\sw\\|\\s_\\)"))

(defun my/completion-preview-allowed-p (&rest _)
  "Non-nil when completion-preview may show its inline ghost."
  (and (not (bound-and-true-p company-candidates))
       ;; Ignore strings + comments: predictions are for code identifiers
       ;; (variables / objects), not prose inside a "string" or a # comment
       ;; (problems.md #7).
       (let ((ppss (syntax-ppss)))
         (not (or (nth 3 ppss) (nth 4 ppss))))
       ;; Middle-of-identifier edits are too noisy: if text like
       ;; `shiftAmount' is immediately ahead, don't keep previewing it.
       (not (my/completion-preview-before-symbol-p))))

(with-eval-after-load 'completion-preview
  ;; Never show the ghost while the snippet popup is active (no double UI).
  (advice-remove 'completion-preview--show #'my/completion-preview-allowed-p)
  (advice-add 'completion-preview--show :before-while #'my/completion-preview-allowed-p)
  ;; RET = "yes, put those characters in": accept the ghost when one is showing
  ;; (TAB stays a pure structure key). Only active while a preview is visible.
  (define-key completion-preview-active-mode-map (kbd "RET")      #'completion-preview-insert)
  (define-key completion-preview-active-mode-map (kbd "<return>") #'completion-preview-insert)
  (define-key completion-preview-active-mode-map (kbd "s-<return>") #'my/toggle-predictive-text)
  (define-key completion-preview-active-mode-map (kbd "TAB")      #'my/smart-insert-tab)
  (define-key completion-preview-active-mode-map (kbd "<tab>")    #'my/smart-insert-tab))
;; ── Vertico + Consult — vertical minibuffer UI ─────────────
(use-package vertico)
(vertico-mode 1)

(use-package consult)

(require 'project)

(defun my/project-root-or-default ()
  "Return the current project root, or `default-directory' outside a project."
  (if-let ((project (project-current nil)))
      (file-name-as-directory
       (if (fboundp 'project-root)
           (project-root project)
         (car (project-roots project))))
    default-directory))

(defun my/project-ripgrep ()
  "Search the current project with `consult-ripgrep'."
  (interactive)
  (consult-ripgrep (my/project-root-or-default)))

;; orderless: type search terms in ANY order (space-separated) and they all
;; match — much faster fuzzy finding in SPC b b, find-file, M-x, etc.
(use-package orderless
  :init
  (setq completion-styles '(orderless basic)
        completion-category-overrides '((file (styles partial-completion)))))

;; marginalia: rich annotations (docstrings, file info, modes) beside candidates.
(use-package marginalia
  :init (marginalia-mode 1))

(provide 'completion)
;;; completion.el ends here
