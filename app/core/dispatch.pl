% Dynamic game dispatcher: forwards each contract call to the game's module.
% The game name is a runtime variable, so this is pure meta-programming.
:- module(dispatch, [
    initial_state/2, initial_state/3, legal_move/3, apply_move/4, terminal/3,
    evaluate/3, show/2, human_move/3, first_player/2, turn/3,
    swap_turn/3
]).

:- use_module('./registry', []).

ensure(Game) :- registry:load_game(Game).

initial_state(Game, S)     :- ensure(Game), call(Game:initial_state(S)).
initial_state(Game, C, S)  :- ensure(Game), call(Game:initial_state(C, S)).
legal_move(Game, S, M)     :- ensure(Game), call(Game:legal_move(S, M)).
apply_move(Game, S, M, N)  :- ensure(Game), call(Game:apply_move(S, M, N)).
terminal(Game, S, R)       :- ensure(Game), call(Game:terminal(S, R)).
evaluate(Game, S, V)       :- ensure(Game), call(Game:evaluate(S, V)).
show(Game, S)              :- ensure(Game), call(Game:show(S)).
human_move(Game, S, M)     :- ensure(Game), call(Game:human_move(S, M)).
first_player(Game, P)      :- ensure(Game), call(Game:first_player(P)).
turn(Game, S, T)           :- ensure(Game), call(Game:turn(S, T)).
swap_turn(Game, S, S2)     :- ensure(Game), call(Game:swap_turn(S, S2)).
