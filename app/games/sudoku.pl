% Classic 9x9 Sudoku as a single-player game.
% The puzzle generator and CLP(FD) solver live in puzzles/sudoku.pl; this
% module adapts them to the framework contract and adds the console UI.
% Move format: column row value, for example 16 9 = column 1, row 6, value 9.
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
:- use_module('../puzzles/sudoku', []).

mode(single).

% ----- Metadata -----

name('Sudoku').
description('Tablero de 9x9. Completa las celdas vacías con dígitos del 1 al 9 sin repetir en cada fila, columna o caja de 3x3; las celdas fijas no se pueden modificar.').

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

% A move may fill an empty cell or correct a previously written value.
% Givens are immutable.
legal_move(state(Puzzle, Board), place(Column, Row, Value)) :-
    between(1, 9, Row),
    between(1, 9, Column),
    sudoku_puzzle:index(Row, Column, I),
    nth1(I, Puzzle, 0),
    nth1(I, Board, Current),
    between(1, 9, Value),
    Current \== Value.

apply_move(state(Puzzle, Board), place(Column, Row, Value),
           state(Puzzle, NewBoard)) :-
    between(1, 9, Value),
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

show(state(_, Board)) :-
    nl,
    show_board(Board),
    sudoku_puzzle:empty_count(Board, Empty),
    format('Celdas vacías: ~w~n', [Empty]).

show_board(Board) :-
    write('     1 2 3   4 5 6   7 8 9'), nl,
    write('   +-------+-------+-------+'), nl,
    show_rows(Board, 1),
    write('   +-------+-------+-------+'), nl.

show_rows(_, 10) :-
    !.
show_rows(Board, Row) :-
    format(' ~w |', [Row]),
    show_row(Board, Row, 1),
    nl,
    (   Row =:= 3
    ->  write('   +-------+-------+-------+'), nl
    ;   Row =:= 6
    ->  write('   +-------+-------+-------+'), nl
    ;   true
    ),
    Row1 is Row + 1,
    show_rows(Board, Row1).

show_row(_, _, 10) :-
    !.
show_row(Board, Row, Column) :-
    sudoku_puzzle:index(Row, Column, I),
    nth1(I, Board, Value),
    write(' '),
    (   Value =:= 0 -> write('.') ; write(Value) ),
    (   Column =:= 3 -> write(' |')
    ;   Column =:= 6 -> write(' |')
    ;   Column =:= 9 -> write(' |')
    ;   true
    ),
    Column1 is Column + 1,
    show_row(Board, Row, Column1).

show_victory(state(_, Board)) :-
    nl,
    writeln('=== Resultado final ==='),
    show_board(Board),
    nl,
    writeln('*** ¡SUDOKU RESUELTO! ***'),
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
    write('Movimiento (columna fila valor, ej. 16 9): '),
    input:read_move_atom(Raw),
    (   Raw == '/solve'
    ->  show_solution(Puzzle, Board),
        fail
    ;   Raw == '/check'
    ->  check_board(Board),
        fail
    ;   sudoku_puzzle:parse_move(Raw, Candidate)
    ->  (   move_error(Puzzle, Board, Candidate, Error)
        ->  writeln(Error),
            fail
        ;   Move = Candidate,
            !
        )
    ;   writeln('Formato inválido. Usa columna fila valor, por ejemplo 16 9.'),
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
    ->  nl, writeln('Solución:'), show_board(Solution), nl
    ;   sudoku_puzzle:solve(Puzzle, Solution)
    ->  nl,
        writeln('El tablero actual no tiene solución.'),
        writeln('Una solución del puzzle original es:'),
        show_board(Solution),
        nl
    ;   writeln('No se encontró solución.'), nl
    ).

check_board(Board) :-
    sudoku_puzzle:empty_count(Board, Empty),
    (   sudoku_puzzle:solve(Board, _)
    ->  format('Vas bien: quedan ~w celdas vacías.~n', [Empty])
    ;   writeln('El tablero actual no tiene solución; revisa los valores.')
    ),
    nl.
