;;; vterm-runner.el --- Run the current file in a vterm drawer  -*- lexical-binding: t; -*-
;;; Commentary:
;; A bottom vterm pane that runs the current buffer (Python/shell/JS). SPC r r
;; runs, SPC r i runs Python interactively, SPC o t toggles the persistent
;; drawer, and Cmd+t opens a disposable terminal.
;;; Code:

(use-package vterm :defer t :commands (vterm))

(defvar my/disposable-vterm-buffer nil
  "Most recent disposable vterm buffer opened by `my/toggle-disposable-vterm'.")

(defun my/vterm-enter-insert ()
  "Drop the current vterm out of POWER back to native terminal typing.
The drawer is reused across toggles; if it was left in POWER after Escape,
this makes it open ready to type again."
  (when (bound-and-true-p ultra-power-mode) (ultra-power-mode -1)))

(defun my/run-current-file-in-vterm (interactive-mode)
  "Save and execute the current buffer in a horizontal vterm split."
  (interactive "P")
  (let ((file-path (buffer-file-name)))
    (unless file-path
      (user-error "Save this buffer to a file before running it"))
    (let* ((extension (or (file-name-extension file-path) ""))
           (run-command (cond
                         ((and (string= extension "py") interactive-mode)
                          (format "python3 -i %s" (shell-quote-argument file-path)))
                         ((string= extension "py")
                          (format "python3 %s" (shell-quote-argument file-path)))
                         ((string= extension "sh")
                          (format "bash %s" (shell-quote-argument file-path)))
                         ((string= extension "js")
                          (format "node %s" (shell-quote-argument file-path)))
                         (t (user-error "No runtime mapped for extension: %s" extension))))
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
    (my/vterm-enter-insert)
    (vterm-send-string "clear\n")
    (vterm-send-string (concat run-command "\n")))))

(defun my/toggle-vterm-drawer ()
  "Toggle the persistent vterm runner pane on and off."
  (interactive)
  (let ((runner-win (get-buffer-window "*vterm-runner*"))
        (source-window (selected-window)))
    (if runner-win
        (delete-window runner-win)
      (let ((vterm-buf (get-buffer "*vterm-runner*")))
        (split-window-below)
        (other-window 1)
        (if vterm-buf
            (switch-to-buffer vterm-buf)
          (vterm "*vterm-runner*"))
        (my/vterm-enter-insert)
        (when (window-live-p source-window)
          (select-window source-window))))))

(defun my/vterm--close-windows (buffer)
  "Close every pane showing BUFFER: delete the pane when the frame has other
windows, else replace BUFFER in the sole window.  Checking the FRAME's window
count (not `one-window-p', which only looks at the selected window) is what stops
a killed terminal from leaving a duplicate split of the file behind."
  (dolist (win (get-buffer-window-list buffer nil t))
    (when (window-live-p win)
      (if (> (length (window-list (window-frame win) 'no-minibuf)) 1)
          (delete-window win)
        (set-window-buffer win (other-buffer buffer t))))))

(defun my/kill-vterm-window-and-buffer (buffer)
  "Kill vterm BUFFER and close its panes."
  (my/vterm--close-windows buffer)
  (when (buffer-live-p buffer)
    (let ((kill-buffer-query-functions
           (remq #'process-kill-buffer-query-function
                 kill-buffer-query-functions)))
      (kill-buffer buffer))))

(defun my/vterm-delete-windows-on-kill ()
  "Close vterm panes before Emacs replaces their buffer (so a plain kill-buffer
on a terminal removes just that one panel)."
  (my/vterm--close-windows (current-buffer)))

(defun my/vterm-install-window-kill-guard ()
  "Keep plain `kill-buffer' from leaving a replaced vterm pane behind."
  (add-hook 'kill-buffer-hook #'my/vterm-delete-windows-on-kill nil t))

(defun my/buffer-visible-window-p (buffer)
  "Return non-nil when BUFFER is visible in any live window."
  (catch 'found
    (dolist (win (window-list nil 'no-minibuf))
      (when (eq (window-buffer win) buffer)
        (throw 'found t)))))

(defun my/visible-vterm-buffer (name)
  "Return vterm buffer NAME when it is visible."
  (let ((buf (get-buffer name)))
    (and buf
         (my/buffer-visible-window-p buf)
         buf)))

(defun my/toggle-disposable-vterm ()
  "Toggle a disposable vterm pane.
If point is in any vterm, close that terminal.  Otherwise close a visible
disposable or runner terminal.  If no terminal is visible, open a fresh
disposable terminal."
  (interactive)
  (let* ((disposable (and (buffer-live-p my/disposable-vterm-buffer)
                          my/disposable-vterm-buffer))
         (target (cond
                  ((derived-mode-p 'vterm-mode) (current-buffer))
                  ((and disposable
                        (my/buffer-visible-window-p disposable))
                   disposable)
                  ((my/visible-vterm-buffer "*vterm-runner*")))))
    (if target
        (progn
          (when (eq target my/disposable-vterm-buffer)
            (setq my/disposable-vterm-buffer nil))
          (my/kill-vterm-window-and-buffer target))
      (progn
        (when disposable
          (my/kill-vterm-window-and-buffer disposable)
          (setq my/disposable-vterm-buffer nil))
        (split-window-below)
        (other-window 1)
        (setq my/disposable-vterm-buffer
              (vterm (generate-new-buffer-name "*vterm-disposable*")))
        (my/vterm-enter-insert)))))

(defun my/kill-current-buffer-or-vterm-window ()
  "Kill the current buffer, deleting a vterm pane instead of replacing it."
  (interactive)
  (let ((buf (current-buffer)))
    (if (derived-mode-p 'vterm-mode)
        (my/kill-vterm-window-and-buffer buf)
      (kill-current-buffer))))

(with-eval-after-load 'vterm
  (add-hook 'vterm-mode-hook #'my/vterm-install-window-kill-guard))

(defun my/run-regular     () (interactive) (my/run-current-file-in-vterm nil))
(defun my/run-interactive () (interactive) (my/run-current-file-in-vterm t))

(provide 'vterm-runner)
;;; vterm-runner.el ends here
