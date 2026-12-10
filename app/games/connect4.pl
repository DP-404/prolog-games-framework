% Connect 4 on a 6x7 board. Cell index = (Row-1)*7 + Col.
% Move order [4,3,5,2,6,1,7] tries the center first, improving alpha-beta.
% Heuristic: for each 4-window, score own pieces if uncontested.
:- module(connect4, [
    name/1, description/1,
    initial_state/1, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, show/1, human_move/2, first_player/1, turn/2,
    swap_turn/2, search_depth/1, format_move/3
]).

:- use_module(library(lists)).
:- use_module('../core/input', []).
:- use_module('../core/ui', []).

% ----- Metadata -----

name('Conecta 4').
description('Tablero de 6x7. Por turnos, deja caer una ficha en una columna y ocupa la posición libre más baja; gana quien alinea cuatro fichas en cualquier dirección.').

% ----- State -----

initial_state(state([
    e,e,e,e,e,e,e,
    e,e,e,e,e,e,e,
    e,e,e,e,e,e,e,
    e,e,e,e,e,e,e,
    e,e,e,e,e,e,e,
    e,e,e,e,e,e,e
], x)).
first_player(x).
turn(state(_, T), T).
search_depth(4).

swap_turn(state(Board, Turn), state(Board, Other)) :- other(Turn, Other).

other(x, o).
other(o, x).

% ----- Moves -----

move_order([4,3,5,2,6,1,7]).

legal_move(state(Board, _), drop(Col)) :-
    move_order(Order),
    member(Col, Order),
    column_count(Board, Col, K),
    K < 6.

apply_move(state(Board, Turn), drop(Col), state(Board2, Next)) :-
    column_count(Board, Col, K),
    Row is 6 - K,
    Index is (Row-1)*7 + Col,
    nth1(Index, Board, e, Rest),
    nth1(Index, Board2, Turn, Rest),
    other(Turn, Next).

column_count(Board, Col, K) :-
    col_indexes(Col, Is),
    findall(I, (member(I, Is), nth1(I, Board, E), E \== e), Filled),
    length(Filled, K).

col_indexes(Col, [I1, I2, I3, I4, I5, I6]) :-
    I1 is Col,
    I2 is Col + 7,
    I3 is Col + 14,
    I4 is Col + 21,
    I5 is Col + 28,
    I6 is Col + 35.

% ----- Terminal -----

terminal(state(Board, _), wins(P)) :- winner(Board, P), !.
terminal(state(Board, _), draw) :- \+ member(e, Board), !.
terminal(_, ongoing).

winner(Board, P) :- winner_cells(Board, P, _).

winner_cells(Board, P, Cells) :-
    line(Cells),
    Cells = [I1, I2, I3, I4],
    nth1(I1, Board, P), P \== e,
    nth1(I2, Board, P),
    nth1(I3, Board, P),
    nth1(I4, Board, P).

line([I1, I2, I3, I4]) :-
    (   between(1, 6, R), between(1, 4, C),
        I1 is (R-1)*7 + C, I2 is I1+1, I3 is I1+2, I4 is I1+3
    ;   between(1, 3, R), between(1, 7, C),
        I1 is (R-1)*7 + C, I2 is I1+7, I3 is I1+14, I4 is I1+21
    ;   between(1, 3, R), between(1, 4, C),
        I1 is (R-1)*7 + C, I2 is I1+8, I3 is I1+16, I4 is I1+24
    ;   between(4, 6, R), between(1, 4, C),
        I1 is (R-1)*7 + C, I2 is I1-6, I3 is I1-12, I4 is I1-18
    ).

% ----- Evaluation -----

evaluate(state(Board, Turn), Value) :-
    other(Turn, Opp),
    score_for(Board, Turn, S1),
    score_for(Board, Opp, S2),
    Value is S1 - S2.

score_for(Board, P, S) :-
    findall(V, (line(L), line_score(Board, L, P, V)), Vs),
    sum_list(Vs, S).

line_score(Board, Line, P, V) :-
    findall(C, (member(I, Line), nth1(I, Board, C)), Cells),
    (   contains_other(Cells, P)
    ->  V = 0
    ;   count_pieces(Cells, P, N),
        weight(N, V)
    ).

contains_other(Cells, P) :-
    member(C, Cells), C \== e, C \== P.

count_pieces(Cells, P, N) :-
    findall(1, (member(C, Cells), C == P), L),
    length(L, N).

weight(0, 0).
weight(1, 1).
weight(2, 10).
weight(3, 50).

% ----- Show -----

show(state(Board, Turn)) :-
    nl,
    ui:styled_line([fg(cyan)], '    1   2   3   4   5   6   7', []),
    grid('  ┌───┬───┬───┬───┬───┬───┬───┐'),
    (   winner_cells(Board, _, Cells)
    ->  Highlight = Cells
    ;   Highlight = []
    ),
    show_rows(Board, 1, Highlight),
    grid('  └───┴───┴───┴───┴───┴───┴───┘'),
    show_turn(Turn).

grid(Text) :-
    ui:styled_line([fg(cyan)], '~w', [Text]).

grid_cell(Text) :-
    ui:styled([fg(cyan)], '~w', [Text]).

show_rows(_, 7, _) :- !.
show_rows(Board, R, Highlight) :-
    Start is (R-1)*7 + 1,
    End is R*7,
    grid_cell('  │'),
    show_row(Board, Start, End, Highlight),
    nl,
    (   R < 6
    ->  grid('  ├───┼───┼───┼───┼───┼───┼───┤')
    ;   true
    ),
    R1 is R + 1,
    show_rows(Board, R1, Highlight).

show_row(_, I, End, _) :- I > End, !.
show_row(Board, I, End, Highlight) :-
    nth1(I, Board, C),
    fmt_cell(I, C, Highlight),
    grid_cell('│'),
    I1 is I + 1,
    show_row(Board, I1, End, Highlight).

% Winning cells keep their colour and gain an underline.
fmt_cell(I, C, Highlight) :-
    (   memberchk(I, Highlight)
    ->  fmt_winner(C)
    ;   fmt_normal(C)
    ).

fmt_winner(x) :- !, ui:styled([bold, underline, fg(red)], ' ● ', []).
fmt_winner(o) :- !, ui:styled([bold, underline, fg(yellow)], ' ● ', []).
fmt_winner(e) :- !, ui:styled([faint, underline], ' · ', []).

fmt_normal(e) :- !, ui:styled([faint], ' · ', []).
fmt_normal(x) :- !, ui:styled([bold, fg(red)], ' ● ', []).
fmt_normal(o) :- !, ui:styled([bold, fg(yellow)], ' ● ', []).

show_turn(x) :- ui:styled_line([bold, fg(red)], 'Turno: X', []).
show_turn(o) :- ui:styled_line([bold, fg(yellow)], 'Turno: O', []).

% ----- Human input -----

% ----- Optional: readable move format -----

format_move(_, drop(Col), Formatted) :-
    !,
    format(atom(Formatted), 'columna ~w', [Col]).
format_move(_, Move, Move).

human_move(state(Board, _), drop(Col)) :-
    repeat,
    ui:prompt('Columna (1-7): '),
    input:read_move(Col),
    (   integer(Col), Col >= 1, Col =< 7,
        column_count(Board, Col, K), K < 6
    ->  !
    ;   ui:error('Columna inválida o llena.'), fail
    ).
