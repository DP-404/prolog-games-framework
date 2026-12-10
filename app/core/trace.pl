% Rendering of the decision trace produced by minimax:explain/5.
%
% The search returns a term; this module turns it into printable lines. That
% keeps the engine free of presentation details and makes the text testable
% without capturing the console. Concrete move names come from the optional
% game:format_move/3, with the raw term as fallback.
:- module(trace, [render/4]).

:- use_module('./dispatch', []).

% render(+Game, +State, +Explanation, -Lines)
render(Game, State, Explanation, Lines) :-
    Explanation = explanation(Move, Value, Nodes, Cuts, Line, Ranked),
    format_move(Game, State, Move, FmtMove),
    line_text(Game, State, Line, FmtLine),
    length(Line, Plies),
    format(atom(Head), 'Movimiento: ~w', [FmtMove]),
    format(atom(Val), 'Valor: ~w', [Value]),
    format(atom(Stats), 'Nodos explorados: ~w · cortes alfa-beta: ~w',
           [Nodes, Cuts]),
    (   Plies > 1
    ->  format(atom(Pv), 'Línea principal: ~w', [FmtLine])
    ;   format(atom(Pv), 'Línea principal: ~w (sin réplica a esta profundidad)',
               [FmtLine])
    ),
    ranked_lines(Game, State, Ranked, 1, RankLines),
    append([Head, Val, Stats, Pv, ''], RankLines, Lines).

ranked_lines(_, _, [], _, []).
ranked_lines(Game, State, [rank(Move, Value, Nodes, Cuts, _)|Rest], I,
             [Line|Lines]) :-
    format_move(Game, State, Move, Fmt),
    format(atom(Line),
           '  ~w. ~w  ·  valor ~w  ·  nodos ~w  ·  cortes ~w',
           [I, Fmt, Value, Nodes, Cuts]),
    I1 is I + 1,
    ranked_lines(Game, State, Rest, I1, Lines).

% Move names along the principal variation, each formatted in the state where
% it is played.
line_text(_, _, [], '').
line_text(Game, State, [Move|Moves], Text) :-
    format_move(Game, State, Move, Fmt),
    (   Moves == []
    ->  Text = Fmt
    ;   (   dispatch:apply_move(Game, State, Move, Next)
        ->  line_text(Game, Next, Moves, Rest),
            format(atom(Text), '~w → ~w', [Fmt, Rest])
        ;   Text = Fmt
        )
    ).

format_move(Game, State, Move, Formatted) :-
    (   current_predicate(Game:format_move/3),
        catch(call(Game:format_move(State, Move, Fmt0)), _, fail)
    ->  Formatted = Fmt0
    ;   Formatted = Move
    ).
