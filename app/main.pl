:- initialization(main, main).

main :-
    load_files('core/input.pl', [silent(true)]),
    load_files('core/dispatch.pl', [silent(true)]),
    load_files('search/minimax.pl', [silent(true)]),
    start.

start :-
    nl,
    writeln('================================='),
    writeln('   Framework de Juegos con IA'),
    writeln('================================='),
    writeln('0. Salir'),
    writeln('1. Jugar Nim'),
    writeln('2. Jugar Tic-tac-toe'),
    write('Opción: '),
    input:read_integer(Option),
    ( Option == 1 -> play(nim)
    ; Option == 2 -> play(tictactoe)
    ; Option == 0 -> writeln('Adiós.')
    ; writeln('Opción inválida.'), nl, start
    ).

play(Game) :-
    dispatch:initial_state(Game, State0),
    game_loop(Game, State0, 8),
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
