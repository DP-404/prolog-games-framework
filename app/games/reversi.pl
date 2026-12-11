% Reversi (Othello) on an 8x8 board. Cell index = (R-1)*8 + C.
% e = empty, x / o = pieces. Placing flips opponent pieces in any direction
% where they are bracketed by own pieces. Pass when no legal move exists.
% Heuristic: pieces + 10*corner_pieces + 5*available_moves.
%
% Optional contract (main.pl uses current_predicate to detect):
%   format_move/3    - human-readable move string
%   show_victory/1   - end-of-game visualization
:- module(reversi, [
    name/1, description/1,
    initial_state/1, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, show/1, human_move/2, first_player/1, turn/2,
    swap_turn/2, search_depth/1, format_move/3, show_victory/1
]).

:- use_module(library(lists)).
:- use_module('../core/input', []).
:- use_module('../core/ui', []).

% ----- Metadata -----

name('Reversi').
description('Tablero de 8x8. Coloca fichas para encerrar fichas rivales entre dos propias y voltearlas; si no hay jugadas legales pasas el turno. Gana quien tiene más fichas al final.').

% ----- State -----

initial_state(state(Board, x)) :- initial_board(Board).

first_player(x).
turn(state(_, T), T).
search_depth(4).

swap_turn(state(B, T), state(B, O)) :- other(T, O).

other(x, o).
other(o, x).

% ----- Board utilities -----

initial_board(B) :-
    numlist(1, 64, Is),
    maplist(initial_cell, Is, B).

initial_cell(I, P) :-
    index_to_rc(I, R, C),
    (   R =:= 4, C =:= 4 -> P = o
    ;   R =:= 4, C =:= 5 -> P = x
    ;   R =:= 5, C =:= 4 -> P = x
    ;   R =:= 5, C =:= 5 -> P = o
    ;   P = e
    ).

index_to_rc(I, R, C) :-
    R is (I-1) // 8 + 1,
    C is (I-1) mod 8 + 1.

rc_to_index(R, C, I) :- I is (R-1)*8 + C.

in_board(R, C) :- R >= 1, R =< 8, C >= 1, C =< 8.

replace_at(Board, I, NewVal, NewBoard) :-
    nth1(I, Board, _, Rest),
    nth1(I, NewBoard, NewVal, Rest).

% ----- Directions -----

dir(-1, -1). dir(-1, 0). dir(-1, 1).
dir( 0, -1).             dir( 0, 1).
dir( 1, -1). dir( 1, 0). dir( 1, 1).

% ----- Flip logic -----

flipped_in_dir(Board, I, DR, DC, Turn, Flipped) :-
    index_to_rc(I, R, C),
    other(Turn, Opp),
    walk_collect(Board, R, C, DR, DC, Opp, Turn, [], Flipped).

% Walks in one direction. Accumulates opponent indices until it hits a
% own piece (success) or anything else (failure).
walk_collect(Board, R, C, DR, DC, Opp, Turn, Acc, Flipped) :-
    R1 is R + DR, C1 is C + DC,
    in_board(R1, C1),
    rc_to_index(R1, C1, I1),
    nth1(I1, Board, P1),
    (   P1 == Opp
    ->  walk_collect(Board, R1, C1, DR, DC, Opp, Turn, [I1|Acc], Flipped)
    ;   P1 == Turn, Acc \== []
    ->  reverse(Acc, Flipped)
    ).

all_flips(Board, I, Turn, Flips) :-
    findall(F, (dir(DR, DC), flipped_in_dir(Board, I, DR, DC, Turn, F)), Lists),
    append(Lists, Flips).

flip_pieces(Board, [], _, Board) :- !.
flip_pieces(Board, [I|Is], Turn, BoardOut) :-
    replace_at(Board, I, Turn, B1),
    flip_pieces(B1, Is, Turn, BoardOut).

% ----- Legal moves -----

% A "real move" is placing a piece at an empty cell that flips at least one
% opponent piece in some direction. This is the single source of truth for
% move legality; has_any_real_move_for/2 reuses it.
real_move(state(Board, Turn), I) :-
    nth1(I, Board, e),
    once((dir(DR, DC),
          flipped_in_dir(Board, I, DR, DC, Turn, Flipped),
          Flipped \== [])).

has_any_real_move_for(Board, Turn) :-
    once(real_move(state(Board, Turn), _)).

legal_move(State, place(I)) :-
    real_move(State, I).

