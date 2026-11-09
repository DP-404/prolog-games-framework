:- module(input, [read_integer/1, read_option/1]).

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
