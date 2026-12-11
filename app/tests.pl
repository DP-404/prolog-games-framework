% Plunit suite covering the contract of every game, plus the internal
% state-management predicates of core/input.pl and the command language.
% Run with:
%   swipl -g "load_files('tests.pl'), run_tests, halt" -t halt -q
:- module(tests, []).

:- use_module(library(plunit)).
:- use_module(library(random)).
:- use_module('core/dispatch', []).
:- use_module('core/input', []).
:- use_module('core/ui', []).
:- use_module('search/minimax', []).
:- use_module('core/registry', []).
:- use_module('core/trace', []).

:- ignore(registry:load_game(nim)),
   ignore(registry:load_game(tictactoe)),
   ignore(registry:load_game(connect4)),
   ignore(registry:load_game(reversi)),
   ignore(registry:load_game(sudoku)).

% ----- Shared test helpers -----

empty_board(N, Board) :-
    length(Board, N),
    maplist(=(e), Board).

zero_board(N, Board) :-
    length(Board, N),
    maplist(=(0), Board).

place_pieces([], _, Board, Board).
place_pieces([I|Is], Piece, Board0, Board) :-
    nth1(I, Board0, _, Rest),
    nth1(I, Board1, Piece, Rest),
    place_pieces(Is, Piece, Board1, Board).

two_color_board(Nx, No, Board) :-
    length(Xs, Nx),
    maplist(=(x), Xs),
    length(Os, No),
    maplist(=(o), Os),
    append(Xs, Os, Board).

% Random playout used by the property tests: pick legal moves until the game
% reaches a terminal state. A state that is not terminal must have a legal
% move (no deadlocks) and the playout must finish within Max plies.
play_to_end(Game, State, Max) :-
    play_to_end(Game, State, 0, Max).

play_to_end(Game, State, N, Max) :-
    once(dispatch:terminal(Game, State, Res)),
    (   Res \= ongoing
    ->  assertion(N =< Max)
    ;   assertion(N < Max),
        findall(Move, dispatch:legal_move(Game, State, Move), Moves),
        assertion(Moves \== []),
        random_member(Move, Moves),
        dispatch:apply_move(Game, State, Move, Next),
        N1 is N + 1,
        play_to_end(Game, Next, N1, Max)
    ).

% Closures registered from this module. They only work if input: stores them
% qualified with the caller's module (tests), not with input.
my_hint(Value, suggested(Value)).
my_undo.

% Feed Lines to user_input for the duration of Goal. Used to exercise the
% command loop without touching the real terminal.
with_input_lines(Lines, Goal) :-
    tmp_file(prompt_test, File),
    setup_call_cleanup(
        ( open(File, write, W),
          forall(member(Line, Lines), format(W, '~w~n', [Line])),
          close(W)
        ),
        with_input_file(File, Goal),
        catch(delete_file(File), _, true)).

with_input_file(File, Goal) :-
    open(File, read, In),
    stream_property(Old, alias(user_input)),
    setup_call_cleanup(
        set_stream(In, alias(user_input)),
        Goal,
        ( set_stream(Old, alias(user_input)),
          close(In)
        )).

% Every move in a principal variation must be legal in the state where the
% search played it.
replay_line(_, _, []).
replay_line(Game, State, [Move|Moves]) :-
    once(dispatch:legal_move(Game, State, Move)),
    dispatch:apply_move(Game, State, Move, Next),
    replay_line(Game, Next, Moves).

fill_column(Board0, Col, N, Board) :-
    (   N =:= 0
    ->  Board = Board0
    ;   connect4:apply_move(state(Board0, x), drop(Col), state(Board1, _)),
        N1 is N - 1,
        fill_column(Board1, Col, N1, Board)
    ).

% ----- Nim -----
:- begin_tests(nim).

test(nim_initial, [true(S == state([3,4,5], player1))]) :-
    nim:initial_state(S).

test(nim_legal_count, [true(N == 12)]) :-
    findall(M, nim:legal_move(state([3,4,5], player1), M), Ms),
    length(Ms, N).

test(nim_apply, [true(S2 == state([0,4,5], player2))]) :-
    nim:apply_move(state([3,4,5], player1), remove(1,3), S2).

test(nim_terminal_win, [true(R == wins(player2))]) :-
    nim:terminal(state([0,0,0], player1), R).

test(nim_terminal_ongoing, [true(R == ongoing)]) :-
    nim:terminal(state([1,0,0], player1), R).

test(nim_turn, [true(T == player2)]) :-
    nim:turn(state([3,4,5], player2), T).

test(nim_evaluate_winning, [true(V == 988)]) :-
    nim:evaluate(state([3,4,5], player1), V).

test(nim_best_move_unique_win, [true(M == remove(1,2))]) :-
    minimax:best_move(nim, state([3,4,5], player1), 8, M).

test(nim_swap_turn) :-
    nim:swap_turn(state([3,4,5], player1), S2),
    assertion(S2 == state([3,4,5], player2)).

test(nim_no_search_depth, [fail]) :-
    current_predicate(nim:search_depth/1).

test(nim_first_player, [true(P == player1)]) :-
    nim:first_player(P).

test(nim_legal_rejects_empty_pile, [fail]) :-
    nim:legal_move(state([0,4,5], player1), remove(1,1)).

test(nim_legal_rejects_too_many, [fail]) :-
    nim:legal_move(state([3,4,5], player1), remove(1,4)).

test(nim_terminal_winner_depends_on_turn, [true(R == wins(player1))]) :-
    nim:terminal(state([0,0,0], player2), R).