% Pass is legal only when we have no moves AND the opponent does.
legal_move(state(Board, Turn), pass) :-
    \+ has_any_real_move_for(Board, Turn),
    other(Turn, Opp),
    has_any_real_move_for(Board, Opp),
    !.

% ----- Apply -----

apply_move(state(Board, Turn), place(I), state(BoardOut, Next)) :-
    all_flips(Board, I, Turn, Flips),
    replace_at(Board, I, Turn, B1),
    flip_pieces(B1, Flips, Turn, BoardOut),
    other(Turn, Next).

apply_move(state(Board, Turn), pass, state(Board, Next)) :-
    other(Turn, Next).

% ----- Terminal -----

terminal(state(Board, Turn), Result) :-
    \+ has_any_real_move_for(Board, Turn),
    other(Turn, Opp),
    \+ has_any_real_move_for(Board, Opp),
    !,
    compute_result(Board, Result).
terminal(_, ongoing).

compute_result(Board, Result) :-
    count(Board, x, Cx),
    count(Board, o, Co),
    (   Cx > Co -> Result = wins(x)
    ;   Co > Cx -> Result = wins(o)
    ;   Result = draw
    ).

% ----- Evaluation -----

evaluate(state(Board, Turn), Value) :-
    other(Turn, Opp),
    score_for(Board, Turn, S1),
    score_for(Board, Opp, S2),
    Value is S1 - S2.

score_for(Board, Turn, S) :-
    count(Board, Turn, Pieces),
    corner_count(Board, Turn, Corners),
    mobility(Board, Turn, Moves),
    S is Pieces + 10*Corners + 5*Moves.

count(Board, P, N) :-
    findall(1, (member(C, Board), C == P), L),
    length(L, N).

corner_count(Board, Turn, N) :-
    Corners = [1, 8, 57, 64],
    findall(1, (member(I, Corners), nth1(I, Board, Turn)), L),
    length(L, N).

mobility(Board, Turn, N) :-
    findall(I, real_move(state(Board, Turn), I), Is),
    length(Is, N).

% ----- Show -----

show(state(Board, Turn)) :-
    nl,
    findall(I, real_move(state(Board, Turn), I), Moves),
    letter_map(Moves, Map),
    ui:styled_line([fg(cyan)], '     1   2   3   4   5   6   7   8', []),
    grid('   ┌───┬───┬───┬───┬───┬───┬───┬───┐'),
    show_rows(Board, 1, Map),
    grid('   └───┴───┴───┴───┴───┴───┴───┴───┘'),
    show_turn(Turn),
    (   Moves == []
    ->  true
    ;   nl,
        ui:title('Movimientos legales:'),
        show_move_list(Moves, Map, 1)
    ).

grid(Text) :-
    ui:styled_line([fg(cyan)], '~w', [Text]).

grid_cell(Text) :-
    ui:styled([fg(cyan)], '~w', [Text]).

% Legal cells are labeled a, b, c, ... to make them visible on the board.
letter_map(Moves, Map) :-
    findall(L-I, (nth1(N, Moves, I), nth_letter(N, L)), Map).

nth_letter(N, L) :-
    N =< 26,
    Code is 0'a + N - 1,
    atom_codes(L, [Code]).

show_rows(_, 9, _) :- !.
show_rows(Board, R, Map) :-
    ui:styled([fg(cyan)], ' ~w │', [R]),
    show_row(Board, R, 1, Map),
    nl,
    (   R < 8
    ->  grid('   ├───┼───┼───┼───┼───┼───┼───┼───┤')
    ;   true
    ),
    R1 is R + 1,
    show_rows(Board, R1, Map).

show_row(_, _, 9, _) :- !.
show_row(Board, R, C, Map) :-
    rc_to_index(R, C, I),
    nth1(I, Board, P),
    fmt_cell(I, P, Map),
    grid_cell('│'),
    C1 is C + 1,
    show_row(Board, R, C1, Map).

% Player 1 is red, player 2 is cyan; legal empty cells show their green letter.
fmt_cell(I, e, Map) :-
    memberchk(L-I, Map),
    !,
    ui:styled([bold, fg(green)], ' ~w ', [L]).
fmt_cell(_, e, _) :- !, ui:styled([faint], ' · ', []).
fmt_cell(_, x, _) :- !, ui:styled([bold, fg(red)], ' ● ', []).
fmt_cell(_, o, _) :- !, ui:styled([bold, fg(cyan)], ' ● ', []).

