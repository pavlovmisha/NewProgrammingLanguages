;;; Задание 7. Common Lisp — Глубина вложенного списка (рекурсия)

;;; Атом имеет глубину 0; глубина списка = 1 + максимум глубин
;;; элементов. Пустой список имеет глубину 1.
(defun list-depth (lst)
  (if (atom lst)
      0
      (1+ (reduce #'max (mapcar #'list-depth lst)
                  :initial-value 0))))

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
