% Classic 9x9 Sudoku as a single-player game.
% The puzzle generator and CLP(FD) solver live in puzzles/sudoku.pl; this
% module adapts them to the framework contract and adds the console UI.
% Move format: column row value, for example 16 9 = column 1, row 6, value 9.
% A value of 0 clears a non-given cell.
%
% Optional contract used by main.pl:
%   mode(single)      run a one-player session without Player 2 prompts
%   initial_state/2   receive the difficulty before creating the board
%   hint/2            use the CLP(FD) solver for /hint
%   format_move/3     human-readable moves
%   show_victory/1    final board
:- module(sudoku, [
    name/1, description/1,
    initial_state/1, initial_state/2, legal_move/2, apply_move/3, terminal/2,
    evaluate/2, show/1, human_move/2, first_player/1, turn/2,
    swap_turn/2, mode/1, hint/2, format_move/3, show_victory/1
]).

:- use_module(library(lists)).
:- use_module('../core/input', []).
:- use_module('../core/ui', []).
:- use_module('../puzzles/sudoku', []).

mode(single).

% ----- Metadata -----

name('Sudoku').
description('Tablero de 9x9. Completa las celdas vacías con dígitos del 1 al 9 sin repetir en cada fila, columna o caja de 3x3; las celdas fijas no se pueden modificar y 0 borra una celda escrita.').

% ----- State -----

% state(Puzzle, Board): the givens and the current board, both 81-cell lists.
% main.pl calls initial_state/2 with the chosen difficulty; initial_state/1
% keeps the required contract and uses the default difficulty.
initial_state(State) :-
    initial_state(medium, State).

initial_state(Difficulty, state(Puzzle, Puzzle)) :-
    sudoku_puzzle:generate(Difficulty, Puzzle).

first_player(player1).
turn(state(_, _), player1).
% Single-player: the turn never changes.
swap_turn(State, State).

% ----- Moves -----

% A move may fill an empty cell, correct a written value, or clear it with 0.
% Givens are immutable.
legal_move(state(Puzzle, Board), place(Column, Row, Value)) :-
    between(1, 9, Row),
    between(1, 9, Column),
    sudoku_puzzle:index(Row, Column, I),
    nth1(I, Puzzle, 0),
    nth1(I, Board, Current),
    between(0, 9, Value),
    Current \== Value.

apply_move(state(Puzzle, Board), place(Column, Row, Value),
           state(Puzzle, NewBoard)) :-
    between(0, 9, Value),
    sudoku_puzzle:index(Row, Column, I),
    nth1(I, Puzzle, 0),
    nth1(I, Board, Current, Rest),
    Current \== Value,
    nth1(I, NewBoard, Value, Rest).

% ----- Terminal and evaluation -----

terminal(state(_, Board), Result) :-
    (   sudoku_puzzle:valid_solution(Board)
    ->  Result = wins(player1)
    ;   Result = ongoing
    ).

% Progress metric: number of filled cells. Minimax is not used in single-player
% mode, but the contract requires evaluate/2.
evaluate(state(_, Board), Value) :-
    sudoku_puzzle:empty_count(Board, Empty),
    Value is 81 - Empty.

% ----- Display -----

show(state(Puzzle, Board)) :-
    nl,
    show_board(Puzzle, Board),
    sudoku_puzzle:empty_count(Board, Empty),
    ui:info('Celdas vacías: ~w', [Empty]).

show_board(Puzzle, Board) :-
    ui:styled_line([fg(cyan)], '     1  2  3   4  5  6   7  8  9', []),
    grid('   ┌─────────┬─────────┬─────────┐'),
    conflict_cells(Puzzle, Board, Conflicts),
    show_rows(Puzzle, Board, 1, Conflicts),
    grid('   └─────────┴─────────┴─────────┘').

grid(Text) :-
    ui:styled_line([fg(cyan)], '~w', [Text]).

show_rows(_, _, 10, _) :-
    !.
show_rows(Puzzle, Board, Row, Conflicts) :-
    ui:styled([fg(cyan)], ' ~w │', [Row]),
    show_row(Puzzle, Board, Row, 1, Conflicts),
    nl,
    (   Row =:= 3
    ->  grid('   ├─────────┼─────────┼─────────┤')
    ;   Row =:= 6
    ->  grid('   ├─────────┼─────────┼─────────┤')
    ;   true
    ),
    Row1 is Row + 1,
    show_rows(Puzzle, Board, Row1, Conflicts).

show_row(_, _, _, 10, _) :-
    !.
show_row(Puzzle, Board, Row, Column, Conflicts) :-
    sudoku_puzzle:index(Row, Column, I),
    nth1(I, Board, Value),
    nth1(I, Puzzle, Given),
    write_cell(I, Value, Given, Conflicts),
    (   Column =:= 3
    ->  grid_cell('│')
    ;   Column =:= 6
    ->  grid_cell('│')
    ;   Column =:= 9
    ->  grid_cell('│')
    ;   true
    ),
    Column1 is Column + 1,
    show_row(Puzzle, Board, Row, Column1, Conflicts).

