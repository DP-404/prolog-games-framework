% Main entry point: menu, session loop, turn dispatch, result display.
:- use_module(core/registry).
:- use_module(core/dispatch).
:- use_module(search/minimax).
:- use_module(core/input).

:- initialization(main, main).

% ----- Startup -----

main :-
    forall(registry:game(N, _),
        (   registry:load_game(N)
        ->  true
        ;   format('Warning: could not load ~w~n', [N])
        )),
    show_command_notice,
    catch(start(stats(0, 0, 0)), exit_game, (nl, writeln('Adiós.'))).

show_command_notice :-
    nl,
    writeln('Consejo: dentro de una partida escribe /help para ver los comandos.'),
    writeln('En el menú de selección los comandos no funcionan.').

% ----- Main menu -----

start(Stats) :-
    nl,
    writeln('================================='),
    writeln('   Framework de Juegos con IA'),
    writeln('================================='),
    registry:games(Names),
    length(Names, N),
    show_menu(Names, 1),
    DescriptionOption is N + 1,
    Exit is N + 2,
    format('~w. Ver descripción de un juego~n', [DescriptionOption]),
    format('~w. Salir~n', [Exit]),
    show_stats(Stats),
    write('Opción: '),
    input:read_integer(Option),
    (   integer(Option), Option >= 1, Option =< N
    ->  nth1(Option, Names, Game),
        play(Game, Stats, Stats2),
        start(Stats2)
    ;   Option == DescriptionOption
    ->  show_description_prompt(Names),
        pause,
        start(Stats)
    ;   Option == Exit
    ->  writeln('Adiós.')
    ;   writeln('Opción inválida.'), nl, start(Stats)
    ).

show_menu([], _).
show_menu([Game|Rest], I) :-
    registry:game_name(Game, Name),
    format('~w. Jugar ~w~n', [I, Name]),
    I1 is I + 1,
    show_menu(Rest, I1).

show_description_prompt(Names) :-
    length(Names, N),
    nl,
    format('Número de juego (1-~w): ', [N]),
    input:read_integer(Option),
    (   integer(Option), Option >= 1, Option =< N
    ->  nth1(Option, Names, Game),
        show_game_description(Game)
    ;   writeln('Opción inválida.')
    ).

show_game_description(Game) :-
    registry:game_name(Game, Name),
    registry:game_description(Game, Description),
    nl,
    format('=== ~w ===~n', [Name]),
    format('~w~n', [Description]).

show_stats(stats(W1, W2, D)) :-
    Total is W1 + W2 + D,
    (   Total =:= 0
    ->  true
    ;   nl,
        format('[ Victorias J1: ~w | J2: ~w | Empates: ~w ]~n', [W1, W2, D])
    ).

% ----- Session: one full game -----

% Games may declare mode(single) to opt out of the two-player setup.
play(Game, StatsIn, StatsOut) :-
    (   registry:game_mode(Game, single)
    ->  play_single(Game, StatsIn, StatsOut)
    ;   play_two_player(Game, StatsIn, StatsOut)
    ).

play_two_player(Game, StatsIn, StatsOut) :-
    configure_session(Game, P2Type, Depth, Starter, State1),
    announce_start(Game),
    player_label(Starter, StarterLabel),
    format('Comienza ~w.~n~n', [StarterLabel]),
    catch(
        catch(
            game_loop(Game, State1, Depth, P2Type, [], Result, FinalState),
            exit_game,
            Result = abandoned
        ),
        resign(Who),
        Result = resigned(Who)
    ),
    handle_play_result(Result, Game, FinalState, StatsIn, StatsOut),
    pause.

play_single(Game, StatsIn, StatsOut) :-
    configure_single_session(Game, State1),
    announce_start(Game),
    writeln('Comienza la partida.'),
    nl,
    catch(
        catch(
            game_loop(Game, State1, 0, human, [], Result, FinalState),
            exit_game,
            Result = abandoned
        ),
        resign(_),
        Result = abandoned
    ),
    handle_play_result(Result, Game, FinalState, StatsIn, StatsOut),
    pause.

announce_start(Game) :-
    registry:game_name(Game, Name),
    nl,
    writeln('================================='),
    format('   ~w~n', [Name]),
    writeln('=================================').

handle_play_result(abandoned, _, _, Stats, Stats) :- !,
    writeln('Partida abandonada.').
handle_play_result(resigned(Who), Game, _, StatsIn, StatsOut) :- !,
    opponent_of(Who, Opp),
    player_label(Who, WhoLabel),
    player_label(Opp, OppLabel),
    nl,
    format('~w se rinde.~n', [WhoLabel]),
    format('*** ¡GANA ~w! ***~n~n', [OppLabel]),
    update_stats(Game, StatsIn, wins(Opp), StatsOut).