test(nim_evaluate_losing_position, [true(V == -998)]) :-
    nim:evaluate(state([1,1,0], player1), V).

test(nim_show_no_crash) :-
    with_output_to(atom(_), nim:show(state([3,4,5], player1))).

test(nim_show_uses_pieces) :-
    with_output_to(atom(Out), nim:show(state([3,4,5], player1))),
    atom_codes(Out, Codes),
    assertion(memberchk(0x25CF, Codes)).

:- end_tests(nim).

% ----- Tic-tac-toe -----
:- begin_tests(tictactoe).

test(ttt_initial, [true(B == [e,e,e,e,e,e,e,e,e]), true(T == x)]) :-
    tictactoe:initial_state(state(B, T)).

test(ttt_legal_count, [true(N == 9)]) :-
    findall(M, tictactoe:legal_move(state([e,e,e,e,e,e,e,e,e], x), M), Ms),
    length(Ms, N).

test(ttt_terminal_x_wins_row, [true(R == wins(x))]) :-
    tictactoe:terminal(state([x,x,x, o,o,e, e,e,e], o), R).

test(ttt_terminal_x_wins_col, [true(R == wins(x))]) :-
    tictactoe:terminal(state([x,o,e, x,o,e, x,e,e], o), R).

test(ttt_terminal_x_wins_diag, [true(R == wins(x))]) :-
    tictactoe:terminal(state([x,o,e, o,x,e, e,o,x], o), R).

test(ttt_terminal_draw, [true(R == draw)]) :-
    tictactoe:terminal(state([x,o,x, x,o,o, o,x,x], x), R).

test(ttt_terminal_ongoing, [true(R == ongoing)]) :-
    tictactoe:terminal(state([x,e,e, e,o,e, e,e,e], x), R).

test(ttt_best_move_immediate_win) :-
    minimax:best_move(tictactoe, state([x,x,e, o,o,e, e,e,e], x), 4, M),
    assertion(M == position(3)).

test(ttt_first_player, [true(P == x)]) :-
    tictactoe:first_player(P).

test(ttt_turn, [true(T == o)]) :-
    tictactoe:turn(state([e,e,e, e,e,e, e,e,e], o), T).

test(ttt_swap_turn) :-
    tictactoe:swap_turn(state([e,e,e, e,e,e, e,e,e], x), S2),
    assertion(S2 == state([e,e,e, e,e,e, e,e,e], o)).

test(ttt_legal_rejects_occupied, [fail]) :-
    tictactoe:legal_move(state([x,e,e, e,e,e, e,e,e], o), position(1)).

test(ttt_apply_marks_and_switches) :-
    tictactoe:apply_move(state([e,e,e, e,e,e, e,e,e], x), position(5),
                         state(Board, Turn)),
    nth1(5, Board, Cell),
    assertion(Cell == x),
    assertion(Turn == o).

test(ttt_evaluate_initial, [true(V == 0)]) :-
    tictactoe:initial_state(S),
    tictactoe:evaluate(S, V).

test(ttt_show_no_crash) :-
    tictactoe:initial_state(S),
    with_output_to(atom(_), tictactoe:show(S)).

test(ttt_show_uses_box_drawing) :-
    tictactoe:initial_state(S),
    with_output_to(atom(Out), tictactoe:show(S)),
    assertion(sub_atom(Out, _, _, _, '┌')),
    assertion(sub_atom(Out, _, _, _, '┼')).

test(ttt_cell_position_linear) :-
    forall(member(P, [1,5,9]),
           (   number_codes(P, Codes),
               atom_codes(Atom, Codes),
               tictactoe:cell_position(Atom, Pos),
               assertion(Pos == P)
           )).

test(ttt_cell_position_row_column) :-
    tictactoe:cell_position('11', P1),
    tictactoe:cell_position('22', P5),
    tictactoe:cell_position('33', P9),
    assertion(P1 == 1),
    assertion(P5 == 5),
    assertion(P9 == 9).

test(ttt_cell_position_rejects_out_of_range, [fail]) :-
    tictactoe:cell_position('44', _).

test(ttt_human_move_accepts_row_column) :-
    empty_board(9, Board),
    with_input_lines(['22'], (
        with_output_to(atom(_), tictactoe:human_move(state(Board, x), Move))
    )),
    assertion(Move == position(5)).

test(ttt_human_move_accepts_linear) :-
    empty_board(9, Board),
    with_input_lines(['5'], (
        with_output_to(atom(_), tictactoe:human_move(state(Board, x), Move))
    )),
    assertion(Move == position(5)).

:- end_tests(tictactoe).

% ----- Connect 4 -----
:- begin_tests(connect4).

test(c4_legal_count, [true(N == 7)]) :-
    connect4:initial_state(state(B, _)),
    findall(M, connect4:legal_move(state(B, x), M), Ms),
    length(Ms, N).

test(c4_gravity_bottom_row, [true(Cell == x)]) :-
    connect4:initial_state(state(B, _)),
    connect4:apply_move(state(B, x), drop(4), state(B2, _)),
    nth1(39, B2, Cell).

test(c4_gravity_stacking, [true(Cell == o)]) :-
    connect4:initial_state(state(B, _)),
    connect4:apply_move(state(B, x), drop(4), state(B1, _)),
    connect4:apply_move(state(B1, o), drop(4), state(B2, _)),
    nth1(32, B2, Cell).

test(c4_horizontal_win, [true(R == wins(x))]) :-
    Board = [e,e,e,e,e,e,e,
             e,e,e,e,e,e,e,
             e,e,e,e,e,e,e,
             x,x,x,x,o,o,o,
             e,e,e,e,e,e,e,
             e,e,e,e,e,e,e],
    connect4:terminal(state(Board, o), R).

