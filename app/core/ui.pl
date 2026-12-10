% Semantic console styling built on library(ansi_term).
%
% Every predicate falls back to plain text when the output stream is not a
% terminal or when the color_term flag is false, so captured output (tests,
% redirections to files or atoms) stays free of escape sequences.
:- module(ui, [
    banner/1,
    title/1, title/2,
    info/1, info/2,
    tip/1, tip/2,
    hint/1, hint/2,
    warning/1, warning/2,
    error/1, error/2,
    success/1, success/2,
    victory/1, victory/2,
    draw/1, draw/2,
    turn/1, turn/2,
    stats/1, stats/2,
    menu_option/2, menu_option/3,
    prompt/1, prompt/2,
    styled/3, styled_line/3
]).

:- use_module(library(ansi_term)).

% ----- Decorative headings -----

banner(Title) :-
    Line = '═════════════════════════════════',
    nl,
    ansi_format([fg(cyan)], '~w~n', [Line]),
    ansi_format([bold, fg(cyan)], '   ~w~n', [Title]),
    ansi_format([fg(cyan)], '~w~n', [Line]).

title(Text) :- title('~w', [Text]).
title(Format, Args) :- styled_line([bold, fg(cyan)], Format, Args).

% ----- Informational text -----

info(Text) :- info('~w', [Text]).
info(Format, Args) :- styled_line([fg(cyan)], Format, Args).

tip(Text) :- tip('~w', [Text]).
tip(Format, Args) :- styled_line([fg(green)], Format, Args).

hint(Text) :- hint('~w', [Text]).
hint(Format, Args) :- styled_line([fg(green)], Format, Args).

success(Text) :- success('~w', [Text]).
success(Format, Args) :- styled_line([bold, fg(green)], Format, Args).

% ----- Warnings and errors -----

warning(Text) :- warning('~w', [Text]).
warning(Format, Args) :- styled_line([fg(yellow)], Format, Args).

error(Text) :- error('~w', [Text]).
error(Format, Args) :- styled_line([bold, fg(red)], Format, Args).

% ----- Turn and result markers -----

turn(Text) :- turn('~w', [Text]).
turn(Format, Args) :- styled_line([bold, fg(magenta)], Format, Args).

victory(Text) :- victory('~w', [Text]).
victory(Format, Args) :- styled_line([bold, fg(green)], Format, Args).

draw(Text) :- draw('~w', [Text]).
draw(Format, Args) :- styled_line([bold, fg(yellow)], Format, Args).

stats(Text) :- stats('~w', [Text]).
stats(Format, Args) :- styled_line([fg(yellow)], Format, Args).

% ----- Menu and prompts -----

menu_option(Number, Text) :- menu_option(Number, '~w', [Text]).
menu_option(Number, Format, Args) :-
    format(atom(Text), Format, Args),
    ansi_format([bold, fg(cyan)], '~w.', [Number]),
    format(' ~w~n', [Text]).

prompt(Text) :- prompt('~w', [Text]).
prompt(Format, Args) :- ansi_format([bold], Format, Args).

% ----- Shared helpers -----

% Generic entry point used by the games for board cells. Style is an
% ansi_term attribute list, e.g. [bold, fg(red)] or [fg(white), bg(red)].
styled(Style, Format, Args) :-
    ansi_format(Style, Format, Args).

styled_line(Style, Format, Args) :-
    styled(Style, Format, Args),
    nl.
