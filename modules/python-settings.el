;;; python-settings.el --- Python workspace tweaks  -*- lexical-binding: t; -*-
;;; Commentary:
;; Strict 4-space indentation plus small Python conveniences — POWER `g l' / `g d'
;; generate list/dict scaffolding.
;;; Code:

(defun my/python-disable-tabs ()
  "Use spaces for indentation in Python buffers."
  (setq indent-tabs-mode nil))

(defun my/python-clean-trailing-whitespace ()
  "Strip trailing whitespace from lines that have CONTENT, but never from
whitespace-only lines.  An in-progress indent — an empty, indented line you just
opened with RET — is therefore never swallowed by an idle/auto save, no matter
where the cursor is.  (Idle auto-save goes global the moment any Org buffer turns
on `auto-save-visited-mode', so this has to be cursor-independent.)"
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (while (re-search-forward "[^ \t\n]\\([ \t]+\\)$" nil t)
        (delete-region (match-beginning 1) (match-end 1))))))

(defun my/python-delete-trailing-whitespace-on-save ()
  "Install the content-only trailing-whitespace cleaner on save (buffer-local)."
  (add-hook 'before-save-hook #'my/python-clean-trailing-whitespace nil t))

(with-eval-after-load 'python
  ;; 1. GLOBAL FALLBACKS
  (setq-default python-indent-offset 4
                tab-width 4
                indent-tabs-mode nil
                backward-delete-char-untabify-method 'hungry)

  ;; 2. PREVENT FLOATING GHOST INTERPRETERS
  (setq python-shell-interpreter-interactive-arg "-i"
        python-shell-completion-native-enable nil)
  (setq-default fill-column 79)

  ;; 3. THE HARDENED BUFFER HOOK
  (add-hook 'python-mode-hook
            (lambda ()
              ;; Kill the engine's habit of guessing indentation on syntax errors
              (setq-local python-indent-guess-indent-offset nil)
              
              ;; Explicitly lock down buffer-local spacing values
              (setq-local python-indent-offset 4)
              (setq-local tab-width 4)
              (setq-local indent-tabs-mode nil)
              
              ;; Bind your existing utility functions cleanly
              (my/python-disable-tabs)
              (my/python-delete-trailing-whitespace-on-save)
              (display-fill-column-indicator-mode))))

  
  ;; 4. VISUAL RULER FOR PEP8 COMPLIANCE
  (add-hook 'python-mode-hook #'display-fill-column-indicator-mode)
  (setq-default fill-column 79)

;; ========================================================================
;; NATIVE VIM LIST GENERATOR LOGIC CORE
;; ========================================================================
(defun my/generate-python-list (count)
  "Deploy a comma list using a Vim numeric prefix and single-char wrapper selection."
  (interactive "P")
  (let* ((final-count (if count (prefix-numeric-value count) 2))
         (char (read-string "Wrapper character?  \" ' or ENTER for none): "))
         (items '())
         (snippet-string ""))

    (dotimes (i final-count)
      (let ((placeholder (format "${%d:item%d}" (1+ i) (1+ i))))
        (setq items (cons (cond ((string= char "\"") (format "\"%s\"" placeholder))
                                ((string= char "'")  (format "'%s'"   placeholder))
                                ((string= char "[")  (format "[%s]"   placeholder))
                                ((string= char "(")  (format "(%s)"   placeholder))
                                (t                   placeholder))
                          items))))

    (setq snippet-string (mapconcat 'identity (reverse items) ", "))
    (setq snippet-string (concat snippet-string "$0"))

    (when (memq (char-after) '(?\[ ?\( ?\{))
      (forward-char 1))

    (yas-expand-snippet snippet-string)
    (when (fboundp 'ultra-power-mode) (ultra-power-mode -1))))  ; drop to EDIT to fill fields

;; ========================================================================
;; NATIVE VIM PYTHON DICTIONARY GENERATOR LOGIC CORE
;; ========================================================================
(defun my/generate-python-dict (count)
  "Deploy a Python dictionary layout using a Vim numeric prefix and custom style menu."
  (interactive "P")
  (let* ((final-count (if count (prefix-numeric-value count) 2))
         (style (completing-read "Dictionary Value Style? "
                                 '("No quotes" "Quotes Left" "Quotes Right" "Both quotes")
                                 nil t nil nil "No quotes"))
         (items '())
         (snippet-string ""))

    (dotimes (i final-count)
      (let* ((tab-k (1+ (* i 2)))
             (tab-v (+ 2 (* i 2)))
             (k-placeholder (format "${%d:key%d}" tab-k (1+ i)))
             (v-placeholder (format "${%d:value%d}" tab-v (1+ i))))
        (setq items (cons (cond ((string= style "Both quotes")  (format "\"%s\": \"%s\"" k-placeholder v-placeholder))
                                ((string= style "Quotes Left")  (format "\"%s\": %s" k-placeholder v-placeholder))
                                ((string= style "Quotes Right") (format "%s: \"%s\"" k-placeholder v-placeholder))
                                (t                               (format "%s: %s" k-placeholder v-placeholder)))
                          items))))

    (setq snippet-string (concat "{\n"
                                 (mapconcat (lambda (x) (concat "    " x)) (reverse items) ",\n")
                                 "\n}$0"))

    (when (memq (char-after) '(?\[ ?\( ?\{))
      (forward-char 1))

    (yas-expand-snippet snippet-string)
    (when (fboundp 'ultra-power-mode) (ultra-power-mode -1))))  ; drop to EDIT to fill fields

;; ========================================================================
;; KEYBINDINGS  (g l / g d are bound in ultra-keybindings.el's POWER map)
;; ========================================================================
;; g l / g d (POWER mode) are bound in ultra-keybindings.el.

(provide 'python-settings)