test(c4_vertical_win, [true(R == wins(x))]) :-
    Board = [e,e,e,e,e,e,e,
             x,e,e,e,e,e,e,
             x,e,e,e,e,e,e,
             x,o,e,e,e,e,e,
             x,o,o,e,e,e,e,
             o,x,o,e,e,e,e],
    connect4:terminal(state(Board, o), R).

test(c4_ongoing, [true(R == ongoing)]) :-
    Board = [e,e,e,e,e,e,e,
             e,e,e,e,e,e,e,
             e,e,e,e,e,e,e,
             e,e,e,e,e,e,e,
             e,e,e,e,e,e,e,
             x,o,e,e,e,e,e],
    connect4:terminal(state(Board, x), R).

test(c4_search_depth, [true(D == 4)]) :-
    connect4:search_depth(D).

test(c4_best_move_legal) :-
    connect4:initial_state(state(B, x)),
    minimax:best_move(connect4, state(B, x), 2, drop(Col)),
    assertion(Col >= 1),
    assertion(Col =< 7).

test(c4_first_player, [true(P == x)]) :-
    connect4:first_player(P).

test(c4_turn, [true(T == o)]) :-
    connect4:initial_state(state(B, _)),
    connect4:turn(state(B, o), T).

test(c4_swap_turn) :-
    connect4:initial_state(state(B, x)),
    connect4:swap_turn(state(B, x), S2),
    assertion(S2 == state(B, o)).

test(c4_apply_switches_turn) :-
    connect4:initial_state(state(B, x)),
    connect4:apply_move(state(B, x), drop(1), state(_, Turn)),
    assertion(Turn == o).

test(c4_full_column_is_not_legal, [fail]) :-
    connect4:initial_state(state(B0, x)),
    fill_column(B0, 4, 6, B),
    connect4:legal_move(state(B, x), drop(4)).

test(c4_full_column_leaves_others_legal) :-
    connect4:initial_state(state(B0, x)),
    fill_column(B0, 4, 6, B),
    once(connect4:legal_move(state(B, x), drop(3))).

test(c4_diagonal_down_win, [true(R == wins(x))]) :-
    empty_board(42, B0),
    place_pieces([1,9,17,25], x, B0, B),
    connect4:terminal(state(B, o), R).

test(c4_diagonal_up_win, [true(R == wins(x))]) :-
    empty_board(42, B0),
    place_pieces([22,16,10,4], x, B0, B),
    connect4:terminal(state(B, o), R).

test(c4_evaluate_initial, [true(V == 0)]) :-
    connect4:initial_state(S),
    connect4:evaluate(S, V).

test(c4_show_no_crash) :-
    connect4:initial_state(S),
    with_output_to(atom(_), connect4:show(S)).

test(c4_show_uses_box_drawing) :-
    connect4:initial_state(S),
    with_output_to(atom(Out), connect4:show(S)),
    assertion(sub_atom(Out, _, _, _, '┌')),
    assertion(sub_atom(Out, _, _, _, '┼')).

test(c4_show_uses_pieces) :-
    connect4:initial_state(state(B0, x)),
    place_pieces([39], x, B0, B),
    with_output_to(atom(Out), connect4:show(state(B, o))),
    atom_codes(Out, Codes),
    assertion(memberchk(0x25CF, Codes)).

:- end_tests(connect4).

% ----- Reversi -----

% A position where O has no real move but X does, so O may pass.
reversi_pass_board([
    x,o,o,o,o,o,x,x,
    o,o,o,o,o,o,x,x,
    o,o,x,o,x,o,o,x,
    o,o,o,x,x,o,x,x,
    o,o,o,x,x,x,o,x,
    o,o,o,x,x,o,o,x,
    e,o,x,x,x,x,x,x,
    o,x,x,x,x,x,x,x
]).

:- begin_tests(reversi).

test(rev_initial_pieces, [true(Nx == 2), true(No == 2)]) :-
    reversi:initial_state(state(B, _)),
    findall(1, (member(P, B), P == x), Xs),
    findall(1, (member(P, B), P == o), Os),
    length(Xs, Nx),
    length(Os, No).

test(rev_initial_legal_count, [true(N == 4)]) :-
    reversi:initial_state(state(B, x)),
    findall(I, reversi:legal_move(state(B, x), place(I)), Is),
    length(Is, N).

test(rev_apply_flips, [true(P == x)]) :-
    reversi:initial_state(state(B, x)),
    reversi:apply_move(state(B, x), place(27), state(B2, _)),
    nth1(28, B2, P).

test(rev_apply_switches_turn) :-
    reversi:initial_state(state(B, x)),
    reversi:apply_move(state(B, x), place(27), state(_, T)),
    assertion(T == o).

test(rev_terminal_full_board, [true(R == wins(x))]) :-
    Board = [x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,x,
             x,x,x,x,x,x,x,o],
    reversi:terminal(state(Board, x), R).

test(rev_search_depth, [true(D == 4)]) :-
    reversi:search_depth(D).

test(rev_best_move_legal) :-
    reversi:initial_state(state(B, x)),
    minimax:best_move(reversi, state(B, x), 2, place(I)),
    findall(J, reversi:legal_move(state(B, x), place(J)), Moves),
    assertion(member(I, Moves)).

test(rev_format_move, [condition(current_predicate(reversi:format_move/3))]) :-
    reversi:initial_state(state(B, x)),
    reversi:format_move(state(B, x), place(27), F),
    assertion(atom(F)),
    assertion(sub_atom(F, _, _, _, '(4,3)')).