show_turn(x) :- ui:styled_line([bold, fg(red)], 'Turno: Jugador 1', []).
show_turn(o) :- ui:styled_line([bold, fg(cyan)], 'Turno: Jugador 2', []).

show_move_list([], _, _).
show_move_list([I|Rest], Map, N) :-
    memberchk(L-I, Map),
    index_to_rc(I, R, C),
    ui:styled_line([fg(green)], '  ~w. ~w → (~w,~w)', [N, L, R, C]),
    N1 is N + 1,
    show_move_list(Rest, Map, N1).

% ----- Optional: victory visualization -----

show_victory(state(Board, _)) :-
    count(Board, x, Cx),
    count(Board, o, Co),
    build_victory_board(Cx, Co, VB),
    nl,
    ui:title('=== Resultado final ==='),
    ui:styled_line([fg(cyan)], '     1   2   3   4   5   6   7   8', []),
    grid('   ┌───┬───┬───┬───┬───┬───┬───┬───┐'),
    show_victory_rows(VB, 1),
    grid('   └───┴───┴───┴───┴───┴───┴───┴───┘'),
    nl,
    ui:styled_line([bold, fg(red)], 'Jugador 1: ~w', [Cx]),
    ui:styled_line([bold, fg(cyan)], 'Jugador 2: ~w', [Co]),
    nl,
    (   Cx > Co -> ui:victory('*** ¡GANA JUGADOR 1! ***')
    ;   Co > Cx -> ui:victory('*** ¡GANA JUGADOR 2! ***')
    ;   ui:draw('*** EMPATE ***')
    ),
    nl.

% Bars of pieces: first Cx cells are x, last Co cells are o, gap in middle.
build_victory_board(Cx, Co, Board) :-
    numlist(1, 64, Indices),
    maplist(cell_for(Cx, Co), Indices, Board).

cell_for(Cx, _, I, x) :- I =< Cx, !.
cell_for(_, Co, I, o) :- I > 64 - Co, !.
cell_for(_, _, _, e).

show_victory_rows(_, 9) :- !.
show_victory_rows(Board, R) :-
    ui:styled([fg(cyan)], ' ~w │', [R]),
    show_victory_row(Board, R, 1),
    nl,
    (   R < 8
    ->  grid('   ├───┼───┼───┼───┼───┼───┼───┼───┤')
    ;   true
    ),
    R1 is R + 1,
    show_victory_rows(Board, R1).

% Player 1 is red, player 2 is cyan; the count uses the same colours.
show_victory_row(_, _, 9) :- !.
show_victory_row(Board, R, C) :-
    rc_to_index(R, C, I),
    nth1(I, Board, P),
    (   P == x -> ui:styled([bold, fg(red)], ' ● ', [])
    ;   P == o -> ui:styled([bold, fg(cyan)], ' ● ', [])
    ;   ui:styled([faint], ' · ', [])
    ),
    grid_cell('│'),
    C1 is C + 1,
    show_victory_row(Board, R, C1).

% ----- Optional: readable move format -----

format_move(State, place(I), Formatted) :-
    !,
    index_to_rc(I, R, C),
    (   findall(J, real_move(State, J), Moves),
        nth1(N, Moves, I),
        nth_letter(N, L)
    ->  format(atom(Formatted), '~w → (~w,~w)', [L, R, C])
    ;   format(atom(Formatted), '(~w,~w)', [R, C])
    ).
format_move(_, pass, pass) :- !.
format_move(_, Move, Move).

% ----- Human input -----

human_move(State, Move) :-
    findall(I, real_move(State, I), Moves),
    (   Moves == []
    ->  ui:warning('(sin movimientos legales, pasas)'),
        Move = pass
    ;   length(Moves, N),
        nth_letter(N, LastL),
        letter_map(Moves, Map),
        repeat,
        input:read_move_atom('Elige movimiento (a-~w o 1-~w): ',
                             [LastL, N], Raw),
        (   parse_move(Raw, Moves, Map, I)
        ->  Move = place(I), !
        ;   ui:error('Movimiento inválido.'), fail
        )
    ).

% Accepts either a letter (a..) or a number (1..N) matching the move list.
parse_move(Input, Moves, Map, I) :-
    atom(Input),
    (   atom_number(Input, N),
        integer(N)
    ->  nth1(N, Moves, I)
    ;   downcase_atom(Input, Lower),
        memberchk(Lower-I, Map)
    ).
