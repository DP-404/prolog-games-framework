:- module(minimax, [best_move/4, value/4, move_scores/4]).

:- use_module('../core/dispatch', []).

move_scores(Game, State, Depth, SortedPairs) :-
    findall(Value-M,
            ( dispatch:legal_move(Game, State, M),
              dispatch:apply_move(Game, State, M, Next),
              value(Game, Next, Depth, V),
              Value is -V ),
            Pairs),
    keysort(Pairs, Asc),
    reverse(Asc, SortedPairs).

best_move(Game, State, Depth, BestMove) :-
    move_scores(Game, State, Depth, [_-BestMove|_]).

value(Game, State, Depth, Value) :-
    value_ab(Game, State, Depth, -100000, 100000, Value).

value_ab(Game, State, Depth, Alpha, Beta, Value) :-
    ( dispatch:terminal(Game, State, Res), Res \= ongoing
    -> terminal_value(Game, State, Res, Value)
    ; Depth =< 0
    -> dispatch:evaluate(Game, State, Value)
    ; Depth1 is Depth - 1,
      findall(M, dispatch:legal_move(Game, State, M), Moves),
      Moves = [M0|Ms],
      dispatch:apply_move(Game, State, M0, N0),
      value_ab(Game, N0, Depth1, -Beta, -Alpha, V0),
      Value0 is -V0,
      Alpha0 is max(Alpha, Value0),
      ( Alpha0 >= Beta
      -> Value = Value0
      ; value_ab_rest(Game, State, Ms, Depth1, Alpha0, Beta, Value0, Value)
      )
    ).

value_ab_rest(_, _, [], _, _, _, Acc, Acc) :- !.
value_ab_rest(Game, State, [M|Ms], Depth, Alpha, Beta, Acc, Value) :-
    dispatch:apply_move(Game, State, M, Next),
    value_ab(Game, Next, Depth, -Beta, -Alpha, V),
    Value1 is -V,
    Acc1 is max(Acc, Value1),
    Alpha1 is max(Alpha, Acc1),
    ( Alpha1 >= Beta
    -> Value = Acc1
    ; value_ab_rest(Game, State, Ms, Depth, Alpha1, Beta, Acc1, Value)
    ).

terminal_value(Game, State, wins(G), Value) :-
    dispatch:turn(Game, State, Turn),
    ( G == Turn -> Value = 1000 ; Value = -1000 ).
terminal_value(_, _, draw, 0).
