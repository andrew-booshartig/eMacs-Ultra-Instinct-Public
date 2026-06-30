;;; ultra-instinct.el --- A hand-built two-mode editing engine (yin/yang)  -*- lexical-binding: t; -*-
;;; Commentary:
;; "Ultra Instinct" — a dual-mode editor with no evil, no vim baggage. Two states:
;;
;;   ☯ EDIT  (yin)  — a clean modern text editor. You just type. (POWER mode OFF)
;;   ☯ POWER (yang) — every key is a command. Digits are numeric prefixes, so
;;                    2000 <right> hops 2000 chars, 20 M-<right> jumps 20 words,
;;                    10 <down> drops 10 lines.
;;
;; Built on Emacs's native prefix-argument system: `suppress-keymap' makes digits
;; counts (and stops bare letters from self-inserting), and ANY command consumes
;; the count.
;;
;; This file is the ENGINE — pure mechanism shared by both modes (the maps, the
;; two minor modes, the cursor, and EDIT-mode activation).  The per-mode command
;; logic and the key layout live in sibling modules, loaded at the bottom:
;;
;;   yin-edit-mode.el      ☯ EDIT (yin) commands — motion, selection, editing
;;   yang-power-mode.el    ☯ POWER (yang) commands
;;   ultra-keybindings.el  every binding, split into a YIN half and a YANG half
;;; Code:

