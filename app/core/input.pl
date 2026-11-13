:- module(input, [read_integer/1, read_option/1,
                  store_explain/1, clear_explain/0]).

:- dynamic last_explain/1.

store_explain(Scores) :-
    retractall(last_explain(_)),
    assertz(last_explain(Scores)).

clear_explain :-
    retractall(last_explain(_)).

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

read_move(N) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  N = end_of_file
    ;   atom_string(S, S0),
        (   S == '?'
        ->  show_last_explain,
            read_move(N)
        ;   atom_number(S, N)
        ->  true
        ;   N = none
        )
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

read_option(S) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  S = end_of_file
    ;   atom_string(S, S0)
    ).