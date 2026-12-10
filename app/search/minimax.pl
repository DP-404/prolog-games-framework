% Generic search engine: negamax with alpha-beta pruning.
% The engine knows nothing about any specific game; it only calls the
% dispatch contract. State is passed by argument (no assert/retract).
:- module(minimax, [best_move/4, value/4, move_scores/4, explain/5]).

:- use_module(library(lists)).
:- use_module('../core/dispatch', []).

% ----- Public API -----

% Full ranking: list of Value-Move, sorted best-first.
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

% ----- Decision trace -----

% explain(+Game, +State, +Depth, -BestMove, -Explanation) is semidet.
%
% Same root search as move_scores/4 plus bookkeeping. Explanation is
%   explanation(Move, Value, Nodes, Cuts, Line, Ranked)
% Ranked is [rank(Move, Value, Nodes, Cuts, Line), ...] best first; Line is
% the principal variation (chosen move, best reply, best answer, ...).
% Nodes and Cuts are totals over every root candidate. The trace is data:
% printing it is the job of core/trace.pl.
explain(Game, State, Depth, BestMove, Explanation) :-
    findall(V-M-N-C-L,
            (   dispatch:legal_move(Game, State, M),
                dispatch:apply_move(Game, State, M, Next),
                value_traced(Game, Next, Depth, -100000, 100000, V0, N-C, L0),
                V is -V0,
                L = [M|L0]
            ),
            Pairs),
    Pairs \== [],
    keysort(Pairs, Asc),
    reverse(Asc, Ranked0),
    Ranked0 = [BestValue-BestMove-_-_-BestLine|_],
    sum_nodes(Ranked0, Nodes),
    sum_cuts(Ranked0, Cuts),
    maplist(to_rank, Ranked0, Ranked),
    Explanation = explanation(BestMove, BestValue, Nodes, Cuts,
                              BestLine, Ranked).

to_rank(V-M-N-C-L, rank(M, V, N, C, L)).

sum_nodes([], 0).
sum_nodes([_-_-N-_-_|Rest], Total) :-
    sum_nodes(Rest, RestTotal),
    Total is N + RestTotal.

sum_cuts([], 0).
sum_cuts([_-_-_-C-_|Rest], Total) :-
    sum_cuts(Rest, RestTotal),
    Total is C + RestTotal.

% ----- Negamax with alpha-beta -----

value(Game, State, Depth, Value) :-
    value_ab(Game, State, Depth, -100000, 100000, Value).

value_ab(Game, State, Depth, Alpha, Beta, Value) :-
    (   dispatch:terminal(Game, State, Res), Res \= ongoing
    ->  terminal_value(Game, State, Res, Value)
    ;   Depth =< 0
    ->  dispatch:evaluate(Game, State, Value)
    ;   Depth1 is Depth - 1,
        findall(M, dispatch:legal_move(Game, State, M), Moves),
        Moves = [M0|Ms],
        dispatch:apply_move(Game, State, M0, N0),
        value_ab(Game, N0, Depth1, -Beta, -Alpha, V0),
        Value0 is -V0,
        Alpha0 is max(Alpha, Value0),
        (   Alpha0 >= Beta
        ->  Value = Value0
        ;   value_ab_rest(Game, State, Ms, Depth1, Alpha0, Beta, Value0, Value)
        )
    ).

value_ab_rest(_, _, [], _, _, _, Acc, Acc) :- !.
value_ab_rest(Game, State, [M|Ms], Depth, Alpha, Beta, Acc, Value) :-
    dispatch:apply_move(Game, State, M, Next),
    value_ab(Game, Next, Depth, -Beta, -Alpha, V),
    Value1 is -V,
    Acc1 is max(Acc, Value1),
    Alpha1 is max(Alpha, Acc1),
    (   Alpha1 >= Beta
    ->  Value = Acc1
    ;   value_ab_rest(Game, State, Ms, Depth, Alpha1, Beta, Acc1, Value)
    ).

% ----- Traced negamax (same pruning, plus node/cut counts and principal line) -----

value_traced(Game, State, Depth, Alpha, Beta, Value, Nodes-Cuts, Line) :-
    (   dispatch:terminal(Game, State, Res), Res \= ongoing
    ->  terminal_value(Game, State, Res, Value),
        Nodes = 1,
        Cuts = 0,
        Line = []
    ;   Depth =< 0
    ->  dispatch:evaluate(Game, State, Value),
        Nodes = 1,
        Cuts = 0,
        Line = []
    ;   Depth1 is Depth - 1,
        findall(M, dispatch:legal_move(Game, State, M), Moves),
        trace_moves(Game, State, Moves, Depth1, Alpha, Beta,
                    Value, Nodes0-Cuts0, Line),
        Nodes is Nodes0 + 1,
        Cuts = Cuts0
    ).

trace_moves(Game, State, [Move|Moves], Depth, Alpha, Beta, Value, Nodes-Cuts, Line) :-
    dispatch:apply_move(Game, State, Move, Next),
    value_traced(Game, Next, Depth, -Beta, -Alpha, V, N0-C0, L),
    Value0 is -V,
    (   Moves == []
    ->  Value = Value0,
        Nodes = N0,
        Cuts = C0,
        Line = [Move|L]
    ;   Alpha1 is max(Alpha, Value0),
        (   Alpha1 >= Beta
        ->  Value = Value0,
            Nodes = N0,
            Cuts is C0 + 1,
            Line = [Move|L]
        ;   trace_moves(Game, State, Moves, Depth, Alpha1, Beta,
                       ValueRest, NRest-CRest, LineRest),
            Nodes is N0 + NRest,
            Cuts is C0 + CRest,
            (   Value0 >= ValueRest
            ->  Value = Value0,
                Line = [Move|L]
            ;   Value = ValueRest,
                Line = LineRest
            )
        )
    ).

% Terminal values are from the perspective of the player to move.
% Since negamax negates child values, a "win for the current mover"
% becomes a negative value from the parent's view, which is what we want.
terminal_value(Game, State, wins(G), Value) :-
    dispatch:turn(Game, State, Turn),
    ( G == Turn -> Value = 1000 ; Value = -1000 ).
terminal_value(_, _, draw, 0).