test(rev_show_victory_no_crash, [condition(current_predicate(reversi:show_victory/1))]) :-
    reversi:initial_state(state(B, x)),
    with_output_to(atom(_), reversi:show_victory(state(B, x))).

test(rev_first_player, [true(P == x)]) :-
    reversi:first_player(P).

test(rev_turn, [true(T == o)]) :-
    reversi:initial_state(state(B, _)),
    reversi:turn(state(B, o), T).

test(rev_swap_turn) :-
    reversi:initial_state(state(B, x)),
    reversi:swap_turn(state(B, x), S2),
    assertion(S2 == state(B, o)).

test(rev_illegal_move, [fail]) :-
    reversi:initial_state(S),
    reversi:legal_move(S, place(1)).

test(rev_pass_legal_without_moves) :-
    reversi_pass_board(B),
    once(reversi:legal_move(state(B, o), Move)),
    assertion(Move == pass).

test(rev_pass_apply_keeps_board) :-
    reversi_pass_board(B),
    reversi:apply_move(state(B, o), pass, state(B2, Turn)),
    assertion(B2 == B),
    assertion(Turn == x).

test(rev_pass_not_legal_with_moves, [fail]) :-
    reversi:initial_state(state(B, x)),
    reversi:legal_move(state(B, x), pass).

test(rev_terminal_ongoing, [true(R == ongoing)]) :-
    reversi:initial_state(S),
    reversi:terminal(S, R).

test(rev_terminal_draw, [true(R == draw)]) :-
    two_color_board(32, 32, B),
    reversi:terminal(state(B, x), R).

test(rev_terminal_wins_o, [true(R == wins(o))]) :-
    two_color_board(31, 33, B),
    reversi:terminal(state(B, x), R).

test(rev_evaluate_initial, [true(V == 0)]) :-
    reversi:initial_state(S),
    reversi:evaluate(S, V).

test(rev_format_pass, [true(F == pass)]) :-
    reversi:format_move(state([], x), pass, F).

test(rev_show_no_crash) :-
    reversi:initial_state(S),
    with_output_to(atom(_), reversi:show(S)).

test(rev_show_uses_box_drawing) :-
    reversi:initial_state(S),
    with_output_to(atom(Out), reversi:show(S)),
    assertion(sub_atom(Out, _, _, _, '┌')),
    assertion(sub_atom(Out, _, _, _, '┼')).

test(rev_show_uses_pieces) :-
    reversi:initial_state(S),
    with_output_to(atom(Out), reversi:show(S)),
    atom_codes(Out, Codes),
    assertion(memberchk(0x25CF, Codes)).

:- end_tests(reversi).

% ----- Sudoku -----

% A complete, valid grid used to exercise the solver and the adapter.
sudoku_solution([
    1,2,3,4,5,6,7,8,9,
    4,5,6,7,8,9,1,2,3,
    7,8,9,1,2,3,4,5,6,
    2,3,4,5,6,7,8,9,1,
    5,6,7,8,9,1,2,3,4,
    8,9,1,2,3,4,5,6,7,
    3,4,5,6,7,8,9,1,2,
    6,7,8,9,1,2,3,4,5,
    9,1,2,3,4,5,6,7,8
]).

filled_cells(Board, N) :-
    findall(1, (member(V, Board), V =\= 0), Filled),
    length(Filled, N).

:- begin_tests(sudoku).

test(sud_parse_compact, [true(M == place(1,6,9))]) :-
    sudoku_puzzle:parse_move('169', M).

test(sud_parse_spaced, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('16 9', M)).

test(sud_parse_fully_spaced, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('1 6 9', M)).

test(sud_parse_commas, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('1,6,9', M)).

test(sud_parse_rejects_zero, [fail]) :-
    sudoku_puzzle:parse_move('0 1 1', _).

test(sud_parse_rejects_short, [fail]) :-
    sudoku_puzzle:parse_move('16', _).

test(sud_parse_semicolons, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('1;6;9', M)).

test(sud_parse_dashes, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('1-6-9', M)).

test(sud_parse_colons, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('1:6:9', M)).

test(sud_parse_mixed_separators, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move('1, 6 - 9', M)).

test(sud_parse_surrounding_spaces, [true(M == place(1,6,9))]) :-
    once(sudoku_puzzle:parse_move(' 16 9 ', M)).

test(sud_parse_rejects_two_digit_value, [fail]) :-
    sudoku_puzzle:parse_move('1 6 10', _).

test(sud_parse_rejects_zero_row, [fail]) :-
    sudoku_puzzle:parse_move('1 0 1', _).

test(sud_parse_clear, [true(M == place(1,1,0))]) :-
    once(sudoku_puzzle:parse_move('1 1 0', M)).

test(sud_parse_clear_compact, [true(M == place(1,1,0))]) :-
    once(sudoku_puzzle:parse_move('110', M)).

test(sud_valid_solution, [true(sudoku_puzzle:valid_solution(Board))]) :-
    sudoku_solution(Board).

test(sud_valid_rejects_duplicate, [fail]) :-
    sudoku_solution(Board),
    Board = [_, Second | Rest],
    Wrong = [Second, Second | Rest],
    sudoku_puzzle:valid_solution(Wrong).

test(sud_valid_rejects_empty_cell, [fail]) :-
    sudoku_solution(Board),
    Board = [_ | Rest],
    Puzzle = [0 | Rest],
    sudoku_puzzle:valid_solution(Puzzle).

