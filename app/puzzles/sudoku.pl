% Classic 9x9 Sudoku: unique-solution generation, CLP(FD) solving and a DCG
% move parser. A board is a list of 81 cells in row-major order; 0 marks an
% empty cell. Easy and medium puzzles are dug from a random complete grid,
% keeping the single-solution invariant; hard ones use a known 17-clue puzzle
% under random symmetries.
:- module(sudoku_puzzle, [
    generate/2,
    solve/2,
    unique_solution/1,
    valid_solution/1,
    parse_move/2,
    format_move/2,
    hint/3,
    index/3,
    empty_count/2
]).

:- use_module(library(clpfd)).
:- use_module(library(lists)).
:- use_module(library(random)).
:- use_module(library(apply)).

% ----- Difficulty -----

% Number of pre-filled cells. More givens means an easier puzzle. 17 is the
% minimum that still guarantees a unique solution.
difficulty_givens(easy, 35).
difficulty_givens(medium, 26).
difficulty_givens(hard, 17).

% ----- Generation -----

generate(Difficulty, Puzzle) :-
    difficulty_givens(Difficulty, Givens),
    (   Givens =:= 17
    ->  random_17_clue_puzzle(Puzzle)
    ;   generate_unique(Givens, 5, Puzzle)
    ->  true
    ;   throw(error(sudoku_generation_failed(Difficulty), generate/2))
    ).

% A random removal order may fail to reach the requested number of givens, so
% retry with a fresh complete grid. The first successful attempt is kept.
generate_unique(Givens, Attempts, Puzzle) :-
    Attempts > 0,
    random_complete_grid(Grid),
    numlist(1, 81, Indices),
    random_permutation(Indices, Order),
    dig_unique(Order, Grid, 81, Givens, Puzzle, FinalCount),
    FinalCount =:= Givens,
    !.
generate_unique(Givens, Attempts, Puzzle) :-
    Attempts > 1,
    Attempts1 is Attempts - 1,
    generate_unique(Givens, Attempts1, Puzzle).

% Random digging almost never reaches the theoretical minimum of 17 givens,
% so the hard difficulty starts from a known 17-clue puzzle. Relabelling the
% digits and permuting bands, stacks, lines and (optionally) transposing the
% grid are Sudoku symmetries: the puzzle stays unique and equally hard.
random_17_clue_puzzle(Puzzle) :-
    base_17_clues(Base),
    random_permutation([1,2,3,4,5,6,7,8,9], Digits),
    random_line_order(OrderA),
    random_line_order(OrderB),
    random_between(0, 1, Transpose),
    findall(Value,
            (   member(A, OrderA),
                member(B, OrderB),
                (   Transpose =:= 1
                ->  Row = B, Column = A
                ;   Row = A, Column = B
                ),
                base_clue(Base, Row, Column, Clue),
                (   Clue =:= 0
                ->  Value = 0
                ;   nth1(Clue, Digits, Value)
                )
            ),
            Puzzle).

base_clue(Base, Row, Column, Clue) :-
    I is (Row - 1)*9 + Column,
    nth1(I, Base, Clue).

base_17_clues([
    0,0,0,0,0,0,0,1,0,
    4,0,0,0,0,0,0,0,0,
    0,2,0,0,0,0,0,0,0,
    0,0,0,0,5,0,4,0,7,
    0,0,8,0,0,0,3,0,0,
    0,0,1,0,9,0,0,0,0,
    3,0,0,4,0,0,2,0,0,
    0,5,0,1,0,0,0,0,0,
    0,0,0,8,0,6,0,0,0
]).

% Remove a cell only if the remaining puzzle still has a unique solution.
% Stop as soon as the target number of givens is reached.
dig_unique([], Grid, Count, _, Grid, Count).
dig_unique([I|Is], Grid, Count, Target, Puzzle, FinalCount) :-
    replace_at(Grid, I, 0, Candidate),
    (   unique_solution(Candidate)
    ->  Count1 is Count - 1,
        (   Count1 =< Target
        ->  Puzzle = Candidate,
            FinalCount = Count1
        ;   dig_unique(Is, Candidate, Count1, Target, Puzzle, FinalCount)
        )
    ;   dig_unique(Is, Grid, Count, Target, Puzzle, FinalCount)
    ).

% A complete grid from the standard base pattern, with digits, row bands and
% column stacks permuted independently.
random_complete_grid(Grid) :-
    random_permutation([1,2,3,4,5,6,7,8,9], Digits),
    random_line_order(Rows),
    random_line_order(Columns),
    findall(V,
            ( member(R, Rows),
              member(C, Columns),
              base_value(R, C, Base),
              nth1(Base, Digits, V)
            ),
            Grid).

