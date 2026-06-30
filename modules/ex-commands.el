;;; ex-commands.el --- Vim/Neovim `:' ex-command engine for POWER mode  -*- lexical-binding: t; -*-
;;; Commentary:
;; The `:' prompt in POWER (yang) mode dispatches here.  `ultra-ex-execute' parses
;; a leading RANGE (addresses + offsets) then looks the command up in
;; `ultra-ex-commands' (vim-style abbreviations) and runs its handler.
;;
;; Coverage is rolled out in sections — see docs/ex-commands-plan.org.  This file
;; is Foundation + Section 1: the range grammar and the core line operators
;; (d y put m t/copy j > < print/number, line-jump, mark, :g/:v global, and the
;; write/quit family).  Patterns (:s, :sort, vim-regex) and the rest come next.
;;
;; Registers: an operator with no register uses the kill-ring (so POWER `p' pastes
;; it); `:d x' / `:y x' / `:put x' use the named Emacs register x.  Marks `'x' read
;; the point-registers set by `m{char}' / `:mark', so the two share one namespace.
;;; Code:

(require 'cl-lib)
(require 'hideshow)
(require 'outline)
(require 'seq)
(require 'subr-x)

(defvar ultra-ex--vbeg nil "Captured first line of the visual range for `'<'.")
(defvar ultra-ex--vend nil "Captured last line of the visual range for `'>'.")
(defvar ultra-ex--had-range nil "Non-nil when the user typed an explicit range.")

;; ─────────────────────────────────────────────────────────────
;; Line helpers (all addresses are 1-based line numbers)
;; ─────────────────────────────────────────────────────────────
(defun ultra-ex--goto-line (line)
  "Move point to the start of LINE."
  (goto-char (point-min))
  (forward-line (1- (max 1 line))))

(defun ultra-ex--bol (line)
  "Buffer position at the beginning of LINE."
  (save-excursion (ultra-ex--goto-line line) (line-beginning-position)))

(defun ultra-ex--eol+1 (line)
  "Buffer position just past LINE's newline (start of LINE+1, or point-max)."
  (save-excursion (goto-char (point-min)) (forward-line line) (point)))

(defun ultra-ex--eol (line)
  "Buffer position at the end of LINE (before its newline)."
  (save-excursion (ultra-ex--goto-line line) (line-end-position)))

(defun ultra-ex--first-nonblank ()
  "Put point on the first non-blank of its line (vim leaves it there)."
  (back-to-indentation))

(defun ultra-ex--last-line ()
  "Number of the last real line (a trailing newline is not a phantom line, vim-style)."
  (save-excursion
    (goto-char (point-max))
    (if (and (bolp) (> (point) (point-min)))
        (1- (line-number-at-pos))
      (line-number-at-pos))))

(defun ultra-ex--mark-line (char)
  "Line number of mark CHAR, or the visual ends for `<' / `>'."
  (cond
   ((and (eq char ?<) ultra-ex--vbeg) ultra-ex--vbeg)
   ((and (eq char ?>) ultra-ex--vend) ultra-ex--vend)
   ((and (eq char ?<) (region-active-p)) (line-number-at-pos (region-beginning)))
   ((and (eq char ?>) (region-active-p)) (line-number-at-pos (region-end)))
   (t (let ((r (get-register char)))
        (cond ((markerp r) (line-number-at-pos (marker-position r)))
              ((integerp r) (line-number-at-pos r))
              (t (user-error "No mark `%c'" char)))))))

(defun ultra-ex--search-line (pat forward)
  "Line number of the next (FORWARD) or previous line matching PAT."
  (when (or (null pat) (string-empty-p pat))
    (setq pat (car-safe regexp-search-ring)))
  (unless pat (user-error "No previous search pattern"))
  (save-excursion
    (if forward
        (progn (end-of-line)
               (if (re-search-forward pat nil t) (line-number-at-pos)
                 (user-error "Pattern not found: %s" pat)))
      (beginning-of-line)
      (if (re-search-backward pat nil t) (line-number-at-pos)
        (user-error "Pattern not found: %s" pat)))))

(defun ultra-ex--read-until (str pos delim)
  "Read STR from POS up to an unescaped DELIM.
Return (PATTERN . NEWPOS).  `\\DELIM' yields a literal DELIM; any other
backslash escape is preserved (so Emacs regex escapes survive)."
  (let ((len (length str)) (out "") (done nil))
    (while (and (< pos len) (not done))
      (let ((c (aref str pos)))
        (cond
         ((eq c ?\\)
          (let ((nx (and (< (1+ pos) len) (aref str (1+ pos)))))
            (cond ((null nx) (setq out (concat out "\\")) (setq pos (1+ pos)))
                  ((eq nx delim) (setq out (concat out (char-to-string delim))) (setq pos (+ pos 2)))
                  (t (setq out (concat out "\\" (char-to-string nx))) (setq pos (+ pos 2))))))
         ((eq c delim) (setq done t) (setq pos (1+ pos)))
         (t (setq out (concat out (char-to-string c))) (setq pos (1+ pos))))))
    (cons out pos)))

;; ─────────────────────────────────────────────────────────────
;; Address + range parser
;; ─────────────────────────────────────────────────────────────
(defun ultra-ex--parse-address (str pos)
  "Parse one ex address in STR at POS.  Return (LINE . NEWPOS) or nil."
  (let ((len (length str)) line)
    (while (and (< pos len) (memq (aref str pos) '(?\s ?\t))) (setq pos (1+ pos)))
    (when (< pos len)
      (let ((c (aref str pos)))
        (cond
         ((eq c ?.) (setq line (line-number-at-pos)) (setq pos (1+ pos)))
         ((eq c ?$) (setq line (ultra-ex--last-line)) (setq pos (1+ pos)))
         ((and (>= c ?0) (<= c ?9))
          (let ((start pos))
            (while (and (< pos len) (>= (aref str pos) ?0) (<= (aref str pos) ?9))
              (setq pos (1+ pos)))
            (setq line (string-to-number (substring str start pos)))))
         ((eq c ?')
          (setq pos (1+ pos))
          (when (< pos len)
            (setq line (ultra-ex--mark-line (aref str pos)))
            (setq pos (1+ pos))))
         ((eq c ?/)
          (let ((pr (ultra-ex--read-until str (1+ pos) ?/)))
            (setq line (ultra-ex--search-line (ultra-ex--vim-regex (car pr)) t)) (setq pos (cdr pr))))
         ((eq c ??)
          (let ((pr (ultra-ex--read-until str (1+ pos) ??)))
            (setq line (ultra-ex--search-line (ultra-ex--vim-regex (car pr)) nil)) (setq pos (cdr pr))))
         ((eq c ?\\)
          (when (< (1+ pos) len)
            (let ((d (aref str (1+ pos))))
              (setq pos (+ pos 2))
              (setq line (ultra-ex--search-line (car-safe regexp-search-ring) (eq d ?/)))))))))
    ;; trailing +N / -N offsets (repeatable); bare +/- with no base = current line ±1
    (while (progn
             (while (and (< pos len) (memq (aref str pos) '(?\s ?\t))) (setq pos (1+ pos)))
             (and (< pos len) (memq (aref str pos) '(?+ ?-))))
      (unless line (setq line (line-number-at-pos)))
      (let ((sign (if (eq (aref str pos) ?+) 1 -1)) (start (1+ pos)))
        (setq pos (1+ pos))
        (while (and (< pos len) (>= (aref str pos) ?0) (<= (aref str pos) ?9)) (setq pos (1+ pos)))
        (let ((n (if (> pos start) (string-to-number (substring str start pos)) 1)))
          (setq line (+ line (* sign n))))))
    (when line (cons line pos))))

(defun ultra-ex--parse-range (str)
  "Parse a leading range in STR.  Return (BEG END REST HAD-RANGE)."
  (let ((len (length str)) (pos 0) beg end (had nil))
    (cond
     ((and (> len 0) (eq (aref str 0) ?%))
      (setq beg 1 end (ultra-ex--last-line) pos 1 had t))
     ((and (> len 0) (eq (aref str 0) ?*))
      (setq beg (or ultra-ex--vbeg 1) end (or ultra-ex--vend 1) pos 1 had t))
     (t
      (let ((a (ultra-ex--parse-address str 0)))
        (when a
          (setq beg (car a) end (car a) pos (cdr a) had t)
          (while (and (< pos len) (memq (aref str pos) '(?\s ?\t))) (setq pos (1+ pos)))
          (when (and (< pos len) (memq (aref str pos) '(?, ?\;)))
            (let ((sep (aref str pos)))
              (setq pos (1+ pos))
              (let ((b (if (eq sep ?\;)
                           (save-excursion (ultra-ex--goto-line beg)
                                           (ultra-ex--parse-address str pos))
                         (ultra-ex--parse-address str pos))))
                (when b (setq end (car b) pos (cdr b))))))))))
    (list beg end (substring str pos) had)))

(defun ultra-ex--split-cmd (rest)
  "Split REST into (NAME BANG ARGS): the command word, a `!' force flag, and args."
  (let* ((s (string-trim-left rest)) (len (length s)) (pos 0) name bang)
    (cond
     ((zerop len) (setq name ""))
     ((let ((c (aref s 0))) (or (and (>= c ?a) (<= c ?z)) (and (>= c ?A) (<= c ?Z))))
      (while (and (< pos len)
                  (let ((c (aref s pos))) (or (and (>= c ?a) (<= c ?z)) (and (>= c ?A) (<= c ?Z)))))
        (setq pos (1+ pos)))
      (setq name (substring s 0 pos)))
     ((memq (aref s 0) '(?> ?<))
      (let ((c (aref s 0)))
        (while (and (< pos len) (eq (aref s pos) c)) (setq pos (1+ pos)))
        (setq name (substring s 0 pos))))
     (t (setq name (substring s 0 1) pos 1)))
    (when (and (< pos len) (eq (aref s pos) ?!)) (setq bang t) (setq pos (1+ pos)))
    (list name bang (string-trim-left (substring s pos)))))

(defun ultra-ex--lookup (name)
  "Resolve a (possibly abbreviated) command NAME to its handler, vim-style."
  (let ((nm (downcase name)) hit)
    (dolist (e ultra-ex-commands)
      (when (and (not hit)
                 (>= (length nm) (length (nth 1 e)))
                 (string-prefix-p nm (nth 0 e)))
        (setq hit (nth 2 e))))
    hit))

;; ─────────────────────────────────────────────────────────────
;; Register / count helpers
;; ─────────────────────────────────────────────────────────────
(defun ultra-ex--reg+count (args)
  "Parse a trailing \"[reg] [count]\" from ARGS.  Return (REG . COUNT)."
  (let ((s (string-trim args)) reg count)
    (when (and (> (length s) 0)
               (let ((c (aref s 0))) (or (and (>= c ?a) (<= c ?z)) (and (>= c ?A) (<= c ?Z)))))
      (setq reg (aref s 0) s (string-trim (substring s 1))))
    (when (string-match "\\`\\([0-9]+\\)" s)
      (setq count (string-to-number (match-string 1 s))))
    (cons reg count)))

(defun ultra-ex--register-text (reg)
  "Text to paste from REG (a char) or, when nil/unset, the kill-ring head."
  (let ((v (and reg (characterp reg) (get-register reg))))
    (cond ((stringp v) v)
          ((and (consp v) (stringp (car v))) (car v))
          (t (ignore-errors (current-kill 0))))))

;; ─────────────────────────────────────────────────────────────
;; Command handlers  (BEG END are resolved line numbers; ARGS string; BANG bool)
;; ─────────────────────────────────────────────────────────────
(defun ultra-ex-cmd-delete (beg end args _bang)
  "=:[range]d[elete] [x] [count]= — cut lines (to register X, else kill-ring)."
  (let* ((rc (ultra-ex--reg+count args)) (reg (car rc)) (count (cdr rc)))
    (when count (setq beg end end (+ end count -1)))
    (let ((b (ultra-ex--bol beg)) (e (ultra-ex--eol+1 end)))
      (if reg (copy-to-register reg b e t) (kill-region b e)))
    (ultra-ex--goto-line (min beg (line-number-at-pos (point-max))))
    (ultra-ex--first-nonblank)))

(defun ultra-ex-cmd-yank (beg end args _bang)
  "=:[range]y[ank] [x] [count]= — copy lines (to register X, else kill-ring)."
  (let* ((rc (ultra-ex--reg+count args)) (reg (car rc)) (count (cdr rc)))
    (when count (setq beg end end (+ end count -1)))
    (let ((b (ultra-ex--bol beg)) (e (ultra-ex--eol+1 end)))
      (if reg (copy-to-register reg b e) (kill-ring-save b e)))))

(defun ultra-ex-cmd-put (_beg end args _bang)
  "=:[line]pu[t] [x]= — paste register/kill-ring linewise after END (0 = above top)."
  (let* ((s (string-trim args))
         (reg (and (> (length s) 0) (aref s 0)))
         (text (ultra-ex--register-text reg)))
    (unless text (user-error "Nothing to put"))
    (unless (string-suffix-p "\n" text) (setq text (concat text "\n")))
    (goto-char (if (= end 0) (point-min) (ultra-ex--eol+1 end)))
    (let ((start (point)))
      (insert text)
      (goto-char start)
      (forward-line (max 0 (1- (with-temp-buffer (insert text) (count-lines (point-min) (point-max))))))
      (ultra-ex--first-nonblank))))

(defun ultra-ex--move-or-copy (beg end args copy)
  "Shared engine for =:m= (COPY nil) and =:t/:co= (COPY t)."
  (let* ((dest (ultra-ex--parse-address (string-trim args) 0))
         (destline (if dest (car dest) (user-error "Destination address required")))
         (b (ultra-ex--bol beg)) (e (ultra-ex--eol+1 end))
         (text (buffer-substring b e)))
    (unless (string-suffix-p "\n" text) (setq text (concat text "\n")))
    (when (and (not copy) (>= destline beg) (<= destline end))
      (user-error "Cannot move lines into themselves"))
    (let ((m (copy-marker (if (= destline 0) (point-min) (ultra-ex--eol+1 destline)))))
      (unless copy (delete-region b e))
      (goto-char m)
      (unless (bolp) (insert "\n"))
      (save-excursion (insert text))
      (set-marker m nil)
      (ultra-ex--first-nonblank))))

(defun ultra-ex-cmd-move (beg end args _bang) "=:[range]m[ove] {addr}=."
  (ultra-ex--move-or-copy beg end args nil))
(defun ultra-ex-cmd-copy (beg end args _bang) "=:[range]co[py]/:t {addr}=."
  (ultra-ex--move-or-copy beg end args t))

(defun ultra-ex-cmd-join (beg end args bang)
  "=:[range]j[oin][!]= — join lines (BANG = no space fixup)."
  (let* ((rc (ultra-ex--reg+count args)) (count (cdr rc)))
    (when (and count (= beg end)) (setq end (+ beg count -1)))
    (when (= beg end) (setq end (1+ beg)))
    (ultra-ex--goto-line beg)
    (dotimes (_ (- end beg))
      (if bang (progn (end-of-line) (unless (eobp) (delete-char 1)))
        (join-line 1)))
    (ultra-ex--first-nonblank)))

(defun ultra-ex-cmd-shift (beg end times)
  "Indent lines BEG..END by TIMES * `tab-width' (negative outdents)."
  (indent-rigidly (ultra-ex--bol beg) (ultra-ex--eol+1 end) (* times tab-width))
  (ultra-ex--goto-line end) (ultra-ex--first-nonblank))

(defun ultra-ex-cmd-print (beg end _args _bang &optional numbered)
  "=:[range]p[rint]= / =:nu[mber]= — echo the lines (NUMBERED prefixes line #s)."
  (let ((out '()) (l beg))
    (while (<= l end)
      (push (concat (if numbered (format "%4d  " l) "")
                    (buffer-substring (ultra-ex--bol l) (ultra-ex--eol l)))
            out)
      (setq l (1+ l)))
    (message "%s" (string-join (nreverse out) "\n"))
    (ultra-ex--goto-line end)))
(defun ultra-ex-cmd-number (beg end args bang) "=:nu[mber]=."
  (ultra-ex-cmd-print beg end args bang t))

(defun ultra-ex-cmd-global (beg end args bang)
  "=:[range]g[lobal]/pat/cmd= — run ex CMD on each matching line (BANG inverts)."
  (let ((b (if ultra-ex--had-range beg 1))
        (e (if ultra-ex--had-range end (ultra-ex--last-line)))
        (delim (and (> (length args) 0) (aref args 0))))
    (unless delim (user-error "Global requires /pattern/"))
    (let* ((pr (ultra-ex--read-until args 1 delim))
           (pat (car pr)) (cmd (string-trim (substring args (cdr pr))))
           (markers '()))
      (when (string-empty-p cmd) (setq cmd "p"))
      (setq pat (if (string-empty-p pat) (or (car-safe regexp-search-ring) "")
                  (ultra-ex--vim-regex pat)))
      (save-excursion
        (ultra-ex--goto-line b)
        (let ((go t))
          (while (and go (<= (line-number-at-pos) e))
            (let ((found (save-excursion (beginning-of-line)
                                         (re-search-forward pat (line-end-position) t))))
              (when (if bang (not found) found)
                (push (copy-marker (line-beginning-position)) markers)))
            (if (eobp) (setq go nil) (forward-line 1)))))
      (setq markers (nreverse markers))
      (dolist (m markers)
        (when (marker-buffer m)
          (goto-char m)
          (ultra-ex-execute cmd)))
      (mapc (lambda (m) (set-marker m nil)) markers))))

(defun ultra-ex-cmd-vglobal (beg end args bang)
  "=:v[global]/pat/cmd= — run CMD on each line NOT matching (= =:g!=)."
  (ultra-ex-cmd-global beg end args (not bang)))

;; ── vim → Emacs regex translation (feeds :s, :g, and /addr/) ──
;; Emacs and vim share `\\(' groups, `\\|' alt, `\\{' bounds, `\\<\\>' word
;; boundaries, and bare `* . ^ $ [ ]'.  The real differences we translate:
;;   • `\\+'/`\\?' (vim one/zero-or-more)  ↔  Emacs bare `+'/`?'  (swapped)
;;   • very-magic `\\v` makes ( ) + ? { } | special without a backslash
;;   • char classes \\d \\w \\s \\a \\l \\u (+ upper-case negations)
;;   • `\\=' → `\\?',  `\\V' very-nomagic = literal
;; Known gaps (documented in the roadmap): \\zs \\ze (dropped — no Emacs lookaround).
(defun ultra-ex--vim-char (c magic)
  "Translate a BARE (non-backslash) char C under MAGIC level to Emacs regex."
  (cond
   ((eq magic 'very-magic)
    (cond ((eq c ?\() "\\(") ((eq c ?\)) "\\)") ((eq c ?|) "\\|")
          ((eq c ?{) "\\{") ((eq c ?}) "\\}")
          (t (string c))))
   ((eq magic 'magic)
    (cond ((eq c ?+) "\\+") ((eq c ??) "\\?")
          (t (string c))))
   ((eq magic 'nomagic)
    (cond ((memq c '(?. ?* ?+ ?? ?\[ ?\])) (concat "\\" (string c)))
          (t (string c))))
   ((eq magic 'very-nomagic) (regexp-quote (string c)))
   (t (string c))))

(defun ultra-ex--vim-escape (n magic)
  "Translate a vim escape `\\N' (N is the char after backslash) under MAGIC."
  (cond
   ((eq n ?d) "[0-9]") ((eq n ?D) "[^0-9]")
   ((eq n ?w) "[0-9A-Za-z_]") ((eq n ?W) "[^0-9A-Za-z_]")
   ((eq n ?s) "[ \t]") ((eq n ?S) "[^ \t]")
   ((eq n ?a) "[A-Za-z]") ((eq n ?A) "[^A-Za-z]")
   ((eq n ?l) "[a-z]") ((eq n ?u) "[A-Z]") ((eq n ?x) "[0-9A-Fa-f]")
   ((eq n ?=) "?")
   ((eq n ?t) "\t") ((eq n ?n) "\n") ((eq n ?r) "\r")
   ((eq n ?<) "\\<") ((eq n ?>) "\\>")
   ((memq n '(?+ ??)) (if (eq magic 'very-magic) (concat "\\" (string n)) (string n)))
   ((memq n '(?\( ?\) ?| ?{ ?})) (if (eq magic 'very-magic) (string n) (concat "\\" (string n))))
   ((eq n ?*) "\\*")
   ((eq n ?.) "\\.")
   ((and (>= n ?1) (<= n ?9)) (concat "\\" (string n)))
   (t (concat "\\" (string n)))))

(defun ultra-ex--vim-regex (re)
  "Translate vim regex RE to an Emacs regex (magic / \\v / \\V / char classes)."
  (let ((len (length re)) (i 0) (out "") (magic 'magic))
    (while (< i len)
      (let ((c (aref re i)))
        (if (eq c ?\\)
            (let ((n (and (< (1+ i) len) (aref re (1+ i)))))
              (cond
               ((null n) (setq out (concat out "\\\\")) (setq i (1+ i)))
               ((and (eq n ?z) (< (+ i 2) len) (memq (aref re (+ i 2)) '(?s ?e)))
                (setq i (+ i 3)))                                  ; \zs \ze → drop
               ((eq n ?v) (setq magic 'very-magic) (setq i (+ i 2)))
               ((eq n ?V) (setq magic 'very-nomagic) (setq i (+ i 2)))
               ((eq n ?m) (setq magic 'magic) (setq i (+ i 2)))
               ((eq n ?M) (setq magic 'nomagic) (setq i (+ i 2)))
               (t (setq out (concat out (ultra-ex--vim-escape n magic))) (setq i (+ i 2)))))
          (setq out (concat out (ultra-ex--vim-char c magic)))
          (setq i (1+ i)))))
    out))

(defun ultra-ex--vim-replacement (vrep)
  "Parse a vim :s replacement VREP into an op-list for `ultra-ex--apply-rep'.
Ops: (lit . STRING), (grp . N) (N=0 → whole match), (case . CHAR) for u l U L E.
vim `&'→whole match, `\\1'..`\\9' groups, `\\u\\U\\l\\L\\E' case, `\\r'→newline."
  (let ((len (length vrep)) (i 0) (ops '()) (lit ""))
    (cl-flet ((flush () (when (> (length lit) 0) (push (cons 'lit lit) ops) (setq lit ""))))
      (while (< i len)
        (let ((c (aref vrep i)))
          (cond
           ((eq c ?&) (flush) (push (cons 'grp 0) ops) (setq i (1+ i)))
           ((eq c ?\\)
            (let ((n (and (< (1+ i) len) (aref vrep (1+ i)))))
              (cond
               ((null n) (setq lit (concat lit "\\")) (setq i (1+ i)))
               ((and (>= n ?0) (<= n ?9)) (flush) (push (cons 'grp (- n ?0)) ops) (setq i (+ i 2)))
               ((memq n '(?u ?l ?U ?L)) (flush) (push (cons 'case n) ops) (setq i (+ i 2)))
               ((memq n '(?e ?E)) (flush) (push (cons 'case ?E) ops) (setq i (+ i 2)))
               ((eq n ?&) (setq lit (concat lit "&")) (setq i (+ i 2)))
               ((eq n ?r) (setq lit (concat lit "\n")) (setq i (+ i 2)))
               ((eq n ?n) (setq lit (concat lit "\n")) (setq i (+ i 2)))
               ((eq n ?t) (setq lit (concat lit "\t")) (setq i (+ i 2)))
               ((eq n ?\\) (setq lit (concat lit "\\")) (setq i (+ i 2)))
               (t (setq lit (concat lit (char-to-string n))) (setq i (+ i 2))))))
           (t (setq lit (concat lit (char-to-string c))) (setq i (1+ i))))))
      (flush))
    (nreverse ops)))

(defun ultra-ex--apply-rep (ops)
  "Build the replacement string from OPS against the current match data.
Honors vim case escapes: \\u/\\l affect the next char, \\U/\\L a run until \\E."
  (let ((out "") (one nil) (span nil))
    (dolist (op ops)
      (if (eq (car op) 'case)
          (pcase (cdr op)
            (?u (setq one 'up)) (?l (setq one 'down))
            (?U (setq span 'up)) (?L (setq span 'down)) (?E (setq span nil)))
        (let ((str (if (eq (car op) 'grp) (or (match-string (cdr op)) "") (cdr op))))
          (dotimes (k (length str))
            (let ((c (aref str k)))
              (cond (one  (setq c (if (eq one 'up) (upcase c) (downcase c))) (setq one nil))
                    (span (setq c (if (eq span 'up) (upcase c) (downcase c)))))
              (setq out (concat out (char-to-string c))))))))
    out))

;; ── :substitute ──
(defvar ultra-ex--last-sub nil
  "Plist (:pat VIMPAT :rep VIMREP :flags STR) of the last `:s' — for `:s'/`:&'.")

(defun ultra-ex--parse-sflags (tail)
  "Split TAIL into (FLAGS . COUNT) for `:s'."
  (let ((flags "") (i 0) (count nil))
    (while (and (< i (length tail)) (memq (aref tail i) '(?g ?i ?I ?c ?n ?e ?& ?r ?p ?\# ?l)))
      (setq flags (concat flags (char-to-string (aref tail i))) i (1+ i)))
    (let ((rest (string-trim (substring tail i))))
      (when (string-match "\\`\\([0-9]+\\)" rest) (setq count (string-to-number (match-string 1 rest)))))
    (cons flags count)))

(defun ultra-ex--sub-on-line (pat ops global count-only)
  "Replace PAT with the OPS replacement on the current line.  Return match count.
GLOBAL replaces every match on the line; otherwise only the first.  COUNT-ONLY
tallies without changing text."
  (let ((count 0) (eol (copy-marker (line-end-position) t)) (prev -1) (stop nil))
    (goto-char (line-beginning-position))
    (while (and (not stop) (re-search-forward pat eol t))
      (let ((mb (match-beginning 0)) (me (match-end 0)))
        (cond
         ((and (= mb me) (= mb prev))
          (if (>= (point) eol) (setq stop t) (forward-char 1)))
         (t
          (setq prev mb)
          (unless count-only
            (replace-match (ultra-ex--apply-rep ops) t t))  ; compute before edit; insert literal
          (setq count (1+ count))
          (when (= mb me) (if (>= (point) eol) (setq stop t) (forward-char 1)))
          (unless global (setq stop t))))))
    (set-marker eol nil)
    count))

(defun ultra-ex-cmd-substitute (beg end args _bang)
  "=:[range]s[ubstitute]/pat/rep/[flags] [count]= — vim substitute."
  (let* ((s (string-trim-left args)) vpat vrep fc flags count)
    (if (or (string-empty-p s)
            (let ((c (aref s 0)))
              (or (= c ?\s) (and (>= c ?a) (<= c ?z)) (and (>= c ?A) (<= c ?Z)) (and (>= c ?0) (<= c ?9)))))
        ;; no delimiter → repeat the last substitute (optional flags follow)
        (progn
          (unless ultra-ex--last-sub (user-error "No previous substitute"))
          (setq vpat (plist-get ultra-ex--last-sub :pat)
                vrep (plist-get ultra-ex--last-sub :rep)
                fc   (ultra-ex--parse-sflags (string-trim s))))
      (let* ((delim (aref s 0))
             (p1 (ultra-ex--read-until s 1 delim))
             (p2 (ultra-ex--read-until s (cdr p1) delim)))
        (setq vpat (car p1) vrep (car p2)
              fc (ultra-ex--parse-sflags (string-trim (substring s (cdr p2)))))
        (when (and (string= vrep "~") ultra-ex--last-sub)
          (setq vrep (or (plist-get ultra-ex--last-sub :rep) "")))
        (when (string-empty-p vpat)
          (setq vpat (or (plist-get ultra-ex--last-sub :pat) "")))))
    (setq flags (car fc) count (cdr fc))
    (setq ultra-ex--last-sub (list :pat vpat :rep vrep :flags flags))
    (when (string-empty-p vpat)
      (setq vpat (or (car-safe regexp-search-ring) (user-error "No previous pattern"))))
    (let* ((epat (ultra-ex--vim-regex vpat))
           (ops (ultra-ex--vim-replacement vrep))
           (global (and (string-search "g" flags) t))
           (confirm (and (string-search "c" flags) t))
           (count-only (and (string-search "n" flags) t))
           (case-fold-search (cond ((string-search "i" flags) t) (t nil)))
           (total 0) (lines 0))
      (when count (setq beg end end (+ end count -1)))
      (setq end (min end (ultra-ex--last-line)))
      (if confirm
          (perform-replace epat (cons (lambda (data _c) (ultra-ex--apply-rep data)) ops)
                           t t nil nil nil
                           (ultra-ex--bol beg) (ultra-ex--eol+1 end))
        (save-excursion
          (let ((ln beg))
            (while (<= ln end)
              (ultra-ex--goto-line ln)
              (let ((n (ultra-ex--sub-on-line epat ops global count-only)))
                (when (> n 0) (setq total (+ total n) lines (1+ lines))))
              (setq ln (1+ ln)))))
        (cond
         (count-only (message "%d matches on %d lines" total lines))
         ((zerop total) (unless (string-search "e" flags) (message "Pattern not found: %s" vpat)))
         (t (message "%d substitution%s on %d line%s"
                     total (if (= total 1) "" "s") lines (if (= lines 1) "" "s"))))))))

(defun ultra-ex-cmd-amp (beg end args _bang)
  "=:&= repeat last substitute (=:&&= keeps its flags)."
  (unless ultra-ex--last-sub (user-error "No previous substitute"))
  (ultra-ex-cmd-substitute
   beg end
   (if (string-prefix-p "&" (string-trim-left args))
       (concat " " (plist-get ultra-ex--last-sub :flags)) "")
   nil))

;; ── :sort ──
(defun ultra-ex--delete-adjacent-dups ()
  "Within the current narrowing, delete lines equal to the line above."
  (goto-char (point-min))
  (let ((prev nil))
    (while (not (eobp))
      (let ((line (buffer-substring-no-properties (line-beginning-position) (line-end-position))))
        (if (equal line prev)
            (delete-region (line-beginning-position)
                           (min (point-max) (1+ (line-end-position))))
          (setq prev line)
          (forward-line 1))))))

(defun ultra-ex-cmd-sort (beg end args bang)
  "=:[range]sort[!] [n][u][i][r] [/pat/]= — sort lines (BANG reverses)."
  (unless ultra-ex--had-range (setq beg 1 end (ultra-ex--last-line)))
  (let ((s (string-trim args)) (numeric nil) (unique nil) (ic nil) (usepat nil) (pat nil) (i 0))
    (while (and (< i (length s)) (not (memq (aref s i) '(?/ ?\s))))
      (pcase (aref s i)
        (?n (setq numeric t)) (?u (setq unique t)) (?i (setq ic t)) (?r (setq usepat t))
        (_ nil))
      (setq i (1+ i)))
    (setq s (string-trim (substring s i)))
    (when (and (> (length s) 0) (eq (aref s 0) ?/))
      (setq pat (ultra-ex--vim-regex (car (ultra-ex--read-until s 1 ?/)))))
    (save-restriction
      (narrow-to-region (ultra-ex--bol beg) (ultra-ex--eol+1 (min end (ultra-ex--last-line))))
      (goto-char (point-min))
      (let ((case-fold-search ic))
        (sort-subr
         bang #'forward-line #'end-of-line
         (lambda ()
           (let* ((line (buffer-substring-no-properties (line-beginning-position) (line-end-position)))
                  (key line))
             (when pat
               (setq key (if (string-match pat line)
                             (if usepat (match-string 0 line) (substring line (match-end 0)))
                           "")))
             (if numeric
                 (if (string-match "-?[0-9]+\\(\\.[0-9]+\\)?" key)
                     (string-to-number (match-string 0 key)) 0)
               key)))
         nil
         (cond (numeric #'<)
               (ic (lambda (a b) (string< (downcase a) (downcase b))))
               (t #'string<))))
      (when unique (ultra-ex--delete-adjacent-dups)))))

(defun ultra-ex-cmd-mark (_beg end args _bang)
  "=:[line]ma[rk] {x}= / =:k{x}= — set point-register X on line END (feeds `'x')."
  (let ((char (let ((s (string-trim args))) (and (> (length s) 0) (aref s 0)))))
    (unless char (user-error "Mark requires a name"))
    (save-excursion (ultra-ex--goto-line end) (point-to-register char))
    (message "Mark `%c' set" char)))

;; ── files / quit ──
(defun ultra-ex-cmd-write (beg end args bang)
  "=:w[!] [file]= — save the buffer, or write the range/buffer to FILE."
  (let ((file (string-trim args)))
    (if (string-empty-p file)
        (save-buffer)
      (let ((b (if ultra-ex--had-range (ultra-ex--bol beg) (point-min)))
            (e (if ultra-ex--had-range (ultra-ex--eol+1 end) (point-max))))
        (write-region b e file nil nil nil (and (not bang) 'excl))
        (message "Wrote %s" file)))))

(defun ultra-ex-cmd-wq (_beg _end _args _bang) "=:wq=/:x — save then close."
  (save-buffer) (ultra-power-quit))

(defun ultra-ex-cmd-quit (_beg _end _args bang) "=:q[!]= — close window / kill buffer."
  (when bang (set-buffer-modified-p nil))
  (ultra-power-quit))

(defun ultra-ex-cmd-write-all (_beg _end _args _bang) "=:wa[ll]=." (save-some-buffers t))
(defun ultra-ex-cmd-quit-all (_beg _end _args bang) "=:qa[ll][!]= — exit Emacs."
  (when bang (dolist (b (buffer-list)) (with-current-buffer b (set-buffer-modified-p nil))))
  (save-buffers-kill-terminal))
(defun ultra-ex-cmd-write-quit-all (_beg _end _args _bang) "=:wqa=/:xa — save all + exit."
  (save-some-buffers t) (save-buffers-kill-terminal))

(defun ultra-ex-cmd-nohl (_beg _end _args _bang) "=:noh[lsearch]= — clear search highlight."
  (when (fboundp 'lazy-highlight-cleanup) (lazy-highlight-cleanup t))
  (when (fboundp 'isearch-clean-overlays) (isearch-clean-overlays)))

;; ═════════════════════════════════════════════════════════════
;; Section 3 — files / buffers / windows / tabs
;; ═════════════════════════════════════════════════════════════
(defun ultra-ex--buffer-by-name (name)
  "Return the buffer whose name is NAME, else the first one containing NAME."
  (or (get-buffer name)
      (car (seq-filter (lambda (b) (string-match-p (regexp-quote name) (buffer-name b)))
                       (buffer-list)))
      (user-error "No buffer matching: %s" name)))

;; ── files ──
(defun ultra-ex-cmd-edit (_beg _end args bang)
  "=:e[dit][!] [file]= — open FILE, or reload the current buffer."
  (let ((file (string-trim args)))
    (cond
     ((not (string-empty-p file)) (find-file (expand-file-name file)))
     ((buffer-file-name) (revert-buffer t (or bang (not (buffer-modified-p)))))
     (t (user-error "No file name")))))

(defun ultra-ex-cmd-enew (_beg _end _args _bang) "=:ene[w]= — new empty buffer."
  (switch-to-buffer (generate-new-buffer "*untitled*")))

(defun ultra-ex-cmd-find (_beg _end args _bang) "=:fin[d] {file}= — open FILE."
  (let ((file (string-trim args)))
    (if (string-empty-p file) (call-interactively #'find-file)
      (find-file (expand-file-name file)))))

(defun ultra-ex-cmd-read (_beg end args _bang)
  "=:[line]r[ead] {file|!cmd}= — insert file or shell output below the line."
  (let ((arg (string-trim args)))
    (when (string-empty-p arg) (user-error "Read requires a file or !command"))
    (goto-char (if (= end 0) (point-min) (ultra-ex--eol+1 end)))
    (let ((text (if (string-prefix-p "!" arg)
                    (shell-command-to-string (substring arg 1))
                  (with-temp-buffer (insert-file-contents (expand-file-name arg)) (buffer-string)))))
      (unless (or (string-empty-p text) (string-suffix-p "\n" text)) (setq text (concat text "\n")))
      (insert text))))

;; ── windows ──
(defun ultra-ex-cmd-split (_beg _end args _bang) "=:sp[lit] [file]= — split, new window above."
  (select-window (split-window-below))
  (let ((file (string-trim args))) (unless (string-empty-p file) (find-file (expand-file-name file)))))
(defun ultra-ex-cmd-vsplit (_beg _end args _bang) "=:vs[plit] [file]= — split, new window left."
  (select-window (split-window-right))
  (let ((file (string-trim args))) (unless (string-empty-p file) (find-file (expand-file-name file)))))
(defun ultra-ex-cmd-new (_beg _end _args _bang) "=:new= — split + empty buffer."
  (select-window (split-window-below)) (switch-to-buffer (generate-new-buffer "*untitled*")))
(defun ultra-ex-cmd-vnew (_beg _end _args _bang) "=:vne[w]= — vsplit + empty buffer."
  (select-window (split-window-right)) (switch-to-buffer (generate-new-buffer "*untitled*")))
(defun ultra-ex-cmd-close (_beg _end _args _bang) "=:clo[se]= — close this window." (delete-window))
(defun ultra-ex-cmd-only (_beg _end _args _bang) "=:on[ly]= — close other windows." (delete-other-windows))

;; ── buffers ──
(defun ultra-ex-cmd-buffer (_beg _end args _bang) "=:b[uffer] {name|#}= — switch buffer."
  (let ((arg (string-trim args)))
    (if (or (string-empty-p arg) (string= arg "#"))
        (switch-to-buffer (other-buffer (current-buffer) t))
      (switch-to-buffer (ultra-ex--buffer-by-name arg)))))
(defun ultra-ex-cmd-bnext (_beg _end _args _bang) "=:bn[ext]=." (next-buffer))
(defun ultra-ex-cmd-bprev (_beg _end _args _bang) "=:bp[revious]=." (previous-buffer))
(defun ultra-ex-cmd-bfirst (_beg _end _args _bang) "=:bf[irst]=." (switch-to-buffer (car (buffer-list))))
(defun ultra-ex-cmd-blast (_beg _end _args _bang) "=:bl[ast]=." (switch-to-buffer (car (last (buffer-list)))))
(defun ultra-ex-cmd-bdelete (_beg _end args _bang) "=:bd[elete] [name]=."
  (let ((arg (string-trim args)))
    (if (string-empty-p arg)
        (my/kill-current-buffer-or-vterm-window)
      (kill-buffer (ultra-ex--buffer-by-name arg)))))
(defun ultra-ex-cmd-ls (_beg _end _args _bang) "=:ls= / =:buffers=." (list-buffers))

;; ── tabs (tab-bar) ──
(defun ultra-ex--ensure-tabs () (unless (bound-and-true-p tab-bar-mode) (tab-bar-mode 1)))
(defun ultra-ex-cmd-tabnew (_beg _end args _bang) "=:tabnew [file]=."
  (ultra-ex--ensure-tabs) (tab-bar-new-tab)
  (let ((file (string-trim args))) (unless (string-empty-p file) (find-file (expand-file-name file)))))
(defun ultra-ex-cmd-tabedit (_beg _end args _bang) "=:tabe[dit] {file}=."
  (ultra-ex-cmd-tabnew nil nil args nil))
(defun ultra-ex-cmd-tabnext (_beg _end _args _bang) "=:tabn[ext]=."
  (ultra-ex--ensure-tabs) (tab-bar-switch-to-next-tab))
(defun ultra-ex-cmd-tabprev (_beg _end _args _bang) "=:tabp[revious]=."
  (ultra-ex--ensure-tabs) (tab-bar-switch-to-prev-tab))
(defun ultra-ex-cmd-tabclose (_beg _end _args _bang) "=:tabc[lose]=." (tab-bar-close-tab))
(defun ultra-ex-cmd-tabonly (_beg _end _args _bang) "=:tabo[nly]=." (tab-bar-close-other-tabs))

;; ── directory / arg-list approximations ──
(defun ultra-ex-cmd-cd (_beg _end args _bang) "=:cd [dir]=."
  (cd (let ((d (string-trim args))) (if (string-empty-p d) "~" (expand-file-name d))))
  (message "%s" default-directory))
(defun ultra-ex-cmd-pwd (_beg _end _args _bang) "=:pw[d]=." (message "%s" default-directory))
(defun ultra-ex-cmd-next (_beg _end _args _bang) "=:n[ext]= — next buffer (arglist approx)." (next-buffer))
(defun ultra-ex-cmd-prev (_beg _end _args _bang) "=:prev[ious]= — previous buffer." (previous-buffer))

;; ═════════════════════════════════════════════════════════════
;; Section 4 — execute / external / settings
;; ═════════════════════════════════════════════════════════════
(defun ultra-ex--num (args default)
  "First integer in ARGS, or DEFAULT."
  (let ((s (string-trim args)))
    (if (string-match "-?[0-9]+" s) (string-to-number (match-string 0 s)) default)))

(defun ultra-ex--each-line (beg end fn)
  "Call FN with point at the start of each line in BEG..END."
  (save-excursion
    (let ((ln beg) (last (ultra-ex--last-line)))
      (while (<= ln (min end last))
        (ultra-ex--goto-line ln) (funcall fn)
        (setq ln (1+ ln))))))

;; ── :normal — run POWER (normal-mode) keys, once per line ──
(defun ultra-ex-cmd-normal (beg end args _bang)
  "=:[range]norm[al][!] {keys}= — feed KEYS to POWER mode for each line in range."
  (let ((keys args) (enable (not (bound-and-true-p ultra-power-mode))) (markers '()))
    (when (string-empty-p keys) (user-error "Normal requires keys"))
    (save-excursion
      (let ((ln beg))
        (while (<= ln (min end (ultra-ex--last-line)))
          (push (copy-marker (ultra-ex--bol ln)) markers)
          (setq ln (1+ ln)))))
    (setq markers (nreverse markers))
    (when enable (ultra-power-mode 1))           ; ensure normal-mode keymap is live
    (unwind-protect
        (dolist (m markers)
          (when (marker-buffer m)
            (goto-char m)
            (ignore-errors (execute-kbd-macro keys))))
      (when enable (ultra-power-mode -1))
      (mapc (lambda (m) (set-marker m nil)) markers))))

;; ── :! — filter the range through a shell command, or run one ──
(defun ultra-ex-cmd-bang (beg end args _bang)
  "=:[range]!cmd= filter the lines through CMD; =:!cmd= just runs CMD."
  (let ((cmd (string-trim args)))
    (when (string-empty-p cmd) (user-error "Shell command required"))
    (if ultra-ex--had-range
        (shell-command-on-region (ultra-ex--bol beg) (ultra-ex--eol+1 end) cmd nil t)
      (shell-command cmd))))

;; ── :set / :setlocal — map common vim options to Emacs vars ──
(defvar ultra-ex--set-abbrev
  '(("nu" . "number") ("rnu" . "relativenumber") ("ic" . "ignorecase")
    ("ts" . "tabstop") ("sw" . "shiftwidth") ("et" . "expandtab")
    ("cul" . "cursorline") ("ro" . "readonly") ("hls" . "hlsearch")
    ("ai" . "autoindent"))
  "Short → long names for the vim options `:set' understands.")

(defun ultra-ex--apply-option (name op val)
  "Apply OP (on/off/toggle/set/query) to option NAME with optional VAL."
  (cl-flet ((b (on) (pcase op ('on t) ('off nil) ('toggle (not on))
                       ('set (and val (not (member val '("0" "false" "no"))))) ('query on))))
    (pcase name
      ((or "number" "relativenumber")
       (let ((want (if (string= name "relativenumber")
                       (if (b (eq display-line-numbers 'relative)) 'relative nil)
                     (and (b (and display-line-numbers t)) t))))
         (if (eq op 'query) (message "%s=%s" name display-line-numbers)
           (setq display-line-numbers want)
           (when (fboundp 'display-line-numbers-mode)
             (display-line-numbers-mode (if want 1 -1))))))
      ("ignorecase" (if (eq op 'query) (message "ignorecase=%s" case-fold-search)
                      (setq case-fold-search (b case-fold-search))))
      ("tabstop" (if (eq op 'query) (message "tabstop=%d" tab-width)
                   (when val (setq tab-width (string-to-number val)))))
      ("shiftwidth" (if (eq op 'query) (message "shiftwidth=%d" tab-width)
                      (when val (setq tab-width (string-to-number val)))))
      ("expandtab" (if (eq op 'query) (message "expandtab=%s" (not indent-tabs-mode))
                     (setq indent-tabs-mode (not (b (not indent-tabs-mode))))))
      ("wrap" (if (eq op 'query) (message "wrap=%s" (not truncate-lines))
                (setq truncate-lines (not (b (not truncate-lines))))))
      ("readonly" (setq buffer-read-only (b buffer-read-only)))
      ("cursorline" (when (fboundp 'hl-line-mode)
                      (hl-line-mode (if (b (bound-and-true-p hl-line-mode)) 1 -1))))
      ("autoindent" (when (fboundp 'electric-indent-local-mode)
                      (electric-indent-local-mode (if (b (bound-and-true-p electric-indent-mode)) 1 -1))))
      ("hlsearch" nil)                  ; no persistent-highlight model — accept silently
      (_ (user-error "Unknown option: %s" name)))))

(defun ultra-ex--set-one (tok)
  "Parse and apply one `:set' token TOK (foo / nofoo / foo=val / foo? / foo!)."
  (let (name (val nil) (op 'on))
    (cond
     ((string-match "\\`\\([a-zA-Z]+\\)[=:]\\(.*\\)\\'" tok)
      (setq name (match-string 1 tok) val (match-string 2 tok) op 'set))
     ((string-suffix-p "?" tok) (setq name (substring tok 0 -1) op 'query))
     ((string-suffix-p "!" tok) (setq name (substring tok 0 -1) op 'toggle))
     ((string-prefix-p "inv" tok) (setq name (substring tok 3) op 'toggle))
     ((string-prefix-p "no" tok) (setq name (substring tok 2) op 'off))
     (t (setq name tok op 'on)))
    (ultra-ex--apply-option (or (cdr (assoc name ultra-ex--set-abbrev)) name) op val)))

(defun ultra-ex-cmd-set (_b _e args _bang)
  "=:se[t] {option…}= — number, ignorecase, tabstop=, expandtab, wrap, cursorline…"
  (let ((tokens (split-string (string-trim args) "[ \t]+" t)))
    (unless tokens (user-error "set: option required"))
    (dolist (tok tokens) (ultra-ex--set-one tok))))

;; ── :registers / :marks / :jumps ──
(defun ultra-ex-cmd-registers (_b _e _a _bang) "=:reg[isters]=."
  (with-output-to-temp-buffer "*registers*"
    (if (null register-alist) (princ "(no registers)\n")
      (dolist (r register-alist)
        (princ (format "\"%c   %s\n" (car r)
                       (if (fboundp 'register-describe-oneline)
                           (register-describe-oneline (car r)) (format "%S" (cdr r)))))))))

(defun ultra-ex--describe-marker (char m)
  "One-line `mark line col text' description for marker M named CHAR."
  (with-current-buffer (marker-buffer m)
    (save-excursion
      (goto-char m)
      (format " %c   %5d  %3d  %s\n" char (line-number-at-pos) (current-column)
              (string-trim (or (thing-at-point 'line t) ""))))))

(defun ultra-ex-cmd-marks (_b _e _a _bang) "=:marks=."
  (with-output-to-temp-buffer "*marks*"
    (princ "mark   line  col  text\n")
    (dolist (r register-alist)
      (when (and (markerp (cdr r)) (marker-buffer (cdr r)))
        (princ (ultra-ex--describe-marker (car r) (cdr r)))))))

(defun ultra-ex-cmd-jumps (_b _e _a _bang) "=:ju[mps]= (Emacs mark-ring)."
  (with-output-to-temp-buffer "*jumps*"
    (princ "jump  line  text\n")
    (let ((i 0))
      (dolist (m (append mark-ring global-mark-ring))
        (when (and (markerp m) (marker-buffer m))
          (with-current-buffer (marker-buffer m)
            (save-excursion (goto-char m)
              (princ (format "%4d  %5d  %s\n" (setq i (1+ i)) (line-number-at-pos)
                             (string-trim (or (thing-at-point 'line t) "")))))))))))

;; ── :undo / :redo / :earlier / :later (count-based) ──
(defun ultra-ex-cmd-undo (_b _e args _bang) "=:u[ndo] [n]=."
  (let ((s (string-trim args))) (if (string-empty-p s) (undo-only) (undo-only (string-to-number s)))))
(defun ultra-ex-cmd-redo (_b _e _a _bang) "=:red[o]=." (undo-redo))
(defun ultra-ex-cmd-earlier (_b _e args _bang) "=:ea[rlier] [n]= (count-based)."
  (dotimes (_ (max 1 (ultra-ex--num args 1))) (undo-only)))
(defun ultra-ex-cmd-later (_b _e args _bang) "=:lat[er] [n]= (count-based)."
  (dotimes (_ (max 1 (ultra-ex--num args 1))) (undo-redo)))

;; ── :center / :left / :right / :retab ──
(defun ultra-ex--strip-indent ()
  (beginning-of-line)
  (delete-region (point) (progn (skip-chars-forward " \t") (point))))
(defun ultra-ex--pad (n) "Insert N leading spaces (alignment uses spaces, not tabs)."
  (when (> n 0) (insert (make-string n ?\s))))
(defun ultra-ex-cmd-left (beg end args _bang) "=:[range]le[ft] [indent]=."
  (let ((indent (ultra-ex--num args 0)))
    (ultra-ex--each-line beg end (lambda () (ultra-ex--strip-indent) (ultra-ex--pad indent)))))
(defun ultra-ex-cmd-right (beg end args _bang) "=:[range]ri[ght] [width]=."
  (let ((width (ultra-ex--num args fill-column)))
    (ultra-ex--each-line beg end
      (lambda () (ultra-ex--strip-indent)
        (let ((len (- (line-end-position) (line-beginning-position))))
          (ultra-ex--pad (- width len)))))))
(defun ultra-ex-cmd-center (beg end args _bang) "=:[range]ce[nter] [width]=."
  (let ((width (ultra-ex--num args fill-column)))
    (ultra-ex--each-line beg end
      (lambda () (ultra-ex--strip-indent)
        (let ((len (- (line-end-position) (line-beginning-position))))
          (ultra-ex--pad (/ (- width len) 2)))))))
(defun ultra-ex-cmd-retab (beg end args _bang) "=:[range]ret[ab][!]= tabs↔spaces by tabstop."
  (let ((b (if ultra-ex--had-range (ultra-ex--bol beg) (point-min)))
        (e (if ultra-ex--had-range (ultra-ex--eol+1 end) (point-max))))
    (when (string-match "[0-9]+" args) (setq tab-width (string-to-number (match-string 0 args))))
    (if indent-tabs-mode (tabify b e) (untabify b e))))

;; ── :colorscheme / :source ──
(defun ultra-ex-cmd-colorscheme (_b _e args _bang) "=:colo[rscheme] {name}=."
  (let ((name (string-trim args)))
    (if (string-empty-p name) (message "%s" (or (car custom-enabled-themes) "default"))
      (mapc #'disable-theme custom-enabled-themes)
      (load-theme (intern name) t))))
(defun ultra-ex-cmd-source (_b _e args _bang) "=:so[urce] {file}=."
  (let* ((f (string-trim args))
         (file (expand-file-name f))
         (trusted-root (file-name-as-directory (expand-file-name user-emacs-directory))))
    (when (string-empty-p f) (user-error "Source requires a file"))
    (unless (file-exists-p file) (user-error "No such file: %s" file))
    ;; Always confirm before sourcing outside the config — this handler runs via
    ;; `funcall' from the ex dispatcher, so `called-interactively-p' is never true
    ;; here; gating on it silently disabled the prompt.
    (when (and (not (file-in-directory-p file trusted-root))
               (not (yes-or-no-p (format "Source file outside Emacs config? %s " file))))
      (user-error "Source cancelled"))
    (load-file file)))

;; ═════════════════════════════════════════════════════════════
;; Section 5 — help / build / grep / quickfix
;; ═════════════════════════════════════════════════════════════
(defun ultra-ex-cmd-help (_b _e args _bang)
  "=:h[elp] [topic]= — open Emacs help for TOPIC."
  (let ((topic (string-trim args)))
    (if (string-empty-p topic)
        (call-interactively #'help-for-help)
      (let ((sym (intern-soft topic)))
        (cond ((and sym (or (fboundp sym) (boundp sym) (facep sym)))
               (describe-symbol sym))
              (t (apropos topic)))))))

(defun ultra-ex-cmd-make (_b _e args _bang)
  "=:mak[e] [args]= — run `make ARGS' through Emacs compilation."
  (compile (string-trim (concat "make " args))))

(defun ultra-ex-cmd-grep (_b _e args _bang)
  "=:gr[ep] {cmd}= — run an Emacs grep command."
  (let ((cmd (string-trim args)))
    (if (string-empty-p cmd)
        (call-interactively #'grep)
      (grep cmd))))

(defun ultra-ex--vimgrep-command (args)
  "Build a shell grep command from vim-like :vimgrep ARGS."
  (let* ((s (string-trim args))
         (delim (and (> (length s) 0) (aref s 0))))
    (if (not delim)
        (user-error "vimgrep requires /pattern/ files")
      (let* ((pr (ultra-ex--read-until s 1 delim))
             (pat (car pr))
             (rest (string-trim (substring s (cdr pr)))))
        (when (string-empty-p rest)
          (setq rest "*"))
        (format "grep -nH -e %s %s" (shell-quote-argument pat) rest)))))

(defun ultra-ex-cmd-vimgrep (_b _e args _bang)
  "=:vim[grep] /pattern/ files — grep for PATTERN across FILES."
  (grep (ultra-ex--vimgrep-command args)))

(defun ultra-ex--quickfix-count (args)
  "Return a positive quickfix count parsed from ARGS."
  (max 1 (ultra-ex--num args 1)))

(defun ultra-ex-cmd-cnext (_b _e args _bang)
  "=:cn[ext] [count]= — jump to the next grep/compile error."
  (next-error (ultra-ex--quickfix-count args)))

(defun ultra-ex-cmd-cprevious (_b _e args _bang)
  "=:cp[revious] [count]= — jump to the previous grep/compile error."
  (previous-error (ultra-ex--quickfix-count args)))

(defun ultra-ex-cmd-cfirst (_b _e _args _bang)
  "=:cf[irst]= — jump to the first grep/compile error."
  (first-error))

(defun ultra-ex--quickfix-buffer ()
  "Return the current compilation/grep quickfix buffer, or nil."
  (or (and (boundp 'next-error-last-buffer)
           (buffer-live-p next-error-last-buffer)
           next-error-last-buffer)
      (get-buffer "*compilation*")
      (get-buffer "*grep*")))

(defun ultra-ex-cmd-copen (_b _e _args _bang)
  "=:cope[n]= — display the current grep/compile buffer."
  (if-let ((buf (ultra-ex--quickfix-buffer)))
      (display-buffer buf)
    (user-error "No quickfix buffer")))

(defun ultra-ex-cmd-cclose (_b _e _args _bang)
  "=:ccl[ose]= — close windows showing grep/compile buffers."
  (if-let ((buf (ultra-ex--quickfix-buffer)))
      (dolist (win (get-buffer-window-list buf nil t))
        (delete-window win))
    (user-error "No quickfix buffer")))

;; ── folds ──
(defun ultra-ex--org-fold-buffer-p ()
  "Non-nil when the current buffer has Org folding commands."
  (derived-mode-p 'org-mode))

(defun ultra-ex--outline-fold-buffer-p ()
  "Non-nil when the current buffer can use outline folding."
  (or (derived-mode-p 'outline-mode)
      (bound-and-true-p outline-minor-mode)))

(defun ultra-ex-cmd-foldclose (_b _e _args bang)
  "=:foldc[lose][!]= — close the current fold, or all folds with !."
  (cond
   ((ultra-ex--org-fold-buffer-p)
    (if bang
        (org-overview)
      (save-excursion (org-back-to-heading t) (hide-subtree))))
   ((ultra-ex--outline-fold-buffer-p)
    (if bang (hide-body) (save-excursion (outline-back-to-heading) (hide-subtree))))
   ((fboundp 'hs-hide-block)
    (unless (bound-and-true-p hs-minor-mode) (hs-minor-mode 1))
    (hs-hide-block))
   (t (user-error "No folding support in this buffer"))))

(defun ultra-ex-cmd-foldopen (_b _e _args bang)
  "=:foldo[pen][!]= — open the current fold, or all folds with !."
  (cond
   ((ultra-ex--org-fold-buffer-p)
    (if bang
        (org-show-all)
      (save-excursion (org-back-to-heading t) (show-subtree))))
   ((ultra-ex--outline-fold-buffer-p)
    (if bang (show-all) (save-excursion (outline-back-to-heading) (show-subtree))))
   ((fboundp 'hs-show-block)
    (unless (bound-and-true-p hs-minor-mode) (hs-minor-mode 1))
    (hs-show-block))
   (t (user-error "No folding support in this buffer"))))

(defun ultra-ex-cmd-fold (beg end args bang)
  "=:fold= — close the current fold."
  (ultra-ex-cmd-foldclose beg end args bang))

;; ── sessions ──
(defun ultra-ex--session-files ()
  "Return unique file-backed buffers for `:mksession'."
  (delete-dups
   (seq-filter #'file-exists-p
               (delq nil (mapcar (lambda (buf)
                                    (buffer-local-value 'buffer-file-name buf))
                                  (buffer-list))))))

(defun ultra-ex-cmd-mksession (_b _e args bang)
  "=:mks[ession][!] [file]= — write a small Emacs Lisp session loader."
  (let* ((target (string-trim args))
         (file (expand-file-name (if (string-empty-p target) "Session.el" target)))
         (files (ultra-ex--session-files))
         (current (and buffer-file-name (expand-file-name buffer-file-name))))
    (when (and (file-exists-p file) (not bang))
      (user-error "Session file exists; use :mksession! to overwrite"))
    (with-temp-file file
      (insert ";;; Ultra Instinct session file -*- lexical-binding: t; -*-\n")
      (insert ";; Load with :source or M-x load-file.\n\n")
      (insert "(let ((files '")
      (prin1 files (current-buffer))
      (insert "))\n")
      (insert "  (dolist (file files)\n")
      (insert "    (when (file-exists-p file)\n")
      (insert "      (find-file-noselect file))))\n")
      (when current
        (insert "(when (file-exists-p ")
        (prin1 current (current-buffer))
        (insert ")\n  (find-file ")
        (prin1 current (current-buffer))
        (insert "))\n")))
    (message "Wrote session %s" file)))

(defvar ultra-ex-commands
  '(("delete"     "d"     ultra-ex-cmd-delete)
    ("yank"       "y"     ultra-ex-cmd-yank)
    ("put"        "pu"    ultra-ex-cmd-put)
    ("print"      "p"     ultra-ex-cmd-print)
    ("number"     "nu"    ultra-ex-cmd-number)
    ("move"       "m"     ultra-ex-cmd-move)
    ("copy"       "co"    ultra-ex-cmd-copy)
    ("t"          "t"     ultra-ex-cmd-copy)
    ("join"       "j"     ultra-ex-cmd-join)
    ("global"     "g"     ultra-ex-cmd-global)
    ("vglobal"    "v"     ultra-ex-cmd-vglobal)
    ("substitute" "s"     ultra-ex-cmd-substitute)
    ("&"          "&"     ultra-ex-cmd-amp)
    ("sort"       "sor"   ultra-ex-cmd-sort)
    ("mark"       "ma"    ultra-ex-cmd-mark)
    ("k"          "k"     ultra-ex-cmd-mark)
    ("write"      "w"     ultra-ex-cmd-write)
    ("wq"         "wq"    ultra-ex-cmd-wq)
    ("xit"        "x"     ultra-ex-cmd-wq)
    ("wall"       "wa"    ultra-ex-cmd-write-all)
    ("wqall"      "wqa"   ultra-ex-cmd-write-quit-all)
    ("xall"       "xa"    ultra-ex-cmd-write-quit-all)
    ("quit"       "q"     ultra-ex-cmd-quit)
    ("qall"       "qa"    ultra-ex-cmd-quit-all)
    ("quitall"    "quita" ultra-ex-cmd-quit-all)
    ("nohlsearch" "noh"   ultra-ex-cmd-nohl)
    ;; ── Section 3: files / buffers / windows / tabs ──
    ("edit"       "e"     ultra-ex-cmd-edit)
    ("enew"       "ene"   ultra-ex-cmd-enew)
    ("find"       "fin"   ultra-ex-cmd-find)
    ("read"       "r"     ultra-ex-cmd-read)
    ("split"      "sp"    ultra-ex-cmd-split)
    ("vsplit"     "vs"    ultra-ex-cmd-vsplit)
    ("new"        "new"   ultra-ex-cmd-new)
    ("vnew"       "vne"   ultra-ex-cmd-vnew)
    ("close"      "clo"   ultra-ex-cmd-close)
    ("only"       "on"    ultra-ex-cmd-only)
    ("buffer"     "b"     ultra-ex-cmd-buffer)
    ("buffers"    "buffers" ultra-ex-cmd-ls)
    ("bnext"      "bn"    ultra-ex-cmd-bnext)
    ("bprevious"  "bp"    ultra-ex-cmd-bprev)
    ("bfirst"     "bf"    ultra-ex-cmd-bfirst)
    ("blast"      "bl"    ultra-ex-cmd-blast)
    ("bdelete"    "bd"    ultra-ex-cmd-bdelete)
    ("ls"         "ls"    ultra-ex-cmd-ls)
    ("tabnew"     "tabnew" ultra-ex-cmd-tabnew)
    ("tabedit"    "tabe"  ultra-ex-cmd-tabedit)
    ("tabnext"    "tabn"  ultra-ex-cmd-tabnext)
    ("tabprevious" "tabp" ultra-ex-cmd-tabprev)
    ("tabclose"   "tabc"  ultra-ex-cmd-tabclose)
    ("tabonly"    "tabo"  ultra-ex-cmd-tabonly)
    ("cd"         "cd"    ultra-ex-cmd-cd)
    ("pwd"        "pw"    ultra-ex-cmd-pwd)
    ("next"       "n"     ultra-ex-cmd-next)
    ("previous"   "prev"  ultra-ex-cmd-prev)
    ;; ── Section 4: execute / external / settings ──
    ("normal"     "norm"  ultra-ex-cmd-normal)
    ("!"          "!"     ultra-ex-cmd-bang)
    ("set"        "se"    ultra-ex-cmd-set)
    ("setlocal"   "setl"  ultra-ex-cmd-set)
    ("registers"  "reg"   ultra-ex-cmd-registers)
    ("marks"      "marks" ultra-ex-cmd-marks)
    ("jumps"      "ju"    ultra-ex-cmd-jumps)
    ("undo"       "u"     ultra-ex-cmd-undo)
    ("redo"       "red"   ultra-ex-cmd-redo)
    ("earlier"    "ea"    ultra-ex-cmd-earlier)
    ("later"      "lat"   ultra-ex-cmd-later)
    ("center"     "ce"    ultra-ex-cmd-center)
    ("left"       "le"    ultra-ex-cmd-left)
    ("right"      "ri"    ultra-ex-cmd-right)
    ("retab"      "ret"   ultra-ex-cmd-retab)
    ("colorscheme" "colo" ultra-ex-cmd-colorscheme)
    ("source"     "so"    ultra-ex-cmd-source)
    ;; ── Section 5: help / build / grep / quickfix ──
    ("help"       "h"     ultra-ex-cmd-help)
    ("make"       "mak"   ultra-ex-cmd-make)
    ("grep"       "gr"    ultra-ex-cmd-grep)
    ("vimgrep"    "vim"   ultra-ex-cmd-vimgrep)
    ("cnext"      "cn"    ultra-ex-cmd-cnext)
    ("cprevious"  "cp"    ultra-ex-cmd-cprevious)
    ("cfirst"     "cf"    ultra-ex-cmd-cfirst)
    ("copen"      "cope"  ultra-ex-cmd-copen)
    ("cclose"     "ccl"   ultra-ex-cmd-cclose)
    ("fold"       "fold"  ultra-ex-cmd-fold)
    ("foldclose"  "foldc" ultra-ex-cmd-foldclose)
    ("foldopen"   "foldo" ultra-ex-cmd-foldopen)
    ("mksession"  "mks"   ultra-ex-cmd-mksession))
  "Table of (FULL-NAME MIN-ABBREV HANDLER) for ex commands.
A typed name matches when it is a prefix of FULL-NAME and at least as long as
MIN-ABBREV — exactly vim's abbreviation rule.")

;; ─────────────────────────────────────────────────────────────
;; Entry point
;; ─────────────────────────────────────────────────────────────
(defun ultra-ex-execute (input)
  "Parse and run one ex command line INPUT (no leading colon)."
  (let* ((str (string-trim-left input))
         (pr (ultra-ex--parse-range str))
         (beg (nth 0 pr)) (end (nth 1 pr)) (rest (nth 2 pr))
         (ultra-ex--had-range (nth 3 pr))
         (sc (ultra-ex--split-cmd rest))
         (name (nth 0 sc)) (bang (nth 1 sc)) (args (nth 2 sc)))
    (unless beg (setq beg (line-number-at-pos)))
    (unless end (setq end beg))
    (when (> beg end) (let ((tmp beg)) (setq beg end end tmp)))
    (cond
     ((string-empty-p name)
      (when ultra-ex--had-range (ultra-ex--goto-line end) (ultra-ex--first-nonblank)))
     ((string-match-p "\\`>+\\'" name) (ultra-ex-cmd-shift beg end (length name)))
     ((string-match-p "\\`<+\\'" name) (ultra-ex-cmd-shift beg end (- (length name))))
     ((string= name "=") (message "%d" end))
     (t (let ((handler (ultra-ex--lookup name)))
          (if handler (funcall handler beg end args bang)
            (user-error "Not an editor command: %s" name)))))))

(provide 'ex-commands)
;;; ex-commands.el ends here
