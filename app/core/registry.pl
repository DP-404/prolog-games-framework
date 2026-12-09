% Declarative game registry: discovers the modules in games/, loads them at
% startup and keeps only the ones that honour the game contract. A file whose
% module cannot be loaded or validated is reported as a warning and ignored.
% The module itself owns its display name and description (name/1,
% description/1), so adding a game does not require editing this file.
:- module(registry, [game/2, games/1, load_all/0, load_game/1, game_mode/2,
                     game_name/2, game_description/2, validate_game/1]).

:- dynamic base_dir/1.
:- dynamic discovered/0.
:- dynamic game/2.

:- prolog_load_context(directory, Dir),
   atomic_list_concat([Dir, '/../'], BaseDir),
   assertz(base_dir(BaseDir)).

% Required predicates of the game contract, including the metadata.
required_predicate(name/1).
required_predicate(description/1).
required_predicate(initial_state/1).
required_predicate(legal_move/2).
required_predicate(apply_move/3).
required_predicate(terminal/2).
required_predicate(evaluate/2).
required_predicate(show/1).
required_predicate(human_move/2).
required_predicate(first_player/1).
required_predicate(turn/2).
required_predicate(swap_turn/2).

% Load and validate every game once, before the menu is shown.
load_all :-
    ensure_discovered.

games(List) :-
    ensure_discovered,
    findall(Name, game(Name, _), List).

% Lazy path: by the time this is called discovery has already loaded the module.
load_game(Name) :-
    ensure_discovered,
    game(Name, Path),
    (   current_module(Name)
    ->  true
    ;   load_game_file(Name, Path)
    ).

game_name(Name, DisplayName) :-
    load_game(Name),
    once(call(Name:name(DisplayName))).

game_description(Name, Description) :-
    load_game(Name),
    once(call(Name:description(Description))).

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

% ----- Discovery and validation -----

ensure_discovered :-
    (   discovered
    ->  true
    ;   discover_games,
        assertz(discovered)
    ).

discover_games :-
    retractall(game(_, _)),
    games_dir(Dir),
    directory_files(Dir, Entries),
    include(is_game_file(Dir), Entries, Files),
    msort(Files, Sorted),
    forall(member(File, Sorted), discover_file(Dir, File)).

games_dir(Dir) :-
    base_dir(Base),
    atomic_list_concat([Base, '/games'], Dir).

is_game_file(Dir, File) :-
    file_name_extension(_, pl, File),
    \+ sub_atom(File, 0, 1, _, '.'),
    atomic_list_concat([Dir, '/', File], Path),
    exists_file(Path),
    \+ exists_directory(Path).

discover_file(Dir, File) :-
    file_name_extension(Module, pl, File),
    atomic_list_concat([Dir, '/', File], Path),
    atomic_list_concat(['games/', File], RelPath),
    (   load_game_file(File, Path)
    ->  (   validate_game(Module)
        ->  assertz(game(Module, RelPath))
        ;   warn('se ignora ~w: no cumple el contrato de juego', [File])
        )
    ;   true
    ).

load_game_file(File, Path) :-
    nb_setval(load_error, 0),
    setup_call_cleanup(
        asserta((user:message_hook(_, error, _) :-
                     nb_setval(load_error, 1),
                     fail), Ref),
        catch(
            (   load_files(Path, [silent(true), imports([])])
            ->  true
            ;   warn('no se pudo cargar ~w', [File]),
                fail
            ),
            Error,
            (   warn('no se pudo cargar ~w: ~w', [File, Error]),
                fail
            )
        ),
        erase(Ref)
    ),
    nb_getval(load_error, HadError),
    (   HadError =:= 0
    ->  true
    ;   warn('se ignora ~w: reportó errores al cargar', [File]),
        fail
    ).

validate_game(Module) :-
    forall(required_predicate(PI), defines(Module, PI)),
    metadata_ok(Module).

defines(Module, Name/Arity) :-
    length(Arguments, Arity),
    Head =.. [Name|Arguments],
    current_predicate(Module:Name/Arity),
    \+ predicate_property(Module:Head, imported_from(_)),
    \+ predicate_property(Module:Head, built_in).

metadata_ok(Module) :-
    once(call(Module:name(Name))),
    atom(Name),
    Name \== '',
    once(call(Module:description(Description))),
    atom(Description),
    Description \== ''.

warn(Format, Arguments) :-
    format(user_error, 'Warning: ', []),
    format(user_error, Format, Arguments),
    nl(user_error).
