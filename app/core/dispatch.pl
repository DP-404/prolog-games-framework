:- module(dispatch, [
    initial_state/2, legal_move/3, apply_move/4, terminal/3,
    evaluate/3, show/2, human_move/3, first_player/2, turn/3
]).

:- use_module('../games/nim', []).
:- use_module('../games/tictactoe', []).

initial_state(Game, S)     :- call(Game:initial_state(S)).
legal_move(Game, S, M)     :- call(Game:legal_move(S, M)).
apply_move(Game, S, M, N)  :- call(Game:apply_move(S, M, N)).
terminal(Game, S, R)       :- call(Game:terminal(S, R)).
evaluate(Game, S, V)       :- call(Game:evaluate(S, V)).
show(Game, S)              :- call(Game:show(S)).
human_move(Game, S, M)     :- call(Game:human_move(S, M)).
first_player(Game, P)      :- call(Game:first_player(P)).
turn(Game, S, T)           :- call(Game:turn(S, T)).