% Rows and columns are permutations, but the 3x3 boxes repeat digits.
test(sud_valid_rejects_box_duplicate, [fail]) :-
    findall(V,
            ( between(0, 8, R),
              between(0, 8, C),
              V is ((R + C) mod 9) + 1
            ),
            Board),
    sudoku_puzzle:valid_solution(Board).

test(sud_unique_rejects_inconsistent, [fail]) :-
    sudoku_solution(Board),
    Board = [_, Second | Rest],
    Wrong = [Second, Second | Rest],
    sudoku_puzzle:unique_solution(Wrong).

test(sud_index_corners, [true(I1 == 1), true(I2 == 81)]) :-
    sudoku_puzzle:index(1, 1, I1),
    sudoku_puzzle:index(9, 9, I2).

test(sud_empty_count_empty_board, [true(N == 81)]) :-
    zero_board(81, Board),
    sudoku_puzzle:empty_count(Board, N).

test(sud_empty_count_solved_board, [true(N == 0)]) :-
    sudoku_solution(Board),
    sudoku_puzzle:empty_count(Board, N).

test(sud_solve_complete, [true(Solution == Board)]) :-
    sudoku_solution(Board),
    once(sudoku_puzzle:solve(Board, Solution)).

test(sud_solve_one_hole, [true(Solution == Board)]) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    once(sudoku_puzzle:solve(Puzzle, Solution)).

test(sud_one_hole_is_unique) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    assertion(sudoku_puzzle:unique_solution(Puzzle)).

test(sud_generate_easy, [true(N == 35)]) :-
    once(sudoku_puzzle:generate(easy, Puzzle)),
    filled_cells(Puzzle, N),
    assertion(sudoku_puzzle:unique_solution(Puzzle)),
    once(sudoku_puzzle:solve(Puzzle, Solution)),
    assertion(sudoku_puzzle:valid_solution(Solution)).

test(sud_generate_medium, [true(N == 26)]) :-
    once(sudoku_puzzle:generate(medium, Puzzle)),
    filled_cells(Puzzle, N),
    assertion(sudoku_puzzle:unique_solution(Puzzle)),
    once(sudoku_puzzle:solve(Puzzle, Solution)),
    assertion(sudoku_puzzle:valid_solution(Solution)).

test(sud_generate_hard, [true(N == 17)]) :-
    once(sudoku_puzzle:generate(hard, Puzzle)),
    filled_cells(Puzzle, N),
    assertion(sudoku_puzzle:unique_solution(Puzzle)),
    once(sudoku_puzzle:solve(Puzzle, Solution)),
    assertion(sudoku_puzzle:valid_solution(Solution)).

test(sud_generate_hard_varies) :-
    sudoku_puzzle:generate(hard, P1),
    sudoku_puzzle:generate(hard, P2),
    assertion(P1 \== P2).

test(sud_generate_unknown_difficulty, [fail]) :-
    sudoku_puzzle:generate(impossible, _).

test(sud_mode_single, [true(Mode == single)]) :-
    sudoku:mode(Mode).

test(sud_initial_state, [true(Puzzle == Board)]) :-
    sudoku:initial_state(easy, state(Puzzle, Board)),
    assertion(length(Board, 81)),
    filled_cells(Board, N),
    assertion(N == 35).

test(sud_initial_state_default) :-
    sudoku:initial_state(state(Puzzle, Board)),
    assertion(Puzzle == Board),
    filled_cells(Board, N),
    assertion(N == 26).

test(sud_legal_and_apply) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    sudoku:apply_move(state(Puzzle, Puzzle), place(1,1,2), state(_, NewBoard)),
    nth1(1, NewBoard, Cell),
    assertion(Cell == 2),
    assertion(sudoku:legal_move(state(Puzzle, NewBoard), place(1,1,3))).

test(sud_evaluate, [true(Value == 80)]) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    sudoku:evaluate(state(Puzzle, Puzzle), Value).

test(sud_turn_contract, [true(First == player1), true(Turn == player1), true(S2 == S)]) :-
    sudoku_solution(Board),
    S = state(Board, Board),
    sudoku:first_player(First),
    sudoku:turn(S, Turn),
    sudoku:swap_turn(S, S2).

test(sud_given_is_immutable, [fail]) :-
    sudoku_solution(Board),
    sudoku:legal_move(state(Board, Board), place(2,1,9)).

test(sud_apply_given_immutable, [fail]) :-
    sudoku_solution(Board),
    sudoku:apply_move(state(Board, Board), place(2,1,9), _).

test(sud_same_value_is_not_legal, [fail]) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    Current = [3|Rest],
    sudoku:legal_move(state(Puzzle, Current), place(1,1,3)).

test(sud_clear_cell) :-
    sudoku_solution(Board),
    Board = [_, Second|Rest],
    Puzzle = [0, Second|Rest],
    Current = [5, Second|Rest],
    sudoku:apply_move(state(Puzzle, Current), place(1,1,0), state(_, NewBoard)),
    nth1(1, NewBoard, Cell),
    assertion(Cell == 0),
    assertion(sudoku:legal_move(state(Puzzle, Current), place(1,1,0))).

test(sud_clear_given_is_immutable, [fail]) :-
    sudoku_solution(Board),
    sudoku:legal_move(state(Board, Board), place(1,1,0)).

test(sud_clear_empty_cell_is_not_legal, [fail]) :-
    sudoku_solution(Board),
    Board = [_, Second|Rest],
    Puzzle = [0, Second|Rest],
    sudoku:legal_move(state(Puzzle, Puzzle), place(1,1,0)).

