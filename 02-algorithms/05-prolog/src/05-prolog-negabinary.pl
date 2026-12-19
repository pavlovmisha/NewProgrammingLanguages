% ============================================================================
% Задание 5. Prolog -- Негабинарная система (основание -2), GNU Prolog
% ============================================================================

negabinary(0, [0]) :- !.
negabinary(N, Bits) :-
    integer(N), N \= 0,
    negabinary_rec(N, Bits).

negabinary_rec(0, []) :- !.
negabinary_rec(N, Bits) :-
    R is mod(N, 2),
    Q is (N - R) // (-2),
    negabinary_rec(Q, Rest),
    append(Rest, [R], Bits).

negabinary_value(Bits, Value) :-
    reverse(Bits, LsbFirst),
    acc_value(LsbFirst, 0, 1, Value).

acc_value([], Acc, _, Acc).
acc_value([B|Rest], Acc, Power, Value) :-
    Acc1   is Acc + B * Power,
    Power1 is Power * (-2),
    acc_value(Rest, Acc1, Power1, Value).

% --- вспомогательные предикаты для выравнивания ---

write_spaces(0) :- !.
write_spaces(N) :- N > 0, write(' '), N1 is N - 1, write_spaces(N1).

% число N, выровненное вправо в поле ширины W
write_num_r(N, W) :-
    number_codes(N, NC),
    length(NC, L),
    Pad is W - L,
    (Pad > 0 -> write_spaces(Pad) ; true),
    write(N).

% список битов, выровненный влево в поле ширины W
write_bits_l(Bits, W) :-
    write(Bits),
    length(Bits, L),
    PrintedLen is 2 * L + 1,
    Pad is W - PrintedLen,
    (Pad > 0 -> write_spaces(Pad) ; true).

% --- demo ---

demo :-
    Numbers = [0, 1, 2, 3, 4, 5, 10, 100, -1, -2, -3, -4, -5, -10, -100],
    format("     N   Bits (MSB..LSB)            Back   Status~n", []),
    format("-------------------------------------------------~n", []),
    forall(member(N, Numbers), test_one(N)).

test_one(N) :-
    negabinary(N, Bits),
    negabinary_value(Bits, V),
    ( V =:= N -> Status = 'OK' ; Status = 'FAIL' ),
    write_num_r(N, 6),
    write('   '),
    write_bits_l(Bits, 22),
    write('   '),
    write_num_r(V, 6),
    write('   '),
    write(Status),
    nl.

:- initialization(demo).