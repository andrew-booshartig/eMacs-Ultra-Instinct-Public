;;-*-coding: utf-8;-*-
(define-abbrev-table 'python-mode-abbrev-table
  '(
    ("pf" "" #[nil ((delete-char -2) (insert "print(f\"\")") (forward-char (- (or 2 1))) (evil-insert-state 1)) nil nil nil nil] :count 0)
    ("pr" "" #[nil ((delete-char -2) (insert "print()") (forward-char (- (or 1 1))) (evil-insert-state 1)) nil nil nil nil] :count 3)
   ))

