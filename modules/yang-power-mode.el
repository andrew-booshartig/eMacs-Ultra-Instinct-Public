;;; yang-power-mode.el --- POWER (yang) mode commands  -*- lexical-binding: t; -*-
;;; Commentary:
;; ☯ YANG — everything you do in POWER mode: every key is a command and digits
;; are numeric counts (2000 <right>, 10 <down>, 20 M-<right>).  This file owns
;; the POWER-mode command logic; the keys that invoke it live in
;; ultra-keybindings.el's YANG half.
;;
;; Most POWER motions are plain built-in commands — `forward-char', `next-line',
;; `forward-word', `forward-sexp', … — because `suppress-keymap' (in the engine)
;; already turns digits into counts and ANY command consumes the count.  So they
;; need no wrappers; they're bound straight to the builtins in the keybindings
;; YANG half.  Define POWER commands that DON'T already exist as builtins here.
;;; Code:

;; ── Enter YANG ─────────────────
(defun ultra-power ()
  "Enter POWER (yang) mode.  Idempotent — spam <escape> to stay in POWER, like
vim's normal mode (never toggles back; only `i' returns to EDIT).  No-op in the
minibuffer (escape quits) and in read-only/special buffers (treemacs, magit,
dashboard…) so their keymaps keep working."
  (interactive)
  (cond ((minibufferp)                      (keyboard-escape-quit))
        (buffer-read-only                    nil)
        ;; If already in POWER mode, escape still acts as a hard canvas clear
        ((bound-and-true-p ultra-power-mode) 
         (my/ultra-power-hard-cleanup)
         (deactivate-mark))
        (t
         (my/ultra-power-hard-cleanup)      ; ☯ Scorched earth on fresh entry
         (deactivate-mark)                  ; Drop active EDIT mode shift-selections
         (ultra-edit-mode -1)                ; ☯ Explicitly kill Yin mode
         (ultra-power-mode 1))))
;; ─────────────────────────
;; (Add yang-only commands here — e.g. operators, text objects, jumps.)
;; ─────────────────────────

;; Selection-aware arrows: with a region active, left/right collapse to its
;; edge and deselect (just like EDIT/yin); with no region, plain count-aware
;; char motion, so `2000 <right>' still hops 2000.
(defun my/power-clear-and-right ()
  "Collapse an active selection to its END (deselect), else move forward."
  (interactive)
  (if (region-active-p)
      (let ((end (region-end))) (deactivate-mark) (goto-char end))
    (forward-char (prefix-numeric-value current-prefix-arg))))

(defun my/power-clear-and-left ()
  "Collapse an active selection to its BEGINNING (deselect), else move backward."
  (interactive)
  (if (region-active-p)
      (let ((beg (region-beginning))) (deactivate-mark) (goto-char beg))
    (backward-char (prefix-numeric-value current-prefix-arg))))

;; ── VISUAL (highlight-lock) — `s' toggles, motions extend ──
(defun my/visual-toggle ()
  "Toggle POWER's highlight-lock.  Tapping it ON drops an anchor and locks a
selection (cursor → purple); every motion then extends or shrinks it.  Tapping
it OFF leaves the region active, so the next bare arrow collapses it."
  (interactive)
  (if (bound-and-true-p ultra-visual-mode)
      (ultra-visual-mode -1)            ; leave region for the next arrow
    (set-mark (point))
    (ultra-visual-mode 1)))

(defun my/visual-cancel ()
  "Drop the selection; the deactivate-mark hook then leaves VISUAL."
  (interactive)
  (deactivate-mark))

(defun my/visual-edit ()
  "Leave VISUAL into EDIT (yin), dropping the selection."
  (interactive)
  (deactivate-mark)
  (ultra-edit))

