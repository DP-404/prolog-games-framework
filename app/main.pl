% Main entry point: menu, session loop, turn dispatch, result display.
:- use_module(core/registry).
:- use_module(core/dispatch).
:- use_module(search/minimax).
:- use_module(core/input).
:- use_module(core/trace).
:- use_module(core/ui).

:- initialization(main, main).

% ----- Startup -----

main :-
    registry:load_all,
    show_command_notice,
    catch(start(stats(0, 0, 0)), exit_game, (nl, ui:info('Adiós.'))).

show_command_notice :-
    nl,
    ui:tip('Consejo: dentro de una partida escribe /help para ver los comandos.'),
    ui:info('En el menú de selección los comandos no funcionan').

% ----- Main menu -----

start(Stats) :-
    ui:banner('Framework de Juegos con IA'),
    registry:games(Names),
    length(Names, N),
    show_menu(Names, 1),
    DescriptionOption is N + 1,
    Exit is N + 2,
    ui:menu_option(DescriptionOption, 'Ver descripción de un juego'),
    ui:menu_option(Exit, 'Salir'),
    show_stats(Stats),
    ui:prompt('Opción: '),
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
    ->  nl, ui:info('Adiós.')
    ;   ui:error('Opción inválida.'), nl, start(Stats)
    ).

show_menu([], _).
show_menu([Game|Rest], I) :-
    registry:game_name(Game, Name),
    ui:menu_option(I, 'Jugar ~w', [Name]),
    I1 is I + 1,
    show_menu(Rest, I1).

show_description_prompt(Names) :-
    length(Names, N),
    nl,
    ui:prompt('Número de juego (1-~w): ', [N]),
    input:read_integer(Option),
    (   integer(Option), Option >= 1, Option =< N
    ->  nth1(Option, Names, Game),
        show_game_description(Game)
    ;   ui:error('Opción inválida.')
    ).

show_game_description(Game) :-
    registry:game_name(Game, Name),
    registry:game_description(Game, Description),
    nl,
    ui:title('=== ~w ===', [Name]),
    format('~w~n', [Description]).

show_stats(stats(W1, W2, D)) :-
    Total is W1 + W2 + D,
    (   Total =:= 0
    ->  true
    ;   nl,
        ui:stats('[ Victorias J1: ~w | J2: ~w | Empates: ~w ]', [W1, W2, D])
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
    ui:info('Comienza ~w.', [StarterLabel]),
    nl,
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
    ui:info('Comienza la partida.'),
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
    ui:banner(Name).

handle_play_result(abandoned, _, _, Stats, Stats) :- !,
    nl, ui:warning('Partida abandonada.').
handle_play_result(resigned(Who), Game, _, StatsIn, StatsOut) :- !,
    opponent_of(Who, Opp),
    player_label(Who, WhoLabel),
    player_label(Opp, OppLabel),
    nl,
    ui:warning('~w se rinde.', [WhoLabel]),
    ui:victory('*** ¡GANA ~w! ***', [OppLabel]),
    nl,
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
    nl, ui:prompt('Pulsa Enter para volver al menú...'), nl,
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
    nl, ui:turn('=== Turno de ~w ===', [Label]),
    % Unqualified on purpose: meta_predicate qualifies these closures with
    % the calling module (user for this file), so input: can call them later.
    register_hint_provider(hint_for(Game, State)),
    register_undo_handler(throw_undo(History, P2Type)),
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
    % current_predicate/1 also sees predicates exported by modules the game
    % imports (core/ui exports hint/2), so require the call to succeed before
    % trusting the game's hint/2; otherwise fall back to the search engine.
    (   current_predicate(Game:hint/2),
        catch(call(Game:hint(State, Move0)), _, fail)
    ->  Move = Move0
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
    nl, ui:turn('=== Turno de ~w (IA) ===', [Label]),
    ui:info('IA pensando...'),
    minimax:explain(Game, State, Depth, TopM, Explanation),
    format_move_or_raw(Game, State, TopM, FmtMove),
    ui:info('IA juega: ~w', [FmtMove]),
    trace:render(Game, State, Explanation, Lines),
    input:store_explain(Lines),
    dispatch:apply_move(Game, State, TopM, NewState).

ai_turn_spectator(Game, State, Depth, Who, NewState) :-
    ai_turn(Game, State, Depth, Who, NewState),
    spectator_pause.

% The spectator has no move to enter, but must still be able to quit: the
% command loop handles /exit (and end-of-file), and also /help or /explain.
spectator_pause :-
    catch(
        input:read_move_atom('Pulsa Enter para el siguiente movimiento (o /exit): ', _),
        resign_requested,
        (   ui:warning('En IA vs IA no hay jugador que se rinda.'),
            spectator_pause
        )).

% ----- Move formatting (uses optional game:format_move/3) -----

format_move_or_raw(Game, State, Move, Formatted) :-
    (   current_predicate(Game:format_move/3),
        catch(call(Game:format_move(State, Move, Fmt0)), _, fail)
    ->  Formatted = Fmt0
    ;   Formatted = Move
    ).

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
    nl, ui:victory(Label), nl.
default_result(draw, _) :-
    nl, ui:draw('*** EMPATE ***'), nl.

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
    ui:title('¿Quién juega como Jugador 2?'),
    ui:menu_option(1, 'Humano'),
    ui:menu_option(2, 'IA'),
    ui:menu_option(3, 'IA vs IA (espectador)'),
    ui:prompt('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> P2Type = human
    ;   Option == 2 -> P2Type = ai
    ;   Option == 3 -> P2Type = ai_ai
    ;   ui:error('Opción inválida.'), ask_player2_type(P2Type)
    ).

% Returns an abstract player1|player2, independent of the game's own turn atoms.
ask_who_starts(Starter) :-
    nl,
    ui:title('¿Quién empieza?'),
    ui:menu_option(1, 'Jugador 1'),
    ui:menu_option(2, 'Jugador 2'),
    ui:prompt('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> Starter = player1
    ;   Option == 2 -> Starter = player2
    ;   ui:error('Opción inválida.'), ask_who_starts(Starter)
    ).

ask_difficulty(Difficulty) :-
    ask_difficulty('Dificultad de la IA', Difficulty).

ask_difficulty(Label, Difficulty) :-
    nl,
    ui:title('~w:', [Label]),
    ui:menu_option(1, 'Fácil'),
    ui:menu_option(2, 'Medio'),
    ui:menu_option(3, 'Difícil'),
    ui:prompt('Opción: '),
    input:read_integer(Option),
    (   Option == 1 -> Difficulty = easy
    ;   Option == 2 -> Difficulty = medium
    ;   Option == 3 -> Difficulty = hard
    ;   ui:error('Opción inválida.'), ask_difficulty(Label, Difficulty)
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