test(sud_human_move_clears_cell) :-
    sudoku_solution(Board),
    Board = [_, Second|Rest],
    Puzzle = [0, Second|Rest],
    Current = [5, Second|Rest],
    with_input_lines(['110'], (
        with_output_to(atom(_), sudoku:human_move(state(Puzzle, Current), Move))
    )),
    assertion(Move == place(1,1,0)).

test(sud_terminal_solved, [true(Result == wins(player1))]) :-
    sudoku_solution(Board),
    sudoku:terminal(state(Board, Board), Result).

test(sud_terminal_ongoing, [true(Result == ongoing)]) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    sudoku:terminal(state(Puzzle, Puzzle), Result).

test(sud_hint, [true(Move == place(1,1,1))]) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    sudoku:hint(state(Puzzle, Puzzle), Move).

test(sud_hint_corrects_wrong_value, [true(Move == place(1,1,1))]) :-
    sudoku_solution(Board),
    Board = [_|Rest],
    Puzzle = [0|Rest],
    Wrong = [9|Rest],
    sudoku:hint(state(Puzzle, Wrong), Move).

test(sud_format_move) :-
    sudoku_solution(Board),
    sudoku:format_move(state(Board, Board), place(1,6,9), Formatted),
    assertion(atom(Formatted)),
    assertion(sub_atom(Formatted, _, _, _, '16 9')).

test(sud_show_no_crash) :-
    sudoku_solution(Board),
    with_output_to(atom(_), sudoku:show(state(Board, Board))).

test(sud_show_uses_box_drawing) :-
    sudoku_solution(Board),
    with_output_to(atom(Out), sudoku:show(state(Board, Board))),
    assertion(sub_atom(Out, _, _, _, '┌')),
    assertion(sub_atom(Out, _, _, _, '┼')).

test(sud_empty_cells_use_black_square) :-
    zero_board(81, Board),
    with_output_to(atom(Out), sudoku:show(state(Board, Board))),
    atom_codes(Out, Codes),
    assertion(memberchk(0x25A0, Codes)).

test(sud_conflicts_include_givens, [true(Conflicts == [1,2])]) :-
    zero_board(81, B0),
    place_pieces([1], 5, B0, Puzzle),
    place_pieces([1], 5, B0, B1),
    place_pieces([2], 5, B1, Board),
    sudoku:conflict_cells(Puzzle, Board, Conflicts).

test(sud_show_victory_no_crash) :-
    sudoku_solution(Board),
    with_output_to(atom(_), sudoku:show_victory(state(Board, Board))).

:- end_tests(sudoku).

% ----- Human-readable move formatting (optional game:format_move/3) -----
:- begin_tests(move_format).

test(nim_format_move) :-
    nim:format_move(x, remove(2, 3), F),
    assertion(F == 'montón 2, 3 pieza(s)').

test(connect4_format_move) :-
    connect4:format_move(x, drop(4), F),
    assertion(F == 'columna 4').

test(tictactoe_format_move) :-
    tictactoe:format_move(x, position(5), F),
    assertion(F == 'fila 2, columna 2').

test(reversi_format_move_names_the_letter) :-
    reversi:initial_state(S),
    once(reversi:legal_move(S, M)),
    reversi:format_move(S, M, F),
    assertion(sub_atom(F, _, _, _, '→ (')).

test(sudoku_format_move) :-
    sudoku:format_move(x, place(2, 1, 6), F),
    assertion(F == '21 6 (columna 2, fila 1, valor 6)').

:- end_tests(move_format).

% ----- Property tests over full random playouts -----
:- begin_tests(properties).

test(nim_random_playout_terminates) :-
    set_random(seed(1)),
    nim:initial_state(S),
    play_to_end(nim, S, 50).

test(tictactoe_random_playout_terminates) :-
    set_random(seed(2)),
    tictactoe:initial_state(S),
    play_to_end(tictactoe, S, 50).

test(connect4_random_playout_terminates) :-
    set_random(seed(3)),
    connect4:initial_state(S),
    play_to_end(connect4, S, 100).

test(reversi_random_playout_terminates) :-
    set_random(seed(4)),
    reversi:initial_state(S),
    play_to_end(reversi, S, 200).

:- end_tests(properties).

% ----- Registry -----
:- begin_tests(registry).

test(registry_lists_all_games, [true(N == 5)]) :-
    registry:games(Names),
    length(Names, N).

test(registry_contains_expected_games) :-
    registry:games(Names),
    forall(member(G, [nim, tictactoe, connect4, reversi, sudoku]),
           assertion(memberchk(G, Names))).

test(registry_unknown_game_fails, [fail]) :-
    registry:load_game(no_such_game).

test(registry_load_is_idempotent) :-
    registry:load_game(sudoku),
    registry:load_game(sudoku),
    assertion(current_module(sudoku)).

test(registry_has_no_description_fact, [fail]) :-
    current_predicate(registry:game/3).

test(registry_all_games_have_metadata) :-
    registry:games(Games),
    forall(member(G, Games),
           (   registry:game_name(G, Name),
               atom(Name),
               Name \== '',
               registry:game_description(G, Description),
               atom(Description),
               Description \== '',
               \+ sub_atom(Name, 0, _, _, 'Jugar')
           )).

test(registry_metadata_example, [true(Name == 'Sudoku')]) :-
    registry:game_name(sudoku, Name),
    registry:game_description(sudoku, Description),
    assertion(atom(Description)),
    assertion(Description \== '').

test(registry_all_games_validate) :-
    registry:games(Games),
    forall(member(G, Games), registry:validate_game(G)).

test(registry_validate_rejects_incomplete, [fail]) :-
    registry:validate_game(input).

