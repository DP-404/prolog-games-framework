% Nim: three piles ([3,4,5]), normal play.
% Take 1..N from one pile. The player who takes the last piece WINS,
% i.e. the player to move when all piles are empty loses.
% Heuristic: XOR of pile sizes (normal-play losing positions have XOR = 0).
:- module(nim, [
    name/1, description/1,
    initial_state/1, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, show/1, human_move/2, first_player/1, turn/2,
    swap_turn/2, format_move/3
]).

:- use_module(library(lists)).
:- use_module('../core/input', []).
:- use_module('../core/ui', []).

% ----- Metadata -----

name('Nim').
description('Tres montones de 3, 4 y 5 piezas. Por turnos, retira 1 o más piezas de un solo montón; gana quien retira la última.').

% ----- State -----

initial_state(state([3,4,5], player1)).
first_player(player1).
turn(state(_, T), T).

swap_turn(state(Piles, Turn), state(Piles, Other)) :-
    other(Turn, Other).

other(player1, player2).
other(player2, player1).

% ----- Moves -----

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

% ----- Terminal -----

% All piles are empty: the player to move has no move and loses.
terminal(state(Piles, Turn), wins(Winner)) :-
    sum_list(Piles, 0),
    !,
    other(Turn, Winner).
terminal(_, ongoing).

% ----- Evaluation -----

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

% ----- Show -----

show(state(Piles, Turn)) :-
    nl,
    show_piles(Piles, 1),
    show_turn(Turn).

show_piles([], _).
show_piles([H|T], I) :-
    ui:styled([fg(cyan)], '  Montón ~w: ', [I]),
    show_pieces(H),
    nl,
    I1 is I + 1,
    show_piles(T, I1).

show_pieces(0) :-
    !,
    ui:styled([faint], '(vacío)', []).
show_pieces(N) :-
    forall(between(1, N, _), ui:styled([fg(yellow)], '● ', [])),
    ui:styled([faint], '(~w)', [N]).

show_turn(player1) :- ui:styled_line([bold, fg(red)], 'Turno: Jugador 1', []).
show_turn(player2) :- ui:styled_line([bold, fg(cyan)], 'Turno: Jugador 2', []).

% ----- Human input -----

human_move(state(Piles, _), remove(I, N)) :-
    length(Piles, Len),
    repeat,
    ask_range('Montón', 1, Len, I),
    nth1(I, Piles, Size),
    ( Size > 0
    -> ask_range('Cantidad', 1, Size, N), !
    ;  ui:error('Ese montón está vacío, elige otro.'), fail
    ).

% ----- Optional: readable move format -----

format_move(_, remove(Pile, Count), Formatted) :-
    !,
    format(atom(Formatted), 'montón ~w, ~w pieza(s)', [Pile, Count]).
format_move(_, Move, Move).

ask_range(Label, Min, Max, Value) :-
    repeat,
    ui:prompt('~w (~w-~w): ', [Label, Min, Max]),
    input:read_move(V),
    ( integer(V), V >= Min, V =< Max
    -> Value = V, !
    ;  ui:error('Valor inválido.'), fail
    ).
