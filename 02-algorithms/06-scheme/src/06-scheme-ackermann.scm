;;; Задание 6. Scheme — Функция Аккермана (рекурсия)

(define ackermann-current-depth 0)
(define ackermann-max-depth 0)

(define (ackermann m n)
  (set! ackermann-current-depth (+ ackermann-current-depth 1))
  (set! ackermann-max-depth (max ackermann-max-depth
                                 ackermann-current-depth))
  (let ((result
         (cond ((= m 0) (+ n 1))
               ((= n 0) (ackermann (- m 1) 1))
               (else (ackermann (- m 1) (ackermann m (- n 1)))))))
    (set! ackermann-current-depth (- ackermann-current-depth 1))
    result))

;;; --- Таблица значений A(m, n) для m, n до 3 ---
(define (print-row m nmax)
  (display "A(") (display m) (display ", n): ")
  (let loop ((n 0))
    (when (<= n nmax)
      (set! ackermann-current-depth 0)
      (set! ackermann-max-depth 0)
      (display (ackermann m n))
      (if (< n nmax) (display ", ") (newline))
      (loop (+ n 1)))))

(newline)
(display "=== Таблица значений функции Аккермана A(m, n), m,n = 0..3 ===")
(newline)
(let loop ((m 0))
  (when (<= m 3)
    (print-row m 3)
    (loop (+ m 1))))

;;; --- Глубина рекурсии на примере A(3, 5) ---
(set! ackermann-current-depth 0)
(set! ackermann-max-depth 0)
(let ((value (ackermann 3 5)))
  (display "A(3, 5) = ") (display value) (newline)
  (display "Максимальная глубина рекурсии: ")
  (display ackermann-max-depth) (newline))

(newline)
(display "Значения растут очень быстро: A(4, 2) не вычисляется за")
(newline)
(display "разумное время, т.к. результат имеет ~19 729 десятичных")
(newline)
(display "знаков, а глубина/число вызовов превышает 2^65536.")
(newline)