grid_cell(Text) :-
    ui:styled([fg(cyan)], '~w', [Text]).

% Givens stay yellow and player entries stay cyan, including when they take
% part in a conflict: the red background marks the conflict without hiding
% whether the cell was a given. The empty glyph is U+25A0 (black square),
% which fills the cell and stays visible without relying on a background color.
empty_glyph(Glyph) :-
    atom_codes(Glyph, [0x25A0]).

write_cell(I, Value, Given, Conflicts) :-
    (   Given =\= 0
    ->  Base = [bold, fg(yellow)],
        Glyph = Value
    ;   Value =:= 0
    ->  Base = [],
        empty_glyph(Glyph)
    ;   Base = [bold, fg(cyan)],
        Glyph = Value
    ),
    (   memberchk(I, Conflicts)
    ->  Style = [bg(red), underline|Base]
    ;   Style = Base
    ),
    ui:styled(Style, ' ~w ', [Glyph]).

% A filled cell conflicts when it repeats another value in its row, column or
% 3x3 box. Givens are included: showing both cells makes the clash explicit,
% and write_cell/4 keeps their yellow colour.
conflict_cells(_Puzzle, Board, Conflicts) :-
    findall(I, conflicting_cell(Board, I), Is),
    sort(Is, Conflicts).

conflicting_cell(Board, I) :-
    nth1(I, Board, Value),
    Value =\= 0,
    findall(J,
            (   nth1(J, Board, Value),
                J =\= I,
                peer(I, J)
            ),
            Peers),
    Peers \== [].

peer(I, J) :-
    cell_rc(I, R1, C1),
    cell_rc(J, R2, C2),
    (   R1 =:= R2
    ;   C1 =:= C2
    ;   (R1-1) // 3 =:= (R2-1) // 3,
        (C1-1) // 3 =:= (C2-1) // 3
    ).

cell_rc(I, R, C) :-
    R is (I-1) // 9 + 1,
    C is (I-1) mod 9 + 1.

show_victory(state(Puzzle, Board)) :-
    nl,
    ui:title('=== Resultado final ==='),
    show_board(Puzzle, Board),
    nl,
    ui:victory('*** ¡SUDOKU RESUELTO! ***'),
    nl.

% ----- Optional: solver-backed hint -----

hint(state(Puzzle, Board), Move) :-
    sudoku_puzzle:hint(Puzzle, Board, Move).

format_move(_, place(Column, Row, Value), Formatted) :-
    sudoku_puzzle:format_move(place(Column, Row, Value), Formatted).

% ----- Human input -----

human_move(State, Move) :-
    setup_call_cleanup(
        input:set_extra_commands([
            '/solve'-'resuelve el tablero actual y muestra una solución',
            '/check'-'comprueba si el tablero actual sigue teniendo solución'
        ]),
        human_move_loop(State, Move),
        input:clear_extra_commands
    ).

human_move_loop(state(Puzzle, Board), Move) :-
    repeat,
    input:read_move_atom('Movimiento (columna fila valor, 0 borra; ej. 16 9): ', Raw),
    (   Raw == '/solve'
    ->  show_solution(Puzzle, Board),
        fail
    ;   Raw == '/check'
    ->  check_board(Board),
        fail
    ;   sudoku_puzzle:parse_move(Raw, Candidate)
    ->  (   move_error(Puzzle, Board, Candidate, Error)
        ->  ui:error('~w', [Error]),
            fail
        ;   Move = Candidate,
            !
        )
    ;   ui:error('Formato inválido. Usa columna fila valor, por ejemplo 16 9.'),
        fail
    ).

% Fails when the move is valid; otherwise returns a human-readable error.
move_error(Puzzle, Board, place(Column, Row, Value), Error) :-
    sudoku_puzzle:index(Row, Column, I),
    nth1(I, Puzzle, Given),
    nth1(I, Board, Current),
    (   Given =\= 0
    ->  Error = 'No puedes modificar una celda fija.'
    ;   Current =:= Value,
        Error = 'Esa celda ya tiene ese valor.'
    ).

show_solution(Puzzle, Board) :-
    (   sudoku_puzzle:solve(Board, Solution)
    ->  nl, ui:title('Solución:'), show_board(Board, Solution), nl
    ;   sudoku_puzzle:solve(Puzzle, Solution)
    ->  nl,
        ui:warning('El tablero actual no tiene solución.'),
        ui:info('Una solución del puzzle original es:'),
        show_board(Puzzle, Solution),
        nl
    ;   ui:error('No se encontró solución.'), nl
    ).

check_board(Board) :-
    sudoku_puzzle:empty_count(Board, Empty),
    (   sudoku_puzzle:solve(Board, _)
    ->  ui:info('Vas bien: quedan ~w celdas vacías.', [Empty])
    ;   ui:error('El tablero actual no tiene solución; revisa los valores.')
    ),
    nl.
