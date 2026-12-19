;;; Task 7. Common Lisp -- Depth of a nested list (recursion)

;;; Atom (including NIL) is handled after the empty list:
;;; depth of the empty list () is 1 (one level of parentheses).
;;; Depth of a non-empty list = 1 + maximum depth of its elements.
(defun list-depth (lst)
  (cond ((null lst) 1)
        ((atom lst) 0)
        (t (1+ (reduce #'max (mapcar #'list-depth lst)
                       :initial-value 0)))))

;;; Deep reverse of a nested list:
;;; top-level elements are swapped, nested lists are
;;; recursively reversed inside themselves.
(defun deep-reverse (lst)
  (labels ((rev (l acc)
             (cond ((null l) acc)
                   ((consp (car l))
                    (rev (cdr l) (cons (rev (car l) nil) acc)))
                   (t (rev (cdr l) (cons (car l) acc))))))
    (rev lst nil)))

;;; --- Tests ---
(defun show (expr)
  (format t "~%Input:  ~S" expr)
  (format t "~%Depth:  ~D" (list-depth expr))
  (format t "~%Deep reverse: ~S~%" (deep-reverse expr)))

(show '(a (b (c))))
(show '())
(show '(a b c))
(show '((1 (2)) (3 (4 (5))) 6))
(show '(x (y) ((z (w))) v))
(show '(a () b))