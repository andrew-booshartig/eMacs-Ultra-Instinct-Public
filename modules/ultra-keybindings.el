;;; ultra-keybindings.el --- The whole Ultra Instinct key layout  -*- lexical-binding: t; -*-
;;; Commentary:
;; Every Ultra Instinct binding, in one document — split into two halves:
;;
;;   ☯ YIN  (EDIT)   ultra-edit-map — on in editing buffers only
;;   ☯ YANG (POWER)  ultra-power-map + ultra-leader-map — command mode
;;
;; A short UNIVERSAL section at the end holds the keys that work in every buffer
;; regardless of mode (macros, sidebar, document ends, help).
;;
;; The maps + modes are defined in ultra-instinct.el; the commands these keys
;; invoke live in yin-edit-mode.el / yang-power-mode.el (and feature modules).
;;; Code:

;; ── Mode switching (the hinge between the halves) ──────────
;; <escape> ALWAYS -> POWER (spammable, like vim normal mode). i -> EDIT (yin).
(global-set-key (kbd "<escape>") #'ultra-power)
(define-key ultra-power-map (kbd "i") #'ultra-edit)


;; ═══════════════════════════════════════════
;; ☯ YIN — EDIT keys (ultra-edit-map, editing buffers only)
;; ═══════════════════════════════════════════

;; Bare arrows: move, dropping any selection.
(define-key ultra-edit-map (kbd "<right>")     #'my/insert-clear-and-right)
(define-key ultra-edit-map (kbd "<left>")      #'my/insert-clear-and-left)
(define-key ultra-edit-map (kbd "<up>")        #'my/insert-clear-and-up)
(define-key ultra-edit-map (kbd "<down>")      #'my/insert-clear-and-down)
(define-key ultra-edit-map (kbd "M-<right>")   #'my/insert-jump-word-right)
(define-key ultra-edit-map (kbd "M-<left>")    #'my/insert-jump-word-left)
(define-key ultra-edit-map (kbd "C-<right>")   #'my/insert-jump-sexp-right)   ; EDIT: sexp jump
(define-key ultra-edit-map (kbd "C-<left>")    #'my/insert-jump-sexp-left)

;; Shift arrows: extend a selection.
(define-key ultra-edit-map (kbd "S-<right>")   #'my/insert-select-right)
(define-key ultra-edit-map (kbd "S-<left>")    #'my/insert-select-left)
(define-key ultra-edit-map (kbd "S-<up>")      #'my/insert-select-up)
(define-key ultra-edit-map (kbd "S-<down>")    #'my/insert-select-down)
(define-key ultra-edit-map (kbd "M-S-<right>") #'my/insert-select-opt-right)
(define-key ultra-edit-map (kbd "M-S-<left>")  #'my/insert-select-opt-left)
(define-key ultra-edit-map (kbd "C-S-<right>") #'my/insert-select-ctrl-right)
(define-key ultra-edit-map (kbd "C-S-<left>")  #'my/insert-select-ctrl-left)
(define-key ultra-edit-map (kbd "s-S-<right>") #'my/insert-select-cmd-right)
(define-key ultra-edit-map (kbd "s-S-<left>")  #'my/insert-select-cmd-left)

;; Editing operations.
(define-key ultra-edit-map (kbd "TAB")        #'my/smart-insert-tab)
(define-key ultra-edit-map (kbd "<tab>")      #'my/smart-insert-tab)
(define-key ultra-edit-map (kbd "<backtab>")  #'my/visual-outdent)   ; Shift-Tab: outdent block / line
(define-key ultra-edit-map (kbd "S-<tab>")    #'my/visual-outdent)
(define-key ultra-edit-map (kbd "s-t")        #'my/toggle-disposable-vterm)
(define-key ultra-edit-map (kbd "s-<return>") #'my/toggle-predictive-text)
(define-key ultra-edit-map (kbd "s-/")        #'my/toggle-comment-matrix)
(define-key ultra-edit-map (kbd "C-s-<up>")   #'drag-stuff-up)
(define-key ultra-edit-map (kbd "C-s-<down>") #'drag-stuff-down)


;; ═══════════════════════════════════════════
;; ☯ YANG — POWER keys (ultra-power-map + SPC leader)
;; ═══════════════════════════════════════════

;; Motions are plain builtins; the count comes free (2000 <right>, 10 <down>…).
;; left/right are selection-aware: with a region they collapse to its edge (like
;; EDIT mode); otherwise they're plain count-aware char motion.
(define-key ultra-power-map (kbd "<right>")   #'my/power-clear-and-right) ; 2000 <right>
(define-key ultra-power-map (kbd "<left>")    #'my/power-clear-and-left)
(define-key ultra-power-map (kbd "<down>")    #'next-line)        ; 10 <down>
(define-key ultra-power-map (kbd "<up>")      #'previous-line)
(define-key ultra-power-map (kbd "M-<right>") #'forward-word)     ; 20 M-<right>
(define-key ultra-power-map (kbd "M-<left>")  #'backward-word)
;; vim hjkl + word / line / file / paragraph / find-char / match (count-aware).
(define-key ultra-power-map (kbd "h") #'my/power-clear-and-left)
(define-key ultra-power-map (kbd "j") #'next-line)
(define-key ultra-power-map (kbd "k") #'previous-line)
(define-key ultra-power-map (kbd "l") #'my/power-clear-and-right)
(define-key ultra-power-map (kbd "w") #'my/vim-word-forward)     ; next word start
(define-key ultra-power-map (kbd "e") #'forward-word)            ; word end
(define-key ultra-power-map (kbd "b") #'backward-word)           ; back a word
(define-key ultra-power-map (kbd "^") #'back-to-indentation)     ; first non-blank (vim ^)
(define-key ultra-power-map (kbd "$") #'move-end-of-line)        ; end of line (vim $)
(define-key ultra-power-map (kbd "g g") #'beginning-of-buffer)   ; top of file (vim gg)
(define-key ultra-power-map (kbd "G")   #'end-of-buffer)         ; bottom of file (vim G)
(define-key ultra-power-map (kbd "{") #'backward-paragraph)      ; vim {
(define-key ultra-power-map (kbd "}") #'forward-paragraph)       ; vim }
(define-key ultra-power-map (kbd "f") #'my/vim-f)                ; jump to char on line
(define-key ultra-power-map (kbd "F") #'my/vim-F)
(define-key ultra-power-map (kbd "t") #'my/vim-t)                ; jump before char
(define-key ultra-power-map (kbd "T") #'my/vim-T)
(define-key ultra-power-map (kbd "%") #'my/vim-match-paren)      ; matching bracket
(define-key ultra-power-map (kbd "C-d") #'my/scroll-half-down)   ; half page down (vim C-d)
(define-key ultra-power-map (kbd "C-u") #'my/scroll-half-up)     ; half page up   (vim C-u)

;; open commands input
(define-key ultra-power-map (kbd ":") #'ultra-power-colon-prompt)


(define-key ultra-power-map (kbd ",") #'move-beginning-of-line)   ; (suppress-keymap put
(define-key ultra-power-map (kbd ".") #'move-end-of-line)         ;  digit-argument on 0;
                                                                  ;  this overrides it)
;; Window focus (C-arrow hops windows in POWER; in EDIT C-arrow is sexp jump).
;; ── ARROW KEYS — locked invariant (preserve through the vim refactor) ──
;; Yang keeps EVERY arrow ability: plain = hjkl (above), M- = word (above),
;; C- = switch window (a deliberate emacs-ism exception, like Option/Cmd+X),
;; s- = line / document ends. Bound here in ultra-power-map so the whole set is
;; self-contained and a future map rebuild can't drop any of it.
(define-key ultra-power-map (kbd "C-<left>")  #'windmove-left)
(define-key ultra-power-map (kbd "C-<right>") #'windmove-right)
(define-key ultra-power-map (kbd "C-<up>")    #'windmove-up)
(define-key ultra-power-map (kbd "C-<down>")  #'windmove-down)
(define-key ultra-power-map (kbd "s-<up>")    #'beginning-of-buffer)
(define-key ultra-power-map (kbd "s-<down>")  #'end-of-buffer)
(define-key ultra-power-map (kbd "s-<left>")  #'move-beginning-of-line)
(define-key ultra-power-map (kbd "s-<right>") #'move-end-of-line)
(define-key ultra-power-map (kbd "s-t")        #'my/toggle-disposable-vterm)
(define-key ultra-power-map (kbd "s-<return>") #'my/toggle-predictive-text)
;; Python generators.
(define-key ultra-power-map (kbd "g l") #'my/generate-python-list)   ; POWER: g l
(define-key ultra-power-map (kbd "g d") #'my/generate-python-dict)   ; POWER: g d
(define-key ultra-power-map (kbd "a") #'ultra-power-append)
;; Selection lock (vim v).
(define-key ultra-power-map (kbd "v") #'my/visual-toggle)
;; Insert entry (vim i a o O I A).
(define-key ultra-power-map (kbd "o") #'my/power-open-below)
(define-key ultra-power-map (kbd "O") #'my/power-open-above)
(define-key ultra-power-map (kbd "I") #'my/vim-insert-bol)       ; insert at first non-blank
(define-key ultra-power-map (kbd "A") #'my/vim-append-eol)       ; append at end of line
;; Char surgery (vim x p P r ~ J).
(define-key ultra-power-map (kbd "x") #'my/power-cut-char)       ; 3 x -> cut 3 chars; x p swaps
(define-key ultra-power-map (kbd "p") #'my/power-paste-after)
(define-key ultra-power-map (kbd "P") #'my/power-paste-before)
(define-key ultra-power-map (kbd "r") #'my/vim-replace-char)     ; replace one char
(define-key ultra-power-map (kbd "~") #'my/vim-toggle-case)      ; toggle case + advance
(define-key ultra-power-map (kbd "J") #'my/vim-join-line)        ; join line below
;; Operators c / d / y  ×  line (cc/dd/yy) · word (cw/dw/yw) · text object
;; (c i " , d i ( , c a { , y i w …) · selection (cs/ds/ys) · to-eol (C/D, Y=yy).
;; delete & change cut to the kill-ring (vim register); Cmd+X/C/V still work too.
(define-key ultra-power-map (kbd "c c") #'my/change-line)
(define-key ultra-power-map (kbd "d d") #'my/delete-line)        ; 5 d d -> cut 5 lines
(define-key ultra-power-map (kbd "y y") #'my/yank-line)
(define-key ultra-power-map (kbd "c w") #'my/change-word)
(define-key ultra-power-map (kbd "d w") #'my/delete-word)
(define-key ultra-power-map (kbd "y w") #'my/yank-word)
(define-key ultra-power-map (kbd "c G") #'my/change-to-buffer-end)
(define-key ultra-power-map (kbd "d G") #'my/delete-to-buffer-end)
(define-key ultra-power-map (kbd "y G") #'my/yank-to-buffer-end)
(define-key ultra-power-map (kbd "c i") #'my/change-inside)      ; reads a delimiter next
(define-key ultra-power-map (kbd "c a") #'my/change-around)
(define-key ultra-power-map (kbd "d i") #'my/delete-inside)
(define-key ultra-power-map (kbd "d a") #'my/delete-around)
(define-key ultra-power-map (kbd "y i") #'my/yank-inside)
(define-key ultra-power-map (kbd "y a") #'my/yank-around)
(define-key ultra-power-map (kbd "c s") #'my/change-selection)
(define-key ultra-power-map (kbd "d s") #'my/delete-selection)
(define-key ultra-power-map (kbd "y s") #'my/yank-selection)
(define-key ultra-power-map (kbd "D") #'my/delete-to-eol)        ; cut to end of line
(define-key ultra-power-map (kbd "C") #'my/change-to-eol)        ; change to end of line
(define-key ultra-power-map (kbd "Y") #'my/yank-line)            ; yank line
;; Indent / undo / redo (vim >> << u C-r).
(define-key ultra-power-map (kbd "> >") #'my/vim-indent-line)
(define-key ultra-power-map (kbd "< <") #'my/vim-outdent-line)
(define-key ultra-power-map (kbd "u")   #'undo)
(define-key ultra-power-map (kbd "C-r") #'undo-redo)
;; Search (vim / ? n N *).
(define-key ultra-power-map (kbd "/") #'isearch-forward)
(define-key ultra-power-map (kbd "?") #'isearch-backward)
(define-key ultra-power-map (kbd "n") #'my/search-next)
(define-key ultra-power-map (kbd "N") #'my/search-prev)
(define-key ultra-power-map (kbd "*") #'my/search-word-at-point)
;; Marks (vim m / `).
(define-key ultra-power-map (kbd "m") #'my/vim-set-mark)
(define-key ultra-power-map (kbd "`") #'my/vim-goto-mark)

;; ── VISUAL (highlight-lock): motions extend, no operators ──
;; Clipboard stays standard — Cmd/Ctrl+X cut, Cmd+C copy, Cmd+V paste (which
;; drop the selection and so auto-exit VISUAL). Here we only bind the motions
;; (they extend the region), the d-deletes, and the ways out.
(define-key ultra-visual-map (kbd "v")        #'my/visual-toggle) ; tap off (keeps region)
(define-key ultra-visual-map (kbd "<escape>") #'my/visual-cancel) ; drop selection, exit
(define-key ultra-visual-map (kbd "i")        #'my/visual-edit)   ; exit into EDIT
(define-key ultra-visual-map (kbd "<right>")   #'forward-char)    ; extend (count-aware)
(define-key ultra-visual-map (kbd "<left>")    #'backward-char)
(define-key ultra-visual-map (kbd "<down>")    #'next-line)       ; 5 <down> extends 5 lines
(define-key ultra-visual-map (kbd "<up>")      #'previous-line)
(define-key ultra-visual-map (kbd "M-<right>") #'forward-word)
(define-key ultra-visual-map (kbd "M-<left>")  #'backward-word)
(define-key ultra-visual-map (kbd "s-<right>") #'move-end-of-line)
(define-key ultra-visual-map (kbd "s-<left>")  #'move-beginning-of-line)
(define-key ultra-visual-map (kbd "s-<up>")    #'beginning-of-buffer)
(define-key ultra-visual-map (kbd "s-<down>")  #'end-of-buffer)
;; vim motions extend the selection here too.
(define-key ultra-visual-map (kbd "h") #'backward-char)
(define-key ultra-visual-map (kbd "j") #'next-line)
(define-key ultra-visual-map (kbd "k") #'previous-line)
(define-key ultra-visual-map (kbd "l") #'forward-char)
(define-key ultra-visual-map (kbd "w") #'my/vim-word-forward)
(define-key ultra-visual-map (kbd "e") #'forward-word)
(define-key ultra-visual-map (kbd "b") #'backward-word)
(define-key ultra-visual-map (kbd "$") #'move-end-of-line)
(define-key ultra-visual-map (kbd "^") #'back-to-indentation)
(define-key ultra-visual-map (kbd "G") #'my/visual-end-of-buffer)
(define-key ultra-visual-map (kbd "g g") #'my/visual-beginning-of-buffer)
;; Operators act on the selection immediately (vim visual d / c / y / x).
(define-key ultra-visual-map (kbd "d") #'my/delete-selection)
(define-key ultra-visual-map (kbd "c") #'my/change-selection)
(define-key ultra-visual-map (kbd "y") #'my/yank-selection)
(define-key ultra-visual-map (kbd "x") #'my/delete-selection)
;; Block indent / outdent — vim `>'/`<' and the modern Tab / Shift-Tab. The
;; selection stays put so you can keep tapping to shift further.
(define-key ultra-visual-map (kbd ">")         #'my/visual-indent)
(define-key ultra-visual-map (kbd "<")         #'my/visual-outdent)
(define-key ultra-visual-map (kbd "TAB")       #'my/visual-indent)
(define-key ultra-visual-map (kbd "<tab>")     #'my/visual-indent)
(define-key ultra-visual-map (kbd "<backtab>") #'my/visual-outdent)
(define-key ultra-visual-map (kbd "S-<tab>")   #'my/visual-outdent)


;; SPC leader (reachable from POWER only).
(define-key ultra-power-map (kbd "SPC") ultra-leader-map)
(define-key ultra-leader-map (kbd "w v")   #'split-window-right)
(define-key ultra-leader-map (kbd "w s")   #'split-window-below)
(define-key ultra-leader-map (kbd "w w")   #'other-window)
(define-key ultra-leader-map (kbd "b b")   #'consult-buffer)
(define-key ultra-leader-map (kbd "b d")   #'my/kill-current-buffer-or-vterm-window)
(define-key ultra-leader-map (kbd "b h")   #'my/dashboard-open)   ; SPC b h -> home
(define-key ultra-leader-map (kbd "p s")   #'my/project-ripgrep)  ; project search
(define-key ultra-leader-map (kbd "i")     #'tempel-insert)       ; SPC i -> template bank
;; Hot reload (SPC h …): b=this file, m=module, i=init, r=everything, R=restart
(define-key ultra-leader-map (kbd "h b") #'my/reload-this-file)
(define-key ultra-leader-map (kbd "h m") #'my/reload-module)
(define-key ultra-leader-map (kbd "h i") #'my/reload-init)
(define-key ultra-leader-map (kbd "h r") #'my/reload-all)
(define-key ultra-leader-map (kbd "h R") #'restart-emacs)
(define-key ultra-leader-map (kbd "r r")   #'my/run-regular)
(define-key ultra-leader-map (kbd "r i")   #'my/run-interactive)
(define-key ultra-leader-map (kbd "o t")   #'my/toggle-vterm-drawer)
(define-key ultra-leader-map (kbd "o n")   #'org-capture)         ; notes: capture
(define-key ultra-leader-map (kbd "o a")   #'org-agenda)          ; notes: agenda
(define-key ultra-leader-map (kbd "o i")   (lambda () (interactive) (find-file "~/org/inbox.org")))
(define-key ultra-leader-map (kbd "o g")   #'my/open-guide)      ; open the user guide
(define-key ultra-leader-map (kbd "g g")   #'magit-status)
(define-key ultra-leader-map (kbd "g l")   #'magit-log-current)
(define-key ultra-leader-map (kbd "g b")   #'magit-blame)
(define-key ultra-leader-map (kbd "d")     #'my/dashboard-open)
(define-key ultra-leader-map (kbd "t m")   #'minimap-mode)        ; SPC t m -> minimap

;; ── Lock down editing destructive inputs in Yang Mode ──
(define-key ultra-power-map (kbd "DEL") #'ignore)      ; Standard Backspace key
(define-key ultra-power-map (kbd "<backspace>") #'ignore)
(define-key ultra-power-map (kbd "<delete>") #'ignore) ; Forward delete key
;; (C-d is half-page scroll above, not a delete, so it's not locked.)


;; ═══════════════════════════════════════════
;; UNIVERSAL — every buffer / mode (global-map)
;; ═══════════════════════════════════════════

;; Macros + sidebar toggle.
(define-key global-map [f2]          #'my/toggle-macro-recording)
(define-key global-map [f3]          #'my/execute-last-macro-with-count)
(define-key global-map (kbd "<f4>")  #'my/toggle-fixed-sidebar)
(define-key global-map (kbd "s-t")   #'my/toggle-disposable-vterm)
;; Cmd+arrows -> macOS-style document/line motion (everywhere, all modes).
(define-key global-map (kbd "s-<up>")    #'beginning-of-buffer)     ; top of document
(define-key global-map (kbd "s-<down>")  #'end-of-buffer)           ; bottom of document
(define-key global-map (kbd "s-<left>")  #'move-beginning-of-line)  ; start of line
(define-key global-map (kbd "s-<right>") #'move-end-of-line)        ; end of line
(define-key global-map (kbd "s-<return>") #'my/toggle-predictive-text)
;; Help popup.
(define-key global-map (kbd "s-<f1>") #'my/show-shortcuts-popup)
;; Window focus via Ctrl+Arrow in EDIT/special buffers (in POWER it's windmove
;; too; in EDIT, C-<arrow> is sexp jump via ultra-edit-map, which shadows this).
(dolist (b '(("C-<left>" . windmove-left) ("C-<right>" . windmove-right)
             ("C-<up>" . windmove-up)     ("C-<down>" . windmove-down)))
  (global-set-key (kbd (car b)) (cdr b)))
(with-eval-after-load 'vterm
  (dolist (b '(("C-<left>" . windmove-left) ("C-<right>" . windmove-right)
               ("C-<up>" . windmove-up)     ("C-<down>" . windmove-down)))
    (define-key vterm-mode-map (kbd (car b)) (cdr b)))
  ;; The terminal opens in insert (keys go to the shell).  <escape> breaks out to
  ;; POWER so the SPC leader works — e.g. `<escape> SPC o t' closes the drawer even
  ;; while a runaway loop spins.  `i' returns to typing; C-<escape> sends a real ESC
  ;; to the program (vim/htop/etc.) since plain <escape> is now ours.
  (define-key vterm-mode-map (kbd "<escape>")   #'ultra-power)
  (define-key vterm-mode-map (kbd "C-<escape>") #'vterm-send-escape)
  (define-key vterm-mode-map (kbd "s-t")        #'my/toggle-disposable-vterm))

(provide 'ultra-keybindings)
;;; ultra-keybindings.el ends here
