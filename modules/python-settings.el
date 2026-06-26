;; ========================================================================
;; ANDREW'S ISOLATED PYTHON WORKSPACE CONFIGURATION MODULE
;; ========================================================================

(with-eval-after-load 'python
  ;; 1. CORE INDENTATION LOCK (FORCES STRICT 4 SPACES ALWAYS)
  (setq-default python-indent-offset 4
                tab-width 4
                indent-tabs-mode nil
                backward-delete-char-untabify-method 'hungry)
  
  (setq-local python-indent-offset 4
              tab-width 4)
  
  ;; Force Emacs to translate raw tab key characters into real physical spaces
  (setq indent-tabs-mode nil)
  (add-hook 'python-mode-hook (lambda () (setq indent-tabs-mode nil)))

  ;; 2. PREVENT FLOATING GHOST INTERPRETERS
  (setq python-shell-interpreter-interactive-arg "-i"
        python-shell-completion-native-enable nil)

  ;; 3. AUTO-TRIM WHITE SPACE ON SAVE
  (add-hook 'python-mode-hook
            (lambda () (add-hook 'before-save-hook #'delete-trailing-whitespace nil t)))

  ;; 4. VISUAL RULER FOR PEP8 COMPLIANCE
  (add-hook 'python-mode-hook #'display-fill-column-indicator-mode)
  (setq-default fill-column 79))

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
    (evil-insert-state 1)))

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
    (evil-insert-state 1)))

;; ========================================================================
;; SAFE INITIALIZATION: LOCK EVIL MAPPINGS BEHIND BOOT HOOK
;; ========================================================================
(with-eval-after-load 'evil
  (evil-declare-change-repeat #'my/generate-python-list)
  (evil-declare-change-repeat #'my/generate-python-dict)

  ;; High-speed normal mode multiplier mappings using the clean 'g' prefix
  (define-key evil-normal-state-map (kbd "g l") #'my/generate-python-list)
  (define-key evil-normal-state-map (kbd "g d") #'my/generate-python-dict))

(provide 'python-settings)