;; ── Operators: change / delete / yank (vim register model) ──
;; delete & change CUT to the kill-ring (so `p', `y y', and Cmd+V all see them);
;; yank copies.  The macOS Command-key clipboard keys keep working on their own.
(defun my/op (beg end action)
  "Apply ACTION (`change' / `delete' / `yank') to the region BEG..END."
  (when (and beg end (/= beg end))
    (pcase action
      ('yank   (kill-ring-save beg end) (goto-char beg))
      ('delete (kill-region beg end))
      ('change (kill-region beg end) (ultra-edit)))))

(defun my/op-line (action &optional n)
  "Operate on N whole lines from point (vim `dd' / `yy' / `cc')."
  (let* ((n (max 1 (or n 1)))
         (beg (line-beginning-position))
         (end (min (point-max) (save-excursion (forward-line n) (point)))))
    (if (eq action 'change)
        (progn (delete-region beg (line-end-position))   ; cc keeps the (now empty) line
               (indent-according-to-mode) (ultra-edit))
      (my/op beg end action))))

(defun my/op-to-eol (action)
  "Operate from point to end of line (vim `D' / `C')."
  (my/op (point) (line-end-position) action))

(defun my/op-to-buffer-end (action)
  "Operate linewise from point's line to end of buffer (vim `dG' / `cG' / `yG')."
  (my/op (line-beginning-position) (point-max) action))

(defun my/op-word (action &optional n)
  "Operate from point over N words (vim `dw' / `cw' / `yw')."
  (my/op (point) (save-excursion (forward-word (max 1 (or n 1))) (point)) action))

(defun my/op-selection (action)
  "Operate on the active region (vim visual `d' / `c' / `y'), then exit VISUAL."
  (if (use-region-p)
      (let ((beg (region-beginning)) (end (region-end)))
        (deactivate-mark)
        (my/op beg end action))
    (message "No selection")))

(defun my/delete-line (&optional n) "Cut N lines (vim `dd')." (interactive "p") (my/op-line 'delete n))
(defun my/change-line (&optional n) "Change N lines (vim `cc')." (interactive "p") (my/op-line 'change n))
(defun my/yank-line   (&optional n) "Copy N lines (vim `yy' / `Y')." (interactive "p") (my/op-line 'yank n))
(defun my/delete-to-eol () "Cut to end of line (vim `D')." (interactive) (my/op-to-eol 'delete))
(defun my/change-to-eol () "Change to end of line (vim `C')." (interactive) (my/op-to-eol 'change))
(defun my/delete-to-buffer-end () "Cut through end of buffer (vim `dG')." (interactive) (my/op-to-buffer-end 'delete))
(defun my/change-to-buffer-end () "Change through end of buffer (vim `cG')." (interactive) (my/op-to-buffer-end 'change))
(defun my/yank-to-buffer-end   () "Copy through end of buffer (vim `yG')." (interactive) (my/op-to-buffer-end 'yank))
(defun my/delete-word (&optional n) "Cut N words (vim `dw')." (interactive "p") (my/op-word 'delete n))
(defun my/change-word (&optional n) "Change N words (vim `cw')." (interactive "p") (my/op-word 'change n))
(defun my/yank-word   (&optional n) "Copy N words (vim `yw')." (interactive "p") (my/op-word 'yank n))
(defun my/delete-selection () "Cut the selection (vim visual `d')." (interactive) (my/op-selection 'delete))
(defun my/change-selection () "Change the selection (vim visual `c')." (interactive) (my/op-selection 'change))
(defun my/yank-selection   () "Copy the selection (vim visual `y')." (interactive) (my/op-selection 'yank))

;; ── Vim-style cut-char + paste (so `xp' swaps two letters) ──
;; Unlike d d / d s, `x' DOES use the kill-ring — that's what `p' pastes back.
(defun my/power-cut-char (&optional n)
  "Cut N characters at/after the cursor to the kill-ring (vim `x')."
  (interactive "p")
  (let ((n (max 1 (or n 1))))
    (kill-region (point) (min (point-max) (+ (point) n)))))

(defun my/power-paste-after ()
  "Paste the kill-ring text AFTER the character under the cursor (vim `p').
Leaves point on the pasted text, so `x p' swaps two letters."
  (interactive)
  (let ((text (ignore-errors (current-kill 0))))
    (if (not text)
        (message "Nothing to paste")
      (unless (eolp) (forward-char 1))
      (save-excursion (insert-for-yank text)))))

(defun my/power-paste-before ()
  "Paste the kill-ring text BEFORE the character under the cursor (vim `P')."
  (interactive)
  (let ((text (ignore-errors (current-kill 0))))
    (if (not text)
        (message "Nothing to paste")
      (save-excursion (insert-for-yank text)))))

;; ── Open a line and start typing (vim o / O) ───────────────
(defun my/power-open-below ()
  "Open a new (indented) line below and switch to EDIT (vim `o')."
  (interactive)
  (end-of-line)
  (newline-and-indent)
  (ultra-edit))

(defun my/power-open-above ()
  "Open a new (indented) line above and switch to EDIT (vim `O')."
  (interactive)
  (beginning-of-line)
  (newline)
  (forward-line -1)
  (indent-according-to-mode)
  (ultra-edit))

;; ── Vim text objects: change / delete inside / around ──────
;; `c i "' change inside quotes, `d i (' delete inside parens, `c a {' change
;; around braces, …  The operator (c|d) + scope (i|a) is the key sequence; the
;; delimiter is read next.  c = delete + drop into EDIT; d = delete, stay POWER.
(defvar my/text-object-pairs
  '((?\( ?\( . ?\)) (?\) ?\( . ?\)) (?b ?\( . ?\))   ; ( ) b -> parens
    (?\[ ?\[ . ?\]) (?\] ?\[ . ?\])                  ; [ ]   -> square
    (?\{ ?\{ . ?\}) (?\} ?\{ . ?\}) (?B ?\{ . ?\}))  ; { } B -> curly
  "Map a delimiter key to the (OPEN . CLOSE) bracket pair it selects.
Angle brackets < > are handled separately in `my/text-object-bounds' since
they aren't paren-syntax by default.")

(defun my/bounds-bracket (open close around)
  "Return (BEG . END) inside (or AROUND, incl. delimiters) the nearest enclosing
OPEN..CLOSE pair, or nil if there isn't one.  CLOSE is unused (forward-sexp
finds the match) but kept for clarity."
  (ignore close)
  (save-excursion
    (let (start)
      (catch 'done
        (while t
          (condition-case nil
              (progn (backward-up-list 1 t t)
                     (when (eq (char-after) open)
                       (setq start (point)) (throw 'done t)))
            (error (throw 'done nil)))))
      (when start
        (goto-char start)
        (forward-sexp 1)                       ; jump past the matching close
        (let ((o start) (c (1- (point))))
          (if around (cons o (1+ c)) (cons (1+ o) c)))))))

(defun my/bounds-quote (q around)
  "Return (BEG . END) inside (or AROUND) the quote pair Q enclosing point.
Uses the syntax parser when point is in a real string, else scans the line."
  (save-excursion
    (let ((ppss (syntax-ppss)))
      (if (and (nth 3 ppss) (eq (char-after (nth 8 ppss)) q))
          (let ((s (nth 8 ppss)))            ; start of the enclosing string
            (goto-char s) (forward-sexp 1)
            (if around (cons s (point)) (cons (1+ s) (1- (point)))))
        ;; Fallback: pair quotes left-to-right on the line, take the one at point.
        (let ((pt (point)) (eol (line-end-position)) positions)
          (goto-char (line-beginning-position))
          (while (search-forward (string q) eol t) (push (1- (point)) positions))
          (setq positions (nreverse positions))
          (let (result)
            (while (and (cdr positions) (not result))
              (let ((o (car positions)) (c (cadr positions)))
                (when (and (<= o pt) (<= pt (1+ c)))
                  (setq result (if around (cons o (1+ c)) (cons (1+ o) c))))
                (setq positions (cddr positions))))
            result))))))

(defun my/bounds-word (around)
  "Bounds of the word at point (vim `iw' / `aw').  AROUND adds trailing space."
  (let ((b (bounds-of-thing-at-point 'word)))
    (when b
      (if (not around)
          b
        (let ((end (cdr b)))
          (save-excursion
            (goto-char end)
            (when (looking-at "[ \t]+") (setq end (match-end 0))))
          (cons (car b) end))))))

(defun my/text-object-bounds (char around)
  "Return (BEG . END) of the CHAR text object around point, or nil."
  (cond
   ((eq char ?w) (my/bounds-word around))
   ((memq char '(?\" ?\' ?\`)) (my/bounds-quote char around))
   ;; < > aren't paren-syntax by default; lend them paren syntax for the lookup.
   ((memq char '(?< ?>))
    (with-syntax-table (let ((st (make-syntax-table (syntax-table))))
                         (modify-syntax-entry ?< "(>" st)
                         (modify-syntax-entry ?> ")<" st)
                         st)
      (my/bounds-bracket ?< ?> around)))
   (t (let ((pair (alist-get char my/text-object-pairs)))
        (and pair (my/bounds-bracket (car pair) (cdr pair) around))))))

(defun my/text-object-act (around action)
  "Read a delimiter, then apply ACTION to that text object.
AROUND includes the delimiters; ACTION is `change' / `delete' / `yank'.
Delimiters: \" ' ` quotes, ( [ { < brackets (+ b/B aliases), w word."
  (let* ((char (read-char (format "%s %s: "
                                  (pcase action (`change "change") (`yank "yank") (_ "delete"))
                                  (if around "around" "inside"))))
         (bounds (my/text-object-bounds char around)))
    (if (null bounds)
        (message "No matching %c" char)
      (my/op (car bounds) (cdr bounds) action))))

(defun my/change-inside () "vim `ci'." (interactive) (my/text-object-act nil 'change))
(defun my/change-around () "vim `ca'." (interactive) (my/text-object-act t   'change))
(defun my/delete-inside () "vim `di'." (interactive) (my/text-object-act nil 'delete))
(defun my/delete-around () "vim `da'." (interactive) (my/text-object-act t   'delete))
(defun my/yank-inside   () "vim `yi'." (interactive) (my/text-object-act nil 'yank))
(defun my/yank-around   () "vim `ya'." (interactive) (my/text-object-act t   'yank))

;; ── More vim motions ───────────────────────────────────────
(defun my/vim-word-forward (&optional n)
  "Move to the start of the next word (vim `w')."
  (interactive "^p")
  (dotimes (_ (max 1 (or n 1)))
    (skip-syntax-forward "w_") (skip-syntax-forward "^w_")))

(defun my/visual-beginning-of-buffer ()
  "Move VISUAL selection to the start of the buffer (vim visual `gg')."
  (interactive)
  (goto-char (point-min))
  (setq deactivate-mark nil))

(defun my/visual-end-of-buffer ()
  "Move VISUAL selection to the end of the buffer (vim visual `G')."
  (interactive)
  (goto-char (point-max))
  (setq deactivate-mark nil))

;; ── Block indent / outdent on a selection (vim visual > / <) ──
(defun my/visual-shift (n)
  "Shift every line touched by the region by N tab-widths, keeping the selection
so `>'/`<' (or Tab/S-Tab) repeat.  Works on whole lines regardless of where the
region starts/ends within them."
  (if (not (use-region-p))
      ;; no selection → just shift the current line (vim >> / <<)
      (indent-rigidly (line-beginning-position) (line-end-position) (* n tab-width))
    (let ((beg (save-excursion (goto-char (region-beginning)) (line-beginning-position)))
          (end (save-excursion (goto-char (region-end))
                               (if (and (bolp) (> (point) (region-beginning)))
                                   (point) (line-end-position)))))
      (let ((bm (copy-marker beg)) (em (copy-marker end t)))
        (indent-rigidly bm em (* n tab-width))
        (set-mark bm)
        (goto-char em)
        (set-marker bm nil) (set-marker em nil)
        (setq deactivate-mark nil)))))

(defun my/visual-indent  () "Indent the selection (vim visual `>')."  (interactive) (my/visual-shift 1))
(defun my/visual-outdent () "Outdent the selection (vim visual `<')." (interactive) (my/visual-shift -1))

(defun my/vim-find-char (backward till)
  "Jump to (or before, if TILL) the next/prev occurrence on the line of a read
character (vim `f' / `F' / `t' / `T')."
  (let ((c (char-to-string (read-char "char: ")))
        (bound (if backward (line-beginning-position) (line-end-position))))
    (if backward
        (when (search-backward c bound t) (when till (forward-char)))
      (forward-char)
      (if (search-forward c bound t)
          (progn (backward-char) (when till (backward-char)))
        (backward-char)))))
(defun my/vim-f () "vim `f'." (interactive) (my/vim-find-char nil nil))
(defun my/vim-F () "vim `F'." (interactive) (my/vim-find-char t   nil))
(defun my/vim-t () "vim `t'." (interactive) (my/vim-find-char nil t))
(defun my/vim-T () "vim `T'." (interactive) (my/vim-find-char t   t))

(defun my/vim-match-paren ()
  "Jump to the matching bracket (vim `%')."
  (interactive)
  (cond
   ((looking-at "\\s(")       (forward-sexp 1) (backward-char 1))
   ((looking-at "\\s)")       (forward-char 1) (backward-sexp 1))
   ((looking-back "\\s)" 1)   (backward-sexp 1))
   ((looking-back "\\s(" 1)   (backward-char 1) (forward-sexp 1) (backward-char 1))
   (t (ignore-errors (backward-up-list 1 t t)))))

(defun my/scroll-half-down () "Half page down (vim C-d)." (interactive)
  (scroll-up-command (max 1 (/ (window-body-height) 2))))
(defun my/scroll-half-up () "Half page up (vim C-u)." (interactive)
  (scroll-down-command (max 1 (/ (window-body-height) 2))))

;; ── Insert-entry variants (vim I / A) ──────────────────────
(defun my/vim-insert-bol () "Insert at first non-blank (vim `I')." (interactive)
  (back-to-indentation) (ultra-edit))
(defun my/vim-append-eol () "Append at end of line (vim `A')." (interactive)
  (end-of-line) (ultra-edit))

;; ── Small edits ────────────────────────────────────────────
(defun my/vim-replace-char ()
  "Replace the character under the cursor with a read char (vim `r')."
  (interactive)
  (let ((c (read-char "replace with: ")))
    (unless (eolp) (delete-char 1) (insert-char c) (backward-char))))

(defun my/vim-toggle-case (&optional n)
  "Toggle case of N characters and advance (vim `~')."
  (interactive "p")
  (dotimes (_ (max 1 (or n 1)))
    (unless (eolp)
      (let ((c (char-after)))
        (delete-char 1)
        (insert-char (if (eq (upcase c) c) (downcase c) (upcase c)))))))

(defun my/vim-join-line (&optional n)
  "Join the next N lines onto this one (vim `J')."
  (interactive "p")
  (dotimes (_ (max 1 (or n 1))) (join-line 1)))

(defun my/vim-indent-line (&optional n)
  "Indent the line by one tab-width (vim `>>')."
  (interactive "p")
  (indent-rigidly (line-beginning-position) (line-end-position)
                  (* (max 1 (or n 1)) tab-width)))
(defun my/vim-outdent-line (&optional n)
  "Outdent the line by one tab-width (vim `<<')."
  (interactive "p")
  (indent-rigidly (line-beginning-position) (line-end-position)
                  (- (* (max 1 (or n 1)) tab-width))))

;; ── Search (vim / ? n N *) ─────────────────────────────────
(defun my/search-next () "Repeat the last search forward (vim `n')." (interactive)
  (when search-ring (search-forward (car search-ring) nil t)))
(defun my/search-prev () "Repeat the last search backward (vim `N')." (interactive)
  (when search-ring (search-backward (car search-ring) nil t)))
(defun my/search-word-at-point ()
  "Search forward for the word under the cursor (vim `*')."
  (interactive)
  (let ((w (thing-at-point 'word t)))
    (when w
      (add-to-history 'search-ring w)
      (forward-word) (search-forward w nil t) (backward-word))))

;; ── Marks (vim m / `) via point registers ──────────────────
(defun my/vim-set-mark () "Save point to a register (vim `m')." (interactive)
  (point-to-register (read-char "set mark: ")))
(defun my/vim-goto-mark () "Jump to a saved register (vim backtick)." (interactive)
  (jump-to-register (read-char "go to mark: ")))

;; (a) to append
(defun ultra-power-append ()
  "Move forward one character and switch to EDIT (yin) mode.
If at the end of the line, switch to EDIT mode instantly without moving."
  (interactive)
  (unless (eolp)
    (forward-char 1))
  (ultra-edit))
;; ─────────────────────

;; :q — close + kill, last window returns to a fresh dashboard
(defun ultra--real-window-p (win)
  "Non-nil if WIN is an ordinary content window.
Excludes the minibuffer, Emacs side windows, hidden \" *internal*\" buffers,
and the Treemacs sidebar — so they don't count toward \"last window\"."
  (and (not (window-minibuffer-p win))
       (not (window-parameter win 'window-side))
       (not (string-prefix-p " " (buffer-name (window-buffer win))))
       (not (with-current-buffer (window-buffer win)
              (derived-mode-p 'treemacs-mode)))))

(defun ultra--buffer-real-window-count (buffer)
  "Return the number of ordinary windows currently showing BUFFER."
  (length (seq-filter (lambda (win)
                        (and (eq (window-buffer win) buffer)
                             (ultra--real-window-p win)))
                      (window-list))))

(defun ultra-power-quit ()
  "Vim-style :q — close the current window and KILL its buffer so nothing
lingers in the background.  If it's the last ordinary window, rebuild a fresh
dashboard instead of leaving an empty frame.  So you can :q out of everything
and land on a clean home page (then `SPC h r' to refresh)."
  (interactive)
  (let ((buf (current-buffer)))
    (if (> (length (seq-filter #'ultra--real-window-p (window-list))) 1)
        ;; A split is open → drop this pane, then kill the buffer it showed.
        (let ((kill-after-close (= (ultra--buffer-real-window-count buf) 1)))
          (delete-window)
          (when (and kill-after-close
                     (buffer-live-p buf))
                 (kill-buffer buf)))
      ;; Last pane → fresh dashboard, then kill what we came from.
      (progn (my/dashboard-open)
             (unless (eq buf (current-buffer))
               (when (buffer-live-p buf) (kill-buffer buf)))))))

;; These dynamic vars live in ex-commands.el; declare them special here so the
;; `let' in the prompt binds them dynamically (not lexically) for the parser.
(defvar ultra-ex--vbeg)
(defvar ultra-ex--vend)

;; colon prompt input like vim — parsed + dispatched by the ex-command engine
;; (modules/ex-commands.el).  With a selection active, the prompt pre-fills the
;; `'<,'>' visual range, exactly like vim.
(defun ultra-power-colon-prompt ()
  "Read a vim-style `:' command in POWER mode and run it via `ultra-ex-execute'."
  (interactive)
  (let* ((region (when (region-active-p)
                   (cons (line-number-at-pos (region-beginning))
                         (line-number-at-pos (region-end)))))
         (ultra-ex--vbeg (car region))
         (ultra-ex--vend (cdr region))
         (input (read-from-minibuffer "☯ YANG : " (if region "'<,'>" ""))))
    (when (region-active-p) (deactivate-mark))
    (condition-case err
        (unless (string-empty-p (string-trim input))
          (ultra-ex-execute input))
      (user-error (message "%s" (error-message-string err)))
      (error (message "Ex error: %s" (error-message-string err))))))


;; Press escape to cancel any auto complete or snippet
(defun my/ultra-power-hard-cleanup ()
  "Completely cancel active snippets, close popups, and clear highlights."
  ;; 1. Hard exit all active snippet fields, wiping their state
  (when (bound-and-true-p yas--active-snippets)
    (yas-exit-all-snippets))

  ;; 2. Slam the door on active Company popups/ghost text
  (when (bound-and-true-p company-backend)
    (company-abort))

  ;; 3. Wipe native Emacs search highlights instantly
  (when (bound-and-true-p lazy-highlight-cleanup)
    (lazy-highlight-cleanup))
  (when (fboundp 'isearch-clean-overlays)
    (isearch-clean-overlays)))


(provide 'yang-power-mode)
;;; yang-power-mode.el ends here