handle_play_result(Result, Game, FinalState, StatsIn, StatsOut) :-
    show_result(Result, Game, FinalState),
    update_stats(Game, StatsIn, Result, StatsOut).

opponent_of(player1, player2).
opponent_of(player2, player1).

configure_session(Game, P2Type, Depth, Starter, State1) :-
    input:clear_explain,
    input:clear_hint_provider,
    input:clear_undo_handler,
    input:clear_extra_commands,
    ask_player2_type(P2Type),
    ask_who_starts(Starter),
    (   (P2Type == ai ; P2Type == ai_ai)
    ->  ask_difficulty(Difficulty),
        depth_for(Game, Difficulty, Depth)
    ;   Depth = 0
    ),
    dispatch:initial_state(Game, State0),
    (   Starter == player2
    ->  dispatch:swap_turn(Game, State0, State1)
    ;   State1 = State0
    ).

configure_single_session(Game, State1) :-
    input:clear_explain,
    input:clear_hint_provider,
    input:clear_undo_handler,
    input:clear_extra_commands,
    (   current_predicate(Game:initial_state/2)
    ->  ask_difficulty('Dificultad', Difficulty),
        dispatch:initial_state(Game, Difficulty, State1)
    ;   dispatch:initial_state(Game, State1)
    ).

pause :-
    nl, write('Pulsa Enter para volver al menú...'), nl,
    read_line_to_string(user_input, _).

% ----- Game loop -----

game_loop(Game, State, Depth, P2Type, History, Result, FinalState) :-
    dispatch:show(Game, State),
    (   dispatch:terminal(Game, State, Res), Res \= ongoing
    ->  Result = Res,
        FinalState = State
    ;   whose_turn(Game, State, Who),
        play_turn(Game, State, Depth, P2Type, History, Who, Result, FinalState)
    ).

play_turn(Game, State, Depth, P2Type, History, Who, Result, FinalState) :-
    (   P2Type == ai_ai
    ->  ai_turn_spectator(Game, State, Depth, Who, State1),
        game_loop(Game, State1, Depth, P2Type, [State|History], Result, FinalState)
    ;   (Who == player1 ; P2Type == human)
    ->  human_play(Game, State, Depth, P2Type, History, Who, Result, FinalState)
    ;   ai_turn(Game, State, Depth, Who, State1),
        game_loop(Game, State1, Depth, P2Type, [State|History], Result, FinalState)
    ).

whose_turn(Game, State, Who) :-
    dispatch:turn(Game, State, T),
    dispatch:first_player(Game, First),
    ( T == First -> Who = player1 ; Who = player2 ).

% ----- Human turn (with undo, resign) -----

% Two nested catches:
%   inner: undo_requested -> State1 = undo_requested (handled locally)
%   outer: resign_requested -> throw(resign(Who)) (bubbles to play/3)
% exit_game is not caught here; it bubbles straight to play/3.
human_play(Game, State, Depth, P2Type, History, Who, Result, FinalState) :-
    catch(
        catch(
            human_turn(Game, State, Who, P2Type, History, State1, History1),
            undo_requested,
            State1 = undo_requested
        ),
        resign_requested,
        throw(resign(Who))
    ),
    (   State1 == undo_requested
    ->  undo(P2Type, History, State2, History2),
        game_loop(Game, State2, Depth, P2Type, History2, Result, FinalState)
    ;   game_loop(Game, State1, Depth, P2Type, History1, Result, FinalState)
    ).

human_turn(Game, State, Who, P2Type, History, NewState, NewHistory) :-
    player_label(Who, Label),
    format('~n=== Turno de ~w ===~n', [Label]),
    input:register_hint_provider(hint_for(Game, State)),
    input:register_undo_handler(throw_undo(History, P2Type)),
    setup_call_cleanup(
        true,
        (   dispatch:human_move(Game, State, Move),
            dispatch:apply_move(Game, State, Move, NewState),
            NewHistory = [State|History]
        ),
        (   input:clear_hint_provider,
            input:clear_undo_handler
        )
    ).

hint_for(Game, State, Formatted) :-
    (   current_predicate(Game:hint/2)
    ->  call(Game:hint(State, Move))
    ;   minimax:best_move(Game, State, 3, Move)
    ),
    format_move_or_raw(Game, State, Move, Formatted).

% ----- Undo -----

throw_undo(History, P2Type) :-
    can_undo(P2Type, History),
    !.