(defgroup ultra nil "Ultra Instinct two-mode editor." :group 'editing)

;; ── Keymaps ────────────────────────────────────────────────
;; Defined here (mechanism); populated in ultra-keybindings.el (policy).
(defvar ultra-power-map (make-sparse-keymap)
  "Keymap active in POWER (yang) mode.")
;; suppress-keymap (NO second arg!): binds 0-9 -> digit-argument and
;; - -> negative-argument, and makes bare self-inserting keys undefined (so
;; letters are commands, not text). Passing t here would UNDEFINE the digits.
(suppress-keymap ultra-power-map)

(defvar ultra-leader-map (make-sparse-keymap)
  "SPC leader map — reachable from POWER mode only.")

(defvar ultra-edit-map (make-sparse-keymap)
  "Keymap for EDIT (yin) mode editing keys.")

(defvar ultra-visual-map (make-sparse-keymap)
  "Keymap for POWER's VISUAL (highlight-lock) select mode.")
(suppress-keymap ultra-visual-map)   ; digits = counts, letters = commands

;; ── Cursor (matches the orbs in the logo) ──────────────────
(defcustom ultra-edit-cursor-color "#58c4ff"
  "EDIT (yin) cursor color — the blue orb." :type 'string :group 'ultra)
(defcustom ultra-power-cursor-color "#ff4338"
  "POWER (yang) cursor color — the fire-red orb." :type 'string :group 'ultra)
(defcustom ultra-visual-cursor-color "#bb9af7"
  "VISUAL (highlight-lock) cursor color — the purple orb." :type 'string :group 'ultra)

(defun ultra--sync-cursor ()
  "Match cursor shape + color to the current mode (visual > power > edit)."
  (cond
   ((bound-and-true-p ultra-visual-mode)
    (setq-local cursor-type 'box)
    (ignore-errors (set-cursor-color ultra-visual-cursor-color)))
   ((bound-and-true-p ultra-power-mode)
    (setq-local cursor-type 'box)
    (ignore-errors (set-cursor-color ultra-power-cursor-color)))
   (t
    (setq-local cursor-type 'bar)
    (ignore-errors (set-cursor-color ultra-edit-cursor-color)))))

;; ── POWER (yang) minor mode ────────────────────────────────
(define-minor-mode ultra-power-mode
  "POWER mode (yang): keys are commands, digits are counts."
  :init-value nil
  :lighter " ☯ YANG"
  (ultra--sync-cursor))
;; Give ultra-power-map TOP priority when POWER is on — above ultra-edit-map,
;; major-mode maps, everything (same mechanism evil used).
(add-to-list 'emulation-mode-map-alists
             (list (cons 'ultra-power-mode ultra-power-map)))

;; ── VISUAL (highlight-lock) minor mode ─────────────────────
;; A POWER sub-state: tap `s' to lock a selection (cursor → purple), then any
;; motion extends or shrinks the region.  Registered AFTER power so its map sits
;; at higher priority (add-to-list prepends), shadowing POWER while locked.
;; Dropping the selection (Cmd+X / Cmd+C / Cmd+V over it, or `escape') exits
;; automatically, via the deactivate-mark hook — so the standard clipboard keys
;; "just work" and land you back in plain POWER.
(defun ultra--visual-mode-off ()
  "Leave VISUAL when the selection is dropped."
  (when (bound-and-true-p ultra-visual-mode) (ultra-visual-mode -1)))

(define-minor-mode ultra-visual-mode
  "POWER's VISUAL select: motions extend the locked region."
  :init-value nil
  :lighter " ☯ SELECT"
  (if ultra-visual-mode
      (add-hook 'deactivate-mark-hook #'ultra--visual-mode-off nil t)
    (remove-hook 'deactivate-mark-hook #'ultra--visual-mode-off t))
  (ultra--sync-cursor))
(add-to-list 'emulation-mode-map-alists
             (list (cons 'ultra-visual-mode ultra-visual-map)))

;; The mode-SWITCH commands live with the mode they enter: `ultra-power' in
;; yang-power-mode.el, `ultra-edit' in yin-edit-mode.el. Both just flip the
;; `ultra-power-mode' minor mode defined above.

;; ── EDIT (yin) minor mode ──────────────────────────────────
;; The text-editor keys live in this minor mode, enabled ONLY in real editing
;; buffers — never the minibuffer, read-only/special buffers (treemacs, magit,
;; dashboard, dired, help…), or the excluded modes. So those buffers keep their
;; own keymaps untouched.
(define-minor-mode ultra-edit-mode
  "EDIT (yin): the modern text-editor keys.  On in editing buffers only."
  :init-value nil :lighter " ☯ YIN" :keymap ultra-edit-map)

(defcustom ultra-edit-exclude-modes '(vterm-mode)
  "Major modes that should NOT get EDIT-mode keys (besides read-only buffers)."
  :type '(repeat symbol) :group 'ultra)

(defcustom ultra-default-to-power t
  "When non-nil, fresh editing buffers start in POWER (yang) rather than EDIT (yin)."
  :type 'boolean :group 'ultra)

(defun ultra--maybe-enable-mode ()
  "Put a fresh editing buffer into the default mode — POWER (yang) by default,
or EDIT (yin) when `ultra-default-to-power' is nil.  Special buffers (minibuffer,
read-only, excluded majors) are left untouched so their own keymaps keep working."
  (unless (or (minibufferp)
              buffer-read-only
              (apply #'derived-mode-p ultra-edit-exclude-modes))
    (if ultra-default-to-power
        (ultra-power-mode 1)
      (ultra-edit-mode 1))))
(add-hook 'after-change-major-mode-hook #'ultra--maybe-enable-mode)
;; Catch buffers that already exist at load time.
(dolist (buf (buffer-list))
  (with-current-buffer buf (ultra--maybe-enable-mode)))

;; Keep the cursor color synced to the focused buffer's mode (window switches).
(defun ultra--sync-cursor-for-selected-window (_frame)
  "Sync cursor style/color after selecting a different window."
  (ultra--sync-cursor))

(add-hook 'window-selection-change-functions #'ultra--sync-cursor-for-selected-window)
(ultra--sync-cursor)   ; start in EDIT (yin) blue

;; ── Load the layers ────────────────────────────────────────
;; Per-mode commands first, then the keymap layout that binds them.
(require 'yin-edit-mode)
(require 'yang-power-mode)
(require 'ultra-keybindings)

(provide 'ultra-instinct)
;;; ultra-instinct.el ends here