test(registry_load_all_is_idempotent) :-
    registry:load_all,
    registry:load_all.

:- end_tests(registry).

% ----- Single-player opt-in -----
:- begin_tests(game_mode).

% The built-in system:mode/1 must not make two-player games look single.
test(nim_is_two_player, [true(Mode == two_player)]) :-
    registry:game_mode(nim, Mode).

test(tictactoe_is_two_player, [true(Mode == two_player)]) :-
    registry:game_mode(tictactoe, Mode).

test(connect4_is_two_player, [true(Mode == two_player)]) :-
    registry:game_mode(connect4, Mode).

test(reversi_is_two_player, [true(Mode == two_player)]) :-
    registry:game_mode(reversi, Mode).

test(sudoku_is_single, [true(Mode == single)]) :-
    registry:game_mode(sudoku, Mode).

:- end_tests(game_mode).

% ----- Search engine -----
:- begin_tests(minimax).

test(minimax_terminal_loss_for_mover, [true(V == -1000)]) :-
    once(minimax:value(nim, state([0,0,0], player1), 4, V)).

test(minimax_terminal_win_for_mover, [true(V == 1000)]) :-
    two_color_board(33, 31, B),
    once(minimax:value(reversi, state(B, x), 4, V)).

test(minimax_draw_value, [true(V == 0)]) :-
    once(minimax:value(tictactoe, state([x,o,x, x,o,o, o,x,x], x), 4, V)).

% ----- Decision trace -----

test(explain_best_move_matches_best_move, [true(M == Best)]) :-
    minimax:best_move(nim, state([3,4,5], player1), 6, Best),
    minimax:explain(nim, state([3,4,5], player1), 6, M, _).

test(explain_ranking_matches_move_scores) :-
    minimax:move_scores(nim, state([3,4,5], player1), 4, Scores),
    minimax:explain(nim, state([3,4,5], player1), 4, _,
                    explanation(_, _, _, _, _, Ranked)),
    findall(V-M, member(rank(M, V, _, _, _), Ranked), Pairs),
    assertion(Pairs == Scores).

test(explain_ranked_covers_every_legal_move) :-
    findall(M, dispatch:legal_move(nim, state([3,4,5], player1), M), Moves),
    length(Moves, Count),
    minimax:explain(nim, state([3,4,5], player1), 2, _,
                    explanation(_, _, _, _, _, Ranked)),
    length(Ranked, Count).

test(explain_principal_line_is_legal) :-
    State = state([3,4,5], player1),
    minimax:explain(nim, State, 5, Best, E),
    E = explanation(Best, _, _, _, Line, _),
    assertion(Line = [Best|_]),
    replay_line(nim, State, Line).

test(explain_counts_nodes_and_cuts) :-
    minimax:explain(tictactoe, state([x,e,o, e,x,e, e,o,e], o), 3, _,
                    explanation(_, _, Nodes, Cuts, _, _)),
    assertion(Nodes > 1),
    assertion(Cuts >= 0).

test(trace_render_contains_principal_line) :-
    State = state([3,4,5], player1),
    minimax:explain(nim, State, 3, _, E),
    trace:render(nim, State, E, Lines),
    atomic_list_concat(Lines, '\n', Text),
    assertion(sub_atom(Text, _, _, _, 'Línea principal:')),
    assertion(sub_atom(Text, _, _, _, 'cortes alfa-beta')).

test(trace_render_uses_game_format_move) :-
    reversi:initial_state(State),
    minimax:explain(reversi, State, 2, _, E),
    trace:render(reversi, State, E, Lines),
    atomic_list_concat(Lines, '\n', Text),
    assertion(sub_atom(Text, _, _, _, '→ (')).

:- end_tests(minimax).

% ----- Input handlers -----
:- begin_tests(input_handlers).

test(hint_provider_roundtrip) :-
    input:register_hint_provider(tests:my_hint(1)),
    once(input:hint_provider(G)),
    strip_module(G, M, my_hint(1)),
    assertion(M == tests),
    input:clear_hint_provider,
    assertion(\+ input:hint_provider(_)).

test(hint_provider_runs_in_its_own_module) :-
    setup_call_cleanup(
        input:register_hint_provider(tests:my_hint(42)),
        with_output_to(atom(Out), input:run_command(hint)),
        input:clear_hint_provider),
    assertion(sub_atom(Out, _, _, _, 'suggested(42)')).

test(undo_handler_roundtrip) :-
    input:register_undo_handler(tests:my_undo),
    once(input:undo_handler(G)),
    strip_module(G, M, my_undo),
    assertion(M == tests),
    input:clear_undo_handler,
    assertion(\+ input:undo_handler(_)).

test(undo_handler_runs_in_its_own_module, [throws(undo_requested)]) :-
    setup_call_cleanup(
        input:register_undo_handler(tests:my_undo),
        input:run_command(undo),
        input:clear_undo_handler).

test(store_explain_roundtrip) :-
    input:store_explain([1000-a, 500-b]),
    input:last_explain(Scores),
    assertion(Scores == [1000-a, 500-b]),
    input:clear_explain,
    assertion(\+ input:last_explain(_)).

test(extra_commands_roundtrip) :-
    input:set_extra_commands(['/solve'-'resuelve', '/check'-'comprueba']),
    assertion(input:extra_command('/solve', 'resuelve')),
    assertion(input:extra_command('/check', 'comprueba')),
    input:clear_extra_commands,
    assertion(\+ input:extra_command(_, _)).

% ----- Primitive reads and the command loop -----

test(read_integer_parses) :-
    with_input_lines(['42'], (input:read_integer(N), assertion(N == 42))).

