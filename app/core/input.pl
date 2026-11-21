% Console input with UI-side state:
%   - last_explain/1: last AI score list, for the '?' command.
%   - hint_provider/1: registered callback for the '!' command.
%   - undo_handler/1: registered callback for the '-' command.
% read_move_atom/1 and read_move/1 interpret these commands; read_integer/1
% and read_option/1 are command-free (used by menus and config prompts).
:- module(input, [read_integer/1, read_option/1, read_move/1, read_move_atom/1,
                  store_explain/1, clear_explain/0,
                  register_hint_provider/1, clear_hint_provider/0,
                  register_undo_handler/1, clear_undo_handler/0]).

:- dynamic last_explain/1.
:- dynamic hint_provider/1.
:- dynamic undo_handler/1.

% ----- Explain buffer -----

store_explain(Scores) :-
    retractall(last_explain(_)),
    assertz(last_explain(Scores)).

clear_explain :-
    retractall(last_explain(_)).

% ----- Hint handler -----

register_hint_provider(G) :-
    retractall(hint_provider(_)),
    assertz(hint_provider(G)).

clear_hint_provider :-
    retractall(hint_provider(_)).

% ----- Undo handler -----

register_undo_handler(G) :-
    retractall(undo_handler(_)),
    assertz(undo_handler(G)).

clear_undo_handler :-
    retractall(undo_handler(_)).

% ----- Primitive reads (no command interpretation) -----

read_integer(N) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  N = end_of_file
    ;   atom_string(S, S0),
        (   atom_number(S, N)
        ->  true
        ;   N = none
        )
    ).

read_option(S) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  S = end_of_file
    ;   atom_string(S, S0)
    ).

% ----- Move reads (interpret ?, !, -) -----

read_move_atom(S) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  S = end_of_file
    ;   atom_string(S, S0),
        (   S == '?'
        ->  show_last_explain,
            read_move_atom(S)
        ;   S == '!'
        ->  show_last_hint,
            read_move_atom(S)
        ;   S == '-'
        ->  handle_undo,
            read_move_atom(S)
        ;   true
        )
    ).

read_move(N) :-
    read_move_atom(S),
    (   S == end_of_file
    ->  N = end_of_file
    ;   atom_number(S, N)
    ->  true
    ;   N = none
    ).

show_last_explain :-
    (   last_explain(Scores)
    ->  writeln('  Última decisión de la IA:'),
        forall(member(V-M, Scores),
               format('    ~w → ~w~n', [M, V])),
        write('  > ')
    ;   writeln('  (sin explicación disponible todavía)'),
        write('  > ')
    ).

show_last_hint :-
    (   hint_provider(G),
        catch(call(G, Move), _, fail)
    ->  format('  Sugerencia: ~w~n  > ', [Move])
    ;   writeln('  (sin sugerencia disponible)'),
        write('  > ')
    ).

% The undo handler is expected to throw(undo_requested) on success.
handle_undo :-
    (   undo_handler(G)
    ->  (   catch(call(G), _, fail)
        ->  throw(undo_requested)
        ;   writeln('  (no se puede deshacer)')
        )
    ;   writeln('  (undo no disponible en este contexto)')
    ).