% In PvE, undo rewinds both the human's move and the AI's reply.
can_undo(ai, History) :-
    length(History, L), L >= 2.
% In PvP, undo rewinds one move (the previous player can replay).
can_undo(human, History) :-
    History \== [].

undo(ai, [_, S0|Rest], S0, Rest) :- !.
undo(human, [S0|Rest], S0, Rest) :- !.

% ----- AI turn -----

ai_turn(Game, State, Depth, Who, NewState) :-
    player_label(Who, Label),
    nl, format('=== Turno de ~w (IA) ===~n', [Label]),
    writeln('IA pensando...'),
    minimax:move_scores(Game, State, Depth, Scores),
    Scores = [_-TopM|_],
    format_move_or_raw(Game, State, TopM, FmtMove),
    format('IA juega: ~w~n', [FmtMove]),
    format_scores(Game, State, Scores, FmtScores),
    input:store_explain(FmtScores),
    dispatch:apply_move(Game, State, TopM, NewState).

ai_turn_spectator(Game, State, Depth, Who, NewState) :-
    ai_turn(Game, State, Depth, Who, NewState),
    write('Pulsa Enter para el siguiente movimiento...'),
    nl,
    read_line_to_string(user_input, _).

% ----- Move formatting (uses optional game:format_move/3) -----

format_move_or_raw(Game, State, Move, Formatted) :-
    (   current_predicate(Game:format_move/3),
        catch(call(Game:format_move(State, Move, Fmt0)), _, fail)
    ->  Formatted = Fmt0
    ;   Formatted = Move
    ).

format_scores(Game, State, Scores, FmtScores) :-
    (   current_predicate(Game:format_move/3)
    ->  maplist(format_one(Game, State), Scores, FmtScores)
    ;   FmtScores = Scores
    ).

format_one(Game, State, V-M, V-F) :-
    call(Game:format_move(State, M, F)).

% ----- Result display (uses optional game:show_victory/1) -----

show_result(Result, Game, FinalState) :-
    (   current_predicate(Game:show_victory/1)
    ->  call(Game:show_victory(FinalState))
    ;   default_result(Result, Game)
    ).

default_result(wins(Winner), Game) :-
    dispatch:first_player(Game, First),
    (   Winner == First
    ->  Label = '*** ¡GANA JUGADOR 1! ***'
    ;   Label = '*** ¡GANA JUGADOR 2! ***'
    ),
    nl, writeln(Label), nl.
default_result(draw, _) :-
    nl, writeln('*** EMPATE ***'), nl.

% ----- Session statistics -----

update_stats(Game, stats(W1, W2, D), Result, StatsOut) :-
    (   Result == draw
    ->  Dn is D + 1,
        StatsOut = stats(W1, W2, Dn)
    ;   Result = wins(W),
        dispatch:first_player(Game, First),
        (   W == First
        ->  W1n is W1 + 1,
            StatsOut = stats(W1n, W2, D)
        ;   W2n is W2 + 1,
            StatsOut = stats(W1, W2n, D)
        )
    ).

% ----- Configuration prompts -----

ask_player2_type(P2Type) :-
    nl,
    writeln('¿Quién juega como Jugador 2?'),
    writeln('1. Humano'),
    writeln('2. IA'),
    writeln('3. IA vs IA (espectador)'),
    write('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> P2Type = human
    ;   Option == 2 -> P2Type = ai
    ;   Option == 3 -> P2Type = ai_ai
    ;   writeln('Opción inválida.'), ask_player2_type(P2Type)
    ).

% Returns an abstract player1|player2, independent of the game's own turn atoms.
ask_who_starts(Starter) :-
    nl,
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
    ask_difficulty('Dificultad de la IA', Difficulty).

ask_difficulty(Label, Difficulty) :-
    nl,
    format('~w:~n', [Label]),
    writeln('1. Fácil'),
    writeln('2. Medio'),
    writeln('3. Difícil'),
    write('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> Difficulty = easy
    ;   Option == 2 -> Difficulty = medium
    ;   Option == 3 -> Difficulty = hard
    ;   writeln('Opción inválida.'), ask_difficulty(Label, Difficulty)
    ).

depth_for(Game, Difficulty, Depth) :-
    game_base_depth(Game, Base),
    (   Difficulty == easy -> Depth is max(1, Base // 2)
    ;   Difficulty == medium -> Depth = Base
    ;   Difficulty == hard -> Depth is Base + 1
    ).

game_base_depth(Game, Base) :-
    (   current_predicate(Game:search_depth/1)
    ->  call(Game:search_depth(Base))
    ;   Base = 8
    ).

player_label(player1, 'Jugador 1').
player_label(player2, 'Jugador 2').