test(read_integer_text_returns_none) :-
    with_input_lines(['abc'], (input:read_integer(N), assertion(N == none))).

test(read_integer_eof, [throws(exit_game)]) :-
    with_input_lines([], input:read_integer(_)).

test(read_move_text_returns_none) :-
    with_input_lines(['abc'], (
        with_output_to(atom(_), input:read_move('> ', N)),
        assertion(N == none)
    )).

test(read_move_atom_accepts_extra_command) :-
    setup_call_cleanup(
        input:set_extra_commands(['/solve'-'resuelve']),
        with_input_lines(['/solve'], (
            with_output_to(atom(_), input:read_move_atom('> ', S)),
            assertion(S == '/solve')
        )),
        input:clear_extra_commands).

test(read_move_atom_is_case_insensitive) :-
    with_input_lines(['/HELP', 'ok'], (
        with_output_to(atom(Out), input:read_move_atom('> ', S)),
        assertion(S == 'ok'),
        assertion(sub_atom(Out, _, _, _, 'Comandos disponibles'))
    )).

:- end_tests(input_handlers).

% ----- Command language -----
:- begin_tests(commands).

test(cmd_help)          :- assertion(input:parse_command('/help', help)).
test(cmd_help_alias)    :- assertion(input:parse_command('/?', help)).
test(cmd_hint_slash)    :- assertion(input:parse_command('/hint', hint)).
test(cmd_hint_alias)    :- assertion(input:parse_command('!', hint)).
test(cmd_explain_slash) :- assertion(input:parse_command('/explain', explain)).
test(cmd_explain_alias) :- assertion(input:parse_command('?', explain)).
test(cmd_undo_slash)    :- assertion(input:parse_command('/undo', undo)).
test(cmd_undo_alias)    :- assertion(input:parse_command('-', undo)).
test(cmd_resign)        :- assertion(input:parse_command('/resign', resign)).
test(cmd_surrender_alias):- assertion(input:parse_command('/surrender', resign)).
test(cmd_exit)          :- assertion(input:parse_command('/exit', exit)).
test(cmd_quit_alias)    :- assertion(input:parse_command('/quit', exit)).
test(cmd_unknown_fails) :- assertion(\+ input:parse_command('/foo', _)).
test(cmd_number_fails)  :- assertion(\+ input:parse_command('42', _)).
test(cmd_letter_fails)  :- assertion(\+ input:parse_command('a', _)).
test(cmd_exit_throws, [throws(exit_game)])          :- input:run_command(exit).
test(cmd_resign_throws, [throws(resign_requested)]) :- input:run_command(resign).

test(cmd_help_runs) :-
    with_output_to(atom(Out), input:run_command(help)),
    assertion(sub_atom(Out, _, _, _, 'Comandos disponibles')).

test(cmd_help_lists_extra_commands) :-
    setup_call_cleanup(
        input:set_extra_commands(['/solve'-'resuelve el tablero']),
        with_output_to(atom(Out), input:run_command(help)),
        input:clear_extra_commands),
    assertion(sub_atom(Out, _, _, _, '/solve')).

test(cmd_hint_without_provider_runs) :-
    input:clear_hint_provider,
    with_output_to(atom(Out), input:run_command(hint)),
    assertion(sub_atom(Out, _, _, _, 'sin sugerencia')).

test(cmd_explain_without_buffer_runs) :-
    input:clear_explain,
    with_output_to(atom(Out), input:run_command(explain)),
    assertion(sub_atom(Out, _, _, _, 'sin explicación')).

test(read_move_reprints_prompt_after_a_command) :-
    input:store_explain(['  Movimiento: prueba']),
    with_input_lines(['/explain', '4'], (
        with_output_to(atom(Out), input:read_move('Columna: ', N)),
        assertion(N == 4),
        findall(B, sub_atom(Out, B, _, _, 'Columna: '), Positions),
        assertion(Positions = [_, _|_])
    )),
    input:clear_explain.

test(cmd_undo_without_handler_runs) :-
    input:clear_undo_handler,
    with_output_to(atom(Out), input:run_command(undo)),
    assertion(sub_atom(Out, _, _, _, 'no disponible')).

test(cmd_undo_handler_throws, [throws(undo_requested)]) :-
    setup_call_cleanup(
        input:register_undo_handler(true),
        input:run_command(undo),
        input:clear_undo_handler).

:- end_tests(commands).

% ----- Console styling -----
:- begin_tests(ui).

test(ui_captured_output_stays_plain) :-
    with_output_to(atom(Out),
                   (   ui:title('Titulo'),
                       ui:info('Información'),
                       ui:warning('Aviso'),
                       ui:error('Error'),
                       ui:victory('Gana'),
                       ui:draw('Empate')
                   )),
    atom_codes(Out, Codes),
    assertion(\+ memberchk(27, Codes)),
    assertion(sub_atom(Out, _, _, _, 'Titulo')),
    assertion(sub_atom(Out, _, _, _, 'Información')).

test(ui_banner_keeps_title) :-
    with_output_to(atom(Out), ui:banner('Nim')),
    assertion(sub_atom(Out, _, _, _, 'Nim')),
    assertion(sub_atom(Out, _, _, _, '═════')).

test(ui_menu_option_formats_text) :-
    with_output_to(atom(Out), ui:menu_option(3, 'Jugar ~w', [nim])),
    assertion(Out == '3. Jugar nim\n').

test(ui_prompt_has_no_newline) :-
    with_output_to(atom(Out), ui:prompt('Opción: ')),
    assertion(Out == 'Opción: ').

:- end_tests(ui).
