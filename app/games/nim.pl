:- module(nim, [
    initial_state/1, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, turn/2
]).

:- use_module(library(lists)).

initial_state(state([3,4,5], player1)).
turn(state(_, T), T).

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
