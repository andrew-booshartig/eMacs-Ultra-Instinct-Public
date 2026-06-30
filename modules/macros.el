;;; macros.el --- Keyboard macro recording with a mode-line indicator  -*- lexical-binding: t; -*-
;;; Commentary:
;; F2 toggles recording (with a red [REC] badge in the mode line), F3 replays the
;; last macro and honours a numeric POWER-mode count (e.g. 10 F3). Keys are bound
;; in ultra-keybindings.el.
;;; Code:

(setq-default my/macro-active nil)
(defvar my/macro--saved-command-error-function nil
  "Previous `command-error-function' restored after macro recording stops.")

;; Mode line: show a red [REC] badge while a macro is being recorded.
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
        (setq command-error-function my/macro--saved-command-error-function
              my/macro--saved-command-error-function nil)
        (setq my/macro-active nil)
        (force-mode-line-update)
        (message "Macro recording STOPPED."))
    (progn
      (setq my/macro--saved-command-error-function command-error-function)
      (setq command-error-function (lambda (_data _context _caller) nil))
      (start-kbd-macro nil)
      (setq my/macro-active t)
      (force-mode-line-update)
      (message "Macro recording STARTED..."))))

(defun my/execute-last-macro-with-count ()
  "Execute last macro, respecting numeric prefix count."
  (interactive)
  (let ((count (or current-prefix-arg 1)))
    (execute-kbd-macro last-kbd-macro count)))

(provide 'macros)
;;; macros.el ends here
