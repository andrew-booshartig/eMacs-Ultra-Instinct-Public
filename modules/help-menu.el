;;; help-menu.el --- Floating keybinding cheatsheet popup  -*- lexical-binding: t; -*-
;;; Commentary:
;; A toggleable floating reference card of shortcuts, bound globally to s-<f1>.
;;; Code:

(defun my/show-shortcuts-popup ()
  "Instantly toggle the isolated workspace shortcuts reference card on and off globally."
  (interactive)
  (let ((shortcuts-win nil))
    ;; Walk through every open window on the screen to see if any are showing the shortcuts buffer
    (walk-windows (lambda (w)
                    (when (string= (buffer-name (window-buffer w)) "*Workspace Shortcuts*")
                      (setq shortcuts-win w)))
                  nil t)
    (if shortcuts-win
        ;; TOGGLE OFF: If a shortcut window is visible anywhere on screen, close it instantly
        (delete-window shortcuts-win)
      
      ;; TOGGLE ON: If completely hidden, build a clean single buffer and open it
      (let ((buf (get-buffer-create "*Workspace Shortcuts*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert "=== ANDREW'S VANILLA WORKSPACE SHORTCUTS ===\n\n"
                    "This was activated with CMD + F1\n"
                    "Press CMD + F1 again, 'q', or 'SPC w c' to toggle this layout cleanly.\n\n"
                    "  [ Create H Field ]  hrow + TAB-->  Build one of these help template rows\n"
                    "  [ Terminal Drawer]  SPC o t   -->  Slide Open / Close your vterm Drawer\n"
                    "  [ Run File Regular] SPC r r   -->  Run current file in horizontal split\n"
                    "  [ Run Interactive ] SPC r i   -->  Run file and drop into interactive console\n"
                    "  [ Record Macro ]    F2        -->  Toggle Macro recording session (with REC box)\n"
                    "  [ Playback Macro ]  F3        -->  Replay macro (Type number first to loop it!)\n"
                    "  [ Reload Workspace] SPC h r r -->  Hot reload your entire config in memory\n"
                    "  [ Split Vertical ]  SPC w v   -->  Vertical split side-by-side buffer pane\n"
                    "  [ Split Horizontal] SPC w s   -->  Top and Bottom Split buffer pane\n"
                    "  [ Move Cursor ]     SPC w w   -->  Cycle Cursor to Next Open Window\n"
                    "  [ Leap Windows ]    Ctrl+Arrow-->  Leap focus straight across layout border lines\n"
                    "  [ Close Buffer ]    SPC b d   -->  Kill Current Active Buffer state\n"
                    "  [ Generate List ]   g l       -->  Create list (Place number before, e.g., 5 g l)\n"
                    "  [ Generate Dict ]   g d       -->  Create Dict (Place number before, e.g., 3 g d)\n\n"
                    "  I love you. Keep Working Hard!"))
          (goto-char (point-min))
          (special-mode))
        (pop-to-buffer buf '((display-buffer-below-selected)))))))

;; s-<f1> shows the shortcuts popup.
(global-set-key (kbd "s-<f1>") #'my/show-shortcuts-popup)

(defun my/open-guide ()
  "Open the Ultra Instinct user guide (docs/guide.org)."
  (interactive)
  (find-file (expand-file-name "docs/guide.org" user-emacs-directory)))

(provide 'help-menu)
