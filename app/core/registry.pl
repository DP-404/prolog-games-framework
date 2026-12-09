% Declarative game registry: maps each game module to its file.
% The module itself owns its display name and description (name/1,
% description/1), so adding a game does not require editing the menu.
:- module(registry, [game/2, games/1, load_game/1, game_mode/2,
                     game_name/2, game_description/2]).

:- dynamic base_dir/1.

:- prolog_load_context(directory, Dir),
   atomic_list_concat([Dir, '/../'], BaseDir),
   assertz(base_dir(BaseDir)).

% game(Module, RelativePath)
game(nim,           'games/nim.pl').
game(tictactoe,     'games/tictactoe.pl').
game(connect4,      'games/connect4.pl').
game(reversi,       'games/reversi.pl').
game(sudoku,        'games/sudoku.pl').

games(List) :-
    findall(N, game(N, _), List).

% Lazy load: only loads a game module the first time it is referenced.
load_game(Name) :-
    game(Name, Path),
    (   current_module(Name)
    ->  true
    ;   base_dir(Base),
        atomic_list_concat([Base, '/', Path], Full),
        absolute_file_name(Full, Abs, [access(read)]),
        load_files(Abs, [silent(true), imports([])])
    ).

game_name(Name, DisplayName) :-
    load_game(Name),
    call(Name:name(DisplayName)).

game_description(Name, Description) :-
    load_game(Name),
    call(Name:description(Description)).

% A game opts into single-player only when its own module defines mode/1.
% current_predicate/1 alone is not enough: SWI-Prolog provides a built-in
% mode/1, so every loaded module would look like it declares a mode.
game_mode(Name, Mode) :-
    load_game(Name),
    (   current_predicate(Name:mode/1),
        \+ predicate_property(Name:mode(_), imported_from(_)),
        \+ predicate_property(Name:mode(_), built_in)
    ->  call(Name:mode(Mode))
    ;   Mode = two_player
    ).
