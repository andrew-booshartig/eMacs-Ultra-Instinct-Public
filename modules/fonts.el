;;; fonts.el --- Global font scaling with frame persistence  -*- lexical-binding: t; -*-
;;; Commentary:
;; Persistent global font size — s-= / s-- / s-0 to grow / shrink / reset, with
;; the chosen size remembered across restarts.
;;; Code:

;; 👥 USER CONFIGURATION LAYER (Uncomment exactly ONE font block to activate it)

;; ========================================================
;; MASTER FONT SIZE CONFIGURATION
;; =======================================================
(defvar user-font-size-default 140) ; Set your size once right here

;; ========================================================================
;; FONT STYLE SELECTION (Uncomment exactly ONE line below to choose style)
;; ========================================================================
;; (defvar user-font-family "JetBrains Mono")   ; Modern Narrow Standard
;; (defvar user-font-family "Fira Code")        ; The Ligature King
;; (defvar user-font-family "Geist Mono")       ; Sleek Mac Aesthetic
(defvar user-font-family "Hack")                 ; Highly-legible balanced grid
;; (defvar user-font-family "IBM Plex Mono")    ; Maximum Space & Mechanical Clarity
;; (defvar user-font-family "Source Code Pro")  ; Wide Footprint & Extra Breathing Room
;; (defvar user-font-family "Monaspace Neon")   ; GitHub Texture-Healing Grid

;; ────────────────────────────────────────────────────────────
;; SESSION ATOMIC DISK CACHE LOGIC (Do Not Touch)
;; ────────────────────────────────────────────────────────────
(defvar user-font-storage-file "~/.config/emacs/.font-cache"
  "The hidden state path where your custom font size integer is saved.")

(defun my/get-stored-font-size ()
  "Read the saved font size from disk storage, or fall back to baseline."
  (let ((safe-path (expand-file-name user-font-storage-file)))
    (if (file-exists-p safe-path)
        (with-temp-buffer
          (insert-file-contents safe-path)
          (let ((size-int (string-to-number (buffer-string))))
            (if (> size-int 40) size-int user-font-size-default)))
      user-font-size-default)))

(defun my/put-stored-font-size (size)
  "Physically write the active font size integer directly to disk storage."
  (let ((safe-path (expand-file-name user-font-storage-file)))
    (with-temp-file safe-path
      (insert (number-to-string size)))))


;; ────────────────────────────────────────────────────────────
;; ATOMIC INTERACTIVE GLOBAL FUNCTIONS
;; ────────────────────────────────────────────────────────────
(defun my/apply-font-to-frame (frame)
  "Force a specific graphical frame to load your exact saved font size settings."
  (let ((saved-size (my/get-stored-font-size)))
    (set-face-attribute 'default frame 
                        :family user-font-family 
                        :height saved-size 
                        :weight 'normal)
    (set-face-attribute 'fixed-pitch frame 
                        :family user-font-family 
                        :height 1.0)))

(defun my/font-scale-global-up ()
  "Scale the true global font size UP by 10 units (1pt) and write to disk file."
  (interactive)
  (let* ((active-size (face-attribute 'default :height))
         (new-size (+ (if (integerp active-size) active-size user-font-size-default) 10)))
    (set-face-attribute 'default nil :family user-font-family :height new-size :weight 'normal)
    (my/put-stored-font-size new-size)
    (clear-face-cache)
    (message "Global font scaled UP to: %.1fpt" (/ (float new-size) 10.0))))

(defun my/font-scale-global-down ()
  "Scale the true global font size DOWN by 10 units (1pt) and write to disk file."
  (interactive)
  (let* ((active-size (face-attribute 'default :height))
         (new-size (- (if (integerp active-size) active-size user-font-size-default) 10)))
    (when (>= new-size 40)
      (set-face-attribute 'default nil :family user-font-family :height new-size :weight 'normal)
      (my/put-stored-font-size new-size)
      (clear-face-cache)
      (message "Global font scaled DOWN to: %.1fpt" (/ (float new-size) 10.0)))))

(defun my/font-scale-global-reset ()
  "Clear custom size storage files and snap display back to factory baseline."
  (interactive)
  (set-face-attribute 'default nil :family user-font-family :height user-font-size-default :weight 'normal)
  (my/put-stored-font-size user-font-size-default)
  (clear-face-cache)
  (message "Font parameters reset to factory default baseline!"))


;; ────────────────────────────────────────────────────────────
;; CRITICAL HARDWARE FRAME HOOKS (Forces Persistence)
;; ────────────────────────────────────────────────────────────
;; Apply to the initial startup window frame instantly
(my/apply-font-to-frame nil)

;; BULLETPROOF HOOK: Catches any new graphical windows and injects your custom size state
(add-hook 'after-make-frame-functions #'my/apply-font-to-frame)

;; Map exclusive keyboard combos globally (Cmd + Plus/Minus/Zero)
(global-set-key (kbd "s-=")   #'my/font-scale-global-up)    ; Cmd + Plus
(global-set-key (kbd "s--")   #'my/font-scale-global-down)  ; Cmd + Minus
(global-set-key (kbd "s-0")   #'my/font-scale-global-reset) ; Cmd + 0

(provide 'fonts)

