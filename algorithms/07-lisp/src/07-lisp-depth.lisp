;;; Задание 7. Common Lisp — Глубина вложенного списка (рекурсия)

;;; Атом (включая NIL) обрабатывается после пустого списка:
;;; глубина пустого списка () равна 1 (один уровень скобок).
;;; Глубина непустого списка = 1 + максимум глубин элементов.
(defun list-depth (lst)
  (cond ((null lst) 1)
        ((atom lst) 0)
        (t (1+ (reduce #'max (mapcar #'list-depth lst)
                       :initial-value 0)))))

;;; Обращение вложенного списка "снизу вверх" (deep reverse):
;;; элементы верхнего уровня меняются местами, вложенные списки
;;; рекурсивно обращаются внутри себя.
(defun deep-reverse (lst)
  (labels ((rev (l acc)
             (cond ((null l) acc)
                   ((consp (car l))
                    (rev (cdr l) (cons (rev (car l) nil) acc)))
                   (t (rev (cdr l) (cons (car l) acc))))))
    (rev lst nil)))

;;; --- Проверка ---
(defun show (expr)
  (format t "~%Вход:  ~S" expr)
  (format t "~%Глубина: ~D" (list-depth expr))
  (format t "~%Deep reverse: ~S~%" (deep-reverse expr)))

(show '(a (b (c))))
(show '())
(show '(a b c))
(show '((1 (2)) (3 (4 (5))) 6))
(show '(x (y) ((z (w))) v))
(show '(a () b))
