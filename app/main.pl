:- use_module(core/registry).
:- use_module(core/dispatch).
:- use_module(search/minimax).
:- use_module(core/input).

:- initialization(main, main).

main :-
    forall(registry:game(N, _, _),
        (   registry:load_game(N)
        ->  true
        ;   format('Warning: could not load ~w~n', [N])
        )),
    start.

start :-
    nl,
    writeln('================================='),
    writeln('   Framework de Juegos con IA'),
    writeln('================================='),
    registry:games(Names),
    length(Names, N),
    show_menu(Names, 1),
    Exit is N + 1,
    format('~w. Salir~n', [Exit]),
    write('Opción: '),
    input:read_integer(Option),
    (   integer(Option), Option >= 1, Option =< N
    ->  nth1(Option, Names, Game), play(Game)
    ;   Option == Exit
    ->  writeln('Adiós.')
    ; writeln('Opción inválida.'), nl, start
    ).

show_menu([], _).
show_menu([Game|Rest], I) :-
    registry:game(Game, _, Desc),
    format('~w. ~w~n', [I, Desc]),
    I1 is I + 1,
    show_menu(Rest, I1).

play(Game) :-
    ask_who_starts(Starter),
    dispatch:initial_state(Game, State0),
    (   Starter == player2
    ->  dispatch:swap_turn(Game, State0, State1)
    ;   State1 = State0
    ),
    game_loop(Game, State1, 8),
    nl, write('Pulsa Enter para volver al menú...'), nl,
    read_line_to_string(user_input, _),
    start.

game_loop(Game, State, Depth) :-
    dispatch:show(Game, State),
    (   dispatch:terminal(Game, State, Res), Res \= ongoing
    ->  show_result(Res, Game)
    ;   whose_turn(Game, State, Who),
        (   Who == player1
        ->  human_turn(Game, State, State1)
        ;   ai_turn(Game, State, Depth, State1)
        ),
        game_loop(Game, State1, Depth)
    ).

whose_turn(Game, State, Who) :-
    dispatch:turn(Game, State, T),
    dispatch:first_player(Game, First),
    ( T == First -> Who = player1 ; Who = player2 ).

human_turn(Game, State, NewState) :-
    dispatch:human_move(Game, State, Move),
    dispatch:apply_move(Game, State, Move, NewState).

ai_turn(Game, State, Depth, NewState) :-
    writeln('IA pensando...'),
    minimax:best_move(Game, State, Depth, Move),
    format('IA juega: ~w~n', [Move]),
    dispatch:apply_move(Game, State, Move, NewState).

show_result(wins(Winner), Game) :-
    dispatch:first_player(Game, First),
    ( Winner == First
    -> writeln('*** ¡GANA JUGADOR 1! ***')
    ;  writeln('*** ¡GANA JUGADOR 2! ***')
    ),
    nl.
show_result(draw, _) :-
    nl, writeln('*** EMPATE ***'), nl.

ask_who_starts(Starter) :-
    writeln('Quién empieza?'),
    writeln('1. Jugador 1'),
    writeln('2. Jugador 2'),
    write('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> Starter = player1
    ;   Option == 2 -> Starter = player2
    ;   writeln('Opción inválida.'), ask_who_starts(Starter)
    ).
