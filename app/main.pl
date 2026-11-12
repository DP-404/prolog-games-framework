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
    ;   writeln('Opción inválida.'), nl, start
    ).

show_menu([], _).
show_menu([Game|Rest], I) :-
    registry:game(Game, _, Desc),
    format('~w. ~w~n', [I, Desc]),
    I1 is I + 1,
    show_menu(Rest, I1).

play(Game) :-
    input:clear_explain,
    ask_player2_type(P2Type),
    ask_who_starts(Starter),
    (   P2Type == ai
    ->  ask_difficulty(Difficulty),
        depth_for(Game, Difficulty, Depth)
    ;   Depth = 0
    ),
    dispatch:initial_state(Game, State0),
    (   Starter == player2
    ->  dispatch:swap_turn(Game, State0, State1)
    ;   State1 = State0
    ),
    game_loop(Game, State1, Depth, P2Type),
    nl, write('Pulsa Enter para volver al menú...'), nl,
    read_line_to_string(user_input, _),
    start.

game_loop(Game, State, Depth, P2Type) :-
    dispatch:show(Game, State),
    (   dispatch:terminal(Game, State, Res), Res \= ongoing
    ->  show_result(Res, Game)
    ;   whose_turn(Game, State, Who),
        (   Who == player1
        ->  human_turn(Game, State, Who, State1)
        ;   P2Type == human
        ->  human_turn(Game, State, Who, State1)
        ;   ai_turn(Game, State, Depth, State1)
        ),
        game_loop(Game, State1, Depth, P2Type)
    ).

whose_turn(Game, State, Who) :-
    dispatch:turn(Game, State, T),
    dispatch:first_player(Game, First),
    ( T == First -> Who = player1 ; Who = player2 ).

human_turn(Game, State, Who, NewState) :-
    player_label(Who, Label),
    format('~n=== Turno de ~w ===~n', [Label]),
    dispatch:human_move(Game, State, Move),
    dispatch:apply_move(Game, State, Move, NewState).

player_label(player1, 'Jugador 1').
player_label(player2, 'Jugador 2').

ai_turn(Game, State, Depth, NewState) :-
    nl, writeln('=== Turno de IA ==='),
    writeln('IA pensando...'),
    minimax:move_scores(Game, State, Depth, Scores),
    Scores = [_-TopM|_],
    format('IA juega: ~w~n', [TopM]),
    input:store_explain(Scores),
    dispatch:apply_move(Game, State, TopM, NewState).

show_result(wins(Winner), Game) :-
    dispatch:first_player(Game, First),
    (   Winner == First
    ->  Label = '*** ¡GANA JUGADOR 1! ***'
    ;   Label = '*** ¡GANA JUGADOR 2! ***'
    ),
    nl, writeln(Label), nl.
show_result(draw, _) :-
    nl, writeln('*** EMPATE ***'), nl.

ask_player2_type(P2Type) :-
    writeln('¿Quién juega como Jugador 2?'),
    writeln('1. Humano'),
    writeln('2. IA'),
    write('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> P2Type = human
    ;   Option == 2 -> P2Type = ai
    ;   writeln('Opción inválida.'), ask_player2_type(P2Type)
    ).

ask_who_starts(Starter) :-
    writeln('¿Quién empieza?'),
    writeln('1. Jugador 1'),
    writeln('2. Jugador 2'),
    write('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> Starter = player1
    ;   Option == 2 -> Starter = player2
    ;   writeln('Opción inválida.'), ask_who_starts(Starter)
    ).

ask_difficulty(Difficulty) :-
    nl,
    writeln('Dificultad de la IA:'),
    writeln('1. Fácil'),
    writeln('2. Medio'),
    writeln('3. Difícil'),
    write('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> Difficulty = easy
    ;   Option == 2 -> Difficulty = medium
    ;   Option == 3 -> Difficulty = hard
    ;   writeln('Opción inválida.'), ask_difficulty(Difficulty)
    ).

depth_for(Game, Difficulty, Depth) :-
    game_base_depth(Game, Base),
    (   Difficulty == easy
        -> Depth is max(1, Base // 2)
    ;   Difficulty == medium
        -> Depth = Base
    ;   Difficulty == hard
        -> Depth is Base + 1
    ).

game_base_depth(Game, Base) :-
    (   current_predicate(Game:search_depth/1)
    ->  call(Game:search_depth(Base))
    ;   Base = 8
    ).
