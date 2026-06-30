;;; ui.el --- Theme, frame chrome, scrolling, line numbers, minimap  -*- lexical-binding: t; -*-
;;; Commentary:
;; Everything visual that isn't fonts (see fonts.el): the tokyo-night theme and
;; its face tweaks, frame chrome (no toolbar/scrollbars, thin window dividers),
;; line numbers, smooth scrolling + line wrapping, and the optional minimap.
;;; Code:

;; ── Frame chrome ───────────────────────────────────────────
(tool-bar-mode -1)
(scroll-bar-mode -1)                     ; no GUI scroll bars (incl. by the sidebar)
(when (fboundp 'horizontal-scroll-bar-mode) (horizontal-scroll-bar-mode -1))
(context-menu-mode 1)                    ; right-click context menu

;; ── Theme ──────────────────────────────────────────────────
;; tokyo-night isn't on MELPA — install it from GitHub via package-vc.
;; NOTE: package-vc registers it under the REPO name (tokyo-night-emacs), so the
;; guard must check that name — otherwise it re-installs and blocks startup with
;; an "Overwrite previous checkout?" prompt on every launch.
(unless (package-installed-p 'tokyo-night-emacs)
  (condition-case err
      (package-vc-install "https://github.com/bbatsov/tokyo-night-emacs")
    (error
     (message "Tokyo Night install skipped: %s" (error-message-string err)))))
(when (package-installed-p 'tokyo-night-emacs)
  (use-package tokyo-night-theme :ensure nil)
  (load-theme 'tokyo-night t))

;; ── Window dividers — thin 1px seams (doom-like) ───────────
(setq window-divider-default-places t
      window-divider-default-bottom-width 1
      window-divider-default-right-width 1)
(window-divider-mode 1)

;; ── Line numbers ───────────────────────────────────────────
(setq display-line-numbers-type t)
;; Reserve a fixed-width gutter (room for 3 digits) so the text doesn't jump a
;; column when the line count crosses 9→10 or 99→100 — the numbers stay in their
;; own lane instead of pushing the buffer around.
(setq-default display-line-numbers-width 3)
(global-display-line-numbers-mode 1)

;; ── Scrolling & line wrapping ──────────────────────────────
(pixel-scroll-precision-mode 1)
(setq-default truncate-lines nil)
(global-visual-line-mode 1)
(setq hscroll-margin 0
      hscroll-step 1
      auto-hscroll-mode nil
      pixel-scroll-precision-interpolate-page nil)

;; ── Sideways scrolling (problems.md #6) ────────────────────
;; Trackpad side-scroll AND shift+scroll only scroll horizontally when word-wrap
;; is OFF (truncate-lines).  With wrap ON there's nothing to the side, so sideways
;; gestures scroll up/down instead — and the bell never rings, so no stuck/beep.
;; (Plain shift+wheel used to hscroll via `mouse-wheel-scroll-amount's (shift .
;; hscroll) entry — that was the culprit; drop it.)
(setq mouse-wheel-scroll-amount '(1 ((meta)) ((control) . text-scale)))

(defun my/sideways-scroll (event)
  "Horizontal scroll when word-wrap is off; vertical when it's on.  No beeping."
  (interactive "e")
  (let ((leftward (memq (event-basic-type event) '(wheel-left wheel-up)))
        (ring-bell-function #'ignore))
    (if truncate-lines
        (ignore-errors (if leftward (scroll-right 4) (scroll-left 4)))
      (ignore-errors (if leftward (scroll-down-line 3) (scroll-up-line 3))))))

(dolist (ev '([wheel-left] [wheel-right]
              [S-wheel-up] [S-wheel-down] [S-wheel-left] [S-wheel-right]))
  (global-set-key ev #'my/sideways-scroll))

;; ── Minimap ────────────────────────────────────────────────
;; A zoomed-out overview in a LEFT side window (treemacs sits on the right).
;; Off by default — toggle with SPC t m. Wheel and drag scroll the real buffer.
;; minimap-sb-mode is read-only, so Ultra Instinct leaves it alone automatically.
(use-package minimap
  :commands (minimap-mode)
  :init
  (setq minimap-window-location  'left
        minimap-width-fraction   0.06
        minimap-minimum-width    12
        minimap-update-delay     0.2
        minimap-dedicated-window t
        minimap-recenter-type    'middle)
  :config
  (defvar my/minimap-wheel-lines 3
    "Number of real-buffer lines to scroll from the minimap mouse wheel.")

  (defun my/minimap-wheel-scroll (event direction)
    "Scroll the real buffer from minimap wheel EVENT by DIRECTION."
    (interactive "e")
    (let* ((minimap-window (posn-window (event-start event)))
           (minimap-buffer (and (windowp minimap-window)
                                (window-buffer minimap-window)))
           (source-buffer (and minimap-buffer
                               (buffer-base-buffer minimap-buffer)))
           (source-window (and source-buffer
                               (get-buffer-window source-buffer))))
      (when (window-live-p source-window)
        (with-selected-window source-window
          (condition-case nil
              (if (> direction 0)
                  (scroll-up-command my/minimap-wheel-lines)
                (scroll-down-command my/minimap-wheel-lines))
            (beginning-of-buffer nil)
            (end-of-buffer nil))
          (when (fboundp 'minimap-update)
            (minimap-update))))))

  (defun my/minimap-wheel-down (event)
    "Scroll the source buffer down from the minimap."
    (interactive "e")
    (my/minimap-wheel-scroll event 1))

  (defun my/minimap-wheel-up (event)
    "Scroll the source buffer up from the minimap."
    (interactive "e")
    (my/minimap-wheel-scroll event -1))

  (defun my/minimap--source-window (event)
    "Return the source window for minimap EVENT."
    (let* ((position (or (event-end event) (event-start event)))
           (minimap-window (posn-window position))
           (minimap-buffer (and (windowp minimap-window)
                                (window-buffer minimap-window)))
           (source-buffer (or (and minimap-buffer
                                    (buffer-base-buffer minimap-buffer))
                              (and (boundp 'minimap-active-buffer)
                                   minimap-active-buffer))))
      (and source-buffer
           (get-buffer-window source-buffer))))

  (defun my/minimap--scroll-source-to-point (source-window point)
    "Center SOURCE-WINDOW around minimap POINT."
    (when (and (window-live-p source-window)
               (number-or-marker-p point))
      (with-selected-window source-window
        (let* ((target-line (line-number-at-pos point))
               (half-window (max 1 (/ (window-body-height source-window) 2)))
               (start-line (max 1 (- target-line half-window)))
               (start-pos (save-excursion
                            (goto-char (point-min))
                            (forward-line (1- start-line))
                            (line-beginning-position))))
          (goto-char point)
          (set-window-point source-window point)
          (set-window-start source-window start-pos)
          (when (fboundp 'minimap-update)
            (minimap-update))))))

  (defun my/minimap-drag-scroll (event)
    "Smoothly drag-scroll the source buffer from the minimap."
    (interactive "e")
    (let ((source-window (my/minimap--source-window event))
          point next)
      (setq point (posn-point (or (event-end event) (event-start event))))
      (my/minimap--scroll-source-to-point source-window point)
      (track-mouse
        (while (and (consp (setq next (read-event)))
                    (memq (car next)
                          '(mouse-movement drag-mouse-1 drag-mouse-2 drag-mouse-3)))
          (setq point (posn-point (or (event-end next) (event-start next))))
          (my/minimap--scroll-source-to-point source-window point)))))

  (define-key minimap-sb-mode-map [down-mouse-1] #'my/minimap-drag-scroll)
  (define-key minimap-sb-mode-map [down-mouse-2] #'my/minimap-drag-scroll)
  (define-key minimap-sb-mode-map [down-mouse-3] #'my/minimap-drag-scroll)
  (fset 'minimap-move-overlay-mouse #'my/minimap-drag-scroll)
  (define-key minimap-sb-mode-map [wheel-down] #'my/minimap-wheel-down)
  (define-key minimap-sb-mode-map [wheel-up]   #'my/minimap-wheel-up))

;; ── Face overrides (one consolidated block) ────────────────
;; Hand-written tokyo-night tweaks. The subtle seam (#414868) replaces the harsh
;; default purple; nudge toward #565f89 (comment grey) for more contrast. The
;; minimap viewport box is kept calm so it doesn't read as a selection.
(custom-set-faces
 '(mode-line ((t (:background "#14334A" :foreground "#A8B1D6" :box nil))))
 '(mode-line-inactive ((t (:background "#3E425C" :foreground "#A8B1D6" :box nil))))
 '(vertical-border ((t (:foreground "#414868" :background "#414868"))))
 '(window-divider ((t (:foreground "#414868" :background "#414868"))))
 '(window-divider-first-pixel ((t (:foreground "#414868"))))
 '(window-divider-last-pixel ((t (:foreground "#414868"))))
 '(minimap-active-region-background ((t (:background "#283457"))))   ; viewport box
 '(minimap-current-line-face        ((t (:background "#3d59a1")))))  ; current line

(provide 'ui)
;;; ui.el ends here
