% Declarative game registry: the single source of truth for available games.
% Adding a game = one game/3 fact + the game module file.
:- module(registry, [game/3, games/1, load_game/1]).

:- dynamic base_dir/1.

:- prolog_load_context(directory, Dir),
   atomic_list_concat([Dir, '/../'], BaseDir),
   assertz(base_dir(BaseDir)).

% game(Name, RelativePath, Description)
game(nim,           'games/nim.pl',         'Jugar Nim').
game(tictactoe,     'games/tictactoe.pl',   'Jugar Tic-tac-toe').
game(connect4,      'games/connect4.pl',    'Jugar Conecta 4').
game(reversi,       'games/reversi.pl',     'Jugar Reversi').
game(sudoku,        'games/sudoku.pl',      'Jugar Sudoku').

games(List) :-
    findall(N, game(N, _, _), List).

% Lazy load: only loads a game module the first time it is referenced.
load_game(Name) :-
    game(Name, Path, _),
    (   current_module(Name)
    ->  true
    ;   base_dir(Base),
        atomic_list_concat([Base, '/', Path], Full),
        absolute_file_name(Full, Abs, [access(read)]),
        load_files(Abs, [silent(true), imports([])])
    ).
