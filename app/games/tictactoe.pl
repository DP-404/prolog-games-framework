% Tic-tac-toe on a 3x3 board, cell 1-9 reading left-to-right, top-to-bottom.
% Heuristic: sum of (line own pieces without opponent) minus the opponent's.
:- module(tictactoe, [
    name/1, description/1,
    initial_state/1, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, show/1, human_move/2, first_player/1, turn/2,
    swap_turn/2, format_move/3
]).

:- use_module(library(lists)).
:- use_module('../core/input', []).
:- use_module('../core/ui', []).

% ----- Metadata -----

name('Tic-tac-toe').
description('Tablero de 3x3. Por turnos, coloca tu símbolo en una celda libre; gana quien completa una fila, columna o diagonal, o empata si se llena el tablero.').

% ----- State -----

initial_state(state([e,e,e,e,e,e,e,e,e], x)).
first_player(x).
turn(state(_, T), T).

swap_turn(state(Board, Turn), state(Board, Other)) :-
    other(Turn, Other).

other(x, o).
other(o, x).

% ----- Moves -----

legal_move(state(Board, _), position(P)) :-
    nth1(P, Board, e).

apply_move(state(Board, Turn), position(P), state(Board2, Next)) :-
    nth1(P, Board, e, Rest),
    nth1(P, Board2, Turn, Rest),
    other(Turn, Next).

% ----- Terminal -----

terminal(state(Board, _), wins(P)) :-
    has_winner(Board, P),
    !.
terminal(state(Board, _), draw) :-
    \+ member(e, Board),
    !.
terminal(_, ongoing).

possible_line([1,2,3]).
possible_line([4,5,6]).
possible_line([7,8,9]).
possible_line([1,4,7]).
possible_line([2,5,8]).
possible_line([3,6,9]).
possible_line([1,5,9]).
possible_line([3,5,7]).

has_winner(Board, P) :-
    possible_line([I0|Is]),
    nth1(I0, Board, P),
    P \== e,
    forall(member(I, Is), nth1(I, Board, P)).

% ----- Evaluation -----

evaluate(state(Board, Turn), Value) :-
    other(Turn, Opponent),
    score_lines(Board, Turn, S1),
    score_lines(Board, Opponent, S2),
    Value is S1 - S2.

score_lines(Board, P, S) :-
    findall(V,
            ( possible_line(Line),
              score_line(Board, Line, P, V) ),
            Vs),
    sum_list(Vs, S).

score_line(Board, Line, P, V) :-
    findall(C, (member(I, Line), nth1(I, Board, C)), Cells),
    ( has_opponent(Cells, P)
    -> V = 0
    ;  count_equal(Cells, P, N),
       V is N + 1
    ).

has_opponent(Cells, P) :-
    member(C, Cells),
    C \== e,
    C \== P.

count_equal(List, X, N) :-
    findall(1, (member(C, List), C == X), Ones),
    length(Ones, N).

% ----- Show -----

show(state(Board, Turn)) :-
    Board = [A,B,C,D,E,F,G,H,I],
    nl,
    grid('   ┌───┬───┬───┐'),
    row([A,B,C]),
    grid('   ├───┼───┼───┤'),
    row([D,E,F]),
    grid('   ├───┼───┼───┤'),
    row([G,H,I]),
    grid('   └───┴───┴───┘'),
    show_turn(Turn).

grid(Text) :-
    ui:styled_line([fg(cyan)], '~w', [Text]).

grid_cell(Text) :-
    ui:styled([fg(cyan)], '~w', [Text]).

row([A,B,C]) :-
    grid_cell('   │'),
    cell(A), grid_cell('│'),
    cell(B), grid_cell('│'),
    cell(C), grid_cell('│'),
    nl.

cell(e) :- !, ui:styled([], '   ', []).
cell(x) :- !, ui:styled([bold, fg(red)], ' X ', []).
cell(o) :- !, ui:styled([bold, fg(cyan)], ' O ', []).

show_turn(x) :- ui:styled_line([bold, fg(red)], 'Turno: X', []).
show_turn(o) :- ui:styled_line([bold, fg(cyan)], 'Turno: O', []).

% ----- Human input -----

% ----- Optional: readable move format -----

format_move(_, position(P), Formatted) :-
    !,
    Row is (P - 1) // 3 + 1,
    Col is (P - 1) mod 3 + 1,
    format(atom(Formatted), 'fila ~w, columna ~w', [Row, Col]).
format_move(_, Move, Move).

human_move(state(Board, _), position(P)) :-
    repeat,
    input:read_move_atom('Tu movimiento (1-9 o fila+columna 11-33): ', Raw),
    (   cell_position(Raw, P0),
        nth1(P0, Board, e)
    ->  P = P0, !
    ;   ui:error('Posición inválida. Usa 1-9 o fila+columna (11-33).'), fail
    ).

% Two ways to name a cell: its linear position 1-9, or its row and column
% written together (11-33). Both 5 and 22 mean the center.
cell_position(Raw, P) :-
    atom_number(Raw, N),
    integer(N),
    (   N >= 1, N =< 9
    ->  P = N
    ;   N >= 11, N =< 33,
        Row is N // 10,
        Column is N mod 10,
        Row >= 1, Row =< 3,
        Column >= 1, Column =< 3
    ->  P is (Row - 1)*3 + Column
    ).
