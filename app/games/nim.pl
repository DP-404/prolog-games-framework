:- module(nim, [
    initial_state/1, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, show/1, human_move/2, first_player/1, turn/2,
    swap_turn/2
]).

:- use_module(library(lists)).
:- use_module('../core/input', []).

initial_state(state([3,4,5], player1)).
first_player(player1).
turn(state(_, T), T).

swap_turn(state(Piles, Turn), state(Piles, Other)) :-
    other(Turn, Other).

legal_move(state(Piles, _), remove(I, N)) :-
    nth1(I, Piles, Size),
    Size > 0,
    between(1, Size, N).

apply_move(state(Piles, Turn), remove(I, N), state(Piles2, Next)) :-
    nth1(I, Piles, Size),
    New is Size - N,
    nth1(I, Piles, _, Rest),
    nth1(I, Piles2, New, Rest),
    other(Turn, Next).

other(player1, player2).
other(player2, player1).

terminal(state(Piles, Turn), wins(Winner)) :-
    sum_list(Piles, 0),
    !,
    other(Turn, Winner).
terminal(_, ongoing).

evaluate(state(Piles, _), Value) :-
    sum_list(Piles, Total),
    xor_list(Piles, X),
    ( X =:= 0
    -> Value is Total - 1000
    ;  Value is 1000 - Total
    ).

xor_list([], 0).
xor_list([H|T], X) :-
    xor_list(T, X0),
    X is H xor X0.

show(state(Piles, Turn)) :-
    nl,
    show_piles(Piles, 1),
    format('Turno: ~w~n', [Turn]).

show_piles([], _).
show_piles([H|T], I) :-
    format('  Montón ~w: ~w~n', [I, H]),
    I1 is I + 1,
    show_piles(T, I1).

human_move(state(Piles, _), remove(I, N)) :-
    length(Piles, Len),
    repeat,
    ask_range('Montón', 1, Len, I),
    nth1(I, Piles, Size),
    ( Size > 0
    -> ask_range('Cantidad', 1, Size, N), !
    ;  format('Ese montón está vacío, elige otro.~n'), fail
    ).

ask_range(Label, Min, Max, Value) :-
    repeat,
    format('~w (~w-~w): ', [Label, Min, Max]),
    input:read_integer(V),
    ( integer(V), V >= Min, V =< Max
    -> Value = V, !
    ;  format('Valor inválido.~n'), fail
    ).