base_value(R, C, V) :-
    R0 is R - 1,
    C0 is C - 1,
    V is ((R0*3 + R0//3 + C0) mod 9) + 1.

random_line_order(Order) :-
    random_permutation([1,2,3], Bands),
    maplist(random_band_lines, Bands, Groups),
    append(Groups, Order).

random_band_lines(Band, Lines) :-
    random_permutation([1,2,3], Local),
    maplist(line_in_band(Band), Local, Lines).

line_in_band(Band, Local, Line) :-
    Line is (Band - 1)*3 + Local.

replace_at(Board, I, Value, NewBoard) :-
    nth1(I, Board, _, Rest),
    nth1(I, NewBoard, Value, Rest).

% ----- CLP(FD) model and solver -----

solve(Board, Solution) :-
    length(Board, 81),
    board_vars(Board, Vars),
    Vars ins 1..9,
    sudoku_constraints(Vars),
    labeling([ff], Vars),
    Solution = Vars.

% True when the board, with its empty cells, has exactly one completion.
unique_solution(Board) :-
    length(Board, 81),
    board_vars(Board, Vars),
    Vars ins 1..9,
    sudoku_constraints(Vars),
    findnsols(2, Vars, labeling([ff], Vars), Solutions),
    length(Solutions, 1).

valid_solution(Board) :-
    length(Board, 81),
    maplist(integer, Board),
    Board ins 1..9,
    sudoku_constraints(Board).

% Replaces each empty cell with a fresh CLP(FD) variable; givens stay fixed.
board_vars([], []).
board_vars([0|Cells], [_|Vars]) :-
    !,
    board_vars(Cells, Vars).
board_vars([Cell|Cells], [Cell|Vars]) :-
    integer(Cell),
    !,
    board_vars(Cells, Vars).

sudoku_constraints(Vars) :-
    segments(Vars, 9, Rows),
    maplist(all_distinct, Rows),
    transpose(Rows, Columns),
    maplist(all_distinct, Columns),
    boxes(Rows, Boxes),
    maplist(all_distinct, Boxes).

segments([], _, []).
segments(List, N, [Segment|Rest]) :-
    length(Segment, N),
    append(Segment, Tail, List),
    segments(Tail, N, Rest).

% Rows are grouped in bands of three. Each band becomes three boxes by
% transposing its row segments and appending the three segments of a stack.
boxes(Rows, Boxes) :-
    segments(Rows, 3, Bands),
    maplist(band_boxes, Bands, Grouped),
    append(Grouped, Boxes).

band_boxes(Band, Boxes) :-
    maplist(row_segments, Band, RowSegments),
    transpose(RowSegments, StackSegments),
    maplist(append, StackSegments, Boxes).

row_segments(Row, Segments) :-
    segments(Row, 3, Segments).

index(Row, Column, I) :-
    I is (Row - 1)*9 + Column.

index_to_rc(I, Row, Column) :-
    Row is (I - 1)//9 + 1,
    Column is (I - 1) mod 9 + 1.

% ----- Hints -----

% Prefer a completion of the current board. If the player has made it
% inconsistent, fall back to the puzzle and point at a cell to correct.
hint(Puzzle, Board, place(Column, Row, Value)) :-
    (   once(solve(Board, Solution))
    ->  first_empty(Board, Solution, Column, Row, Value)
    ;   once(solve(Puzzle, Solution)),
        first_difference(Puzzle, Board, Solution, Column, Row, Value)
    ).

first_empty(Board, Solution, Column, Row, Value) :-
    nth1(I, Board, 0),
    nth1(I, Solution, Value),
    index_to_rc(I, Row, Column),
    !.

% If the board is inconsistent, point at a filled non-given cell that differs
% from the puzzle's solution, so the hint corrects the mistake.
first_difference(Puzzle, Board, Solution, Column, Row, Value) :-
    nth1(I, Puzzle, 0),
    nth1(I, Board, Current),
    Current =\= 0,
    nth1(I, Solution, Value),
    Current =\= Value,
    index_to_rc(I, Row, Column),
    !.

% ----- Move parsing (DCG) -----

% Accepts 169, 16 9, 1 6 9 and the same forms with commas or colons.
% The value may be 0, which clears a non-given cell.
parse_move(Atom, Move) :-
    atom_chars(Atom, Chars),
    phrase(sudoku_move(Move), Chars).

sudoku_move(place(Column, Row, Value)) -->
    separator,
    digit(Column),
    separator,
    digit(Row),
    separator,
    value_digit(Value),
    separator.

digit(D) -->
    [C],
    { char_type(C, digit),
      atom_number(C, D),
      D >= 1,
      D =< 9
    }.

value_digit(D) -->
    [C],
    { char_type(C, digit),
      atom_number(C, D),
      D >= 0,
      D =< 9
    }.

separator -->
    [C],
    { char_type(C, space)
    ; memberchk(C, [',', ';', '-', ':'])
    },
    separator.
separator --> [].

format_move(place(Column, Row, Value), Atom) :-
    format(atom(Atom), '~w~w ~w (columna ~w, fila ~w, valor ~w)',
           [Column, Row, Value, Column, Row, Value]).

% ----- Small board queries -----

empty_count(Board, N) :-
    findall(1, (member(Cell, Board), Cell == 0), Empty),
    length(Empty, N).
