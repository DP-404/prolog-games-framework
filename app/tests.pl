% Plunit suite covering the contract of every game, plus the internal
% state-management predicates of core/input.pl and the command language.
% Run with:
%   swipl -g "load_files('tests.pl'), run_tests, halt" -t halt -q
:- module(tests, []).

:- use_module(library(plunit)).
:- use_module('core/dispatch', []).
:- use_module('core/input', []).
:- use_module('search/minimax', []).
:- use_module('core/registry', []).

:- ignore(registry:load_game(nim)),
   ignore(registry:load_game(tictactoe)),
   ignore(registry:load_game(connect4)),
   ignore(registry:load_game(reversi)).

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

:- end_tests(connect4).

% ----- Reversi -----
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

:- end_tests(reversi).

% ----- Input handlers -----
:- begin_tests(input_handlers).

test(hint_provider_roundtrip) :-
    input:register_hint_provider(true),
    assertion(input:hint_provider(true)),
    input:clear_hint_provider,
    assertion(\+ input:hint_provider(_)).

test(undo_handler_roundtrip) :-
    input:register_undo_handler(true),
    assertion(input:undo_handler(true)),
    input:clear_undo_handler,
    assertion(\+ input:undo_handler(_)).

test(store_explain_roundtrip) :-
    input:store_explain([1000-a, 500-b]),
    input:last_explain(Scores),
    assertion(Scores == [1000-a, 500-b]),
    input:clear_explain,
    assertion(\+ input:last_explain(_)).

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

:- end_tests(commands).
