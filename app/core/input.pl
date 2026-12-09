% Console input with UI-side state and a small command language.
% Commands (? ! - and /help /hint /explain /undo /resign /exit) are
% interpreted by read_move_atom/1 and read_move/1. read_integer/1 and
% read_option/1 are command-free (used by menus and config prompts).
%
% Games may temporarily register extra slash commands with
% set_extra_commands/1; read_move_atom/1 then returns them as atoms so the
% game's own move parser can handle them.
:- module(input, [read_integer/1, read_option/1, read_move/1, read_move_atom/1,
                  store_explain/1, clear_explain/0,
                  register_hint_provider/1, clear_hint_provider/0,
                  register_undo_handler/1, clear_undo_handler/0,
                  set_extra_commands/1, clear_extra_commands/0,
                  parse_command/2, run_command/1]).

:- use_module('./ui', []).

:- dynamic last_explain/1.
:- dynamic hint_provider/1.
:- dynamic undo_handler/1.
:- dynamic extra_command/2.

% ----- Explain buffer -----

store_explain(Scores) :-
    retractall(last_explain(_)),
    assertz(last_explain(Scores)).

clear_explain :-
    retractall(last_explain(_)).

% ----- Hint handler -----

register_hint_provider(G) :-
    retractall(hint_provider(_)),
    assertz(hint_provider(G)).

clear_hint_provider :-
    retractall(hint_provider(_)).

% ----- Undo handler -----

register_undo_handler(G) :-
    retractall(undo_handler(_)),
    assertz(undo_handler(G)).

clear_undo_handler :-
    retractall(undo_handler(_)).

% ----- Extra slash commands -----

% Each element is Command-Description, for example '/solve'-'resuelve...'.
set_extra_commands(Commands) :-
    retractall(extra_command(_, _)),
    forall(member(Command-Description, Commands),
           assertz(extra_command(Command, Description))).

clear_extra_commands :-
    retractall(extra_command(_, _)).

% ----- Primitive reads (no command interpretation) -----

read_integer(N) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  throw(exit_game)
    ;   atom_string(S, S0),
        (   atom_number(S, N)
        ->  true
        ;   N = none
        )
    ).

read_option(S) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  throw(exit_game)
    ;   atom_string(S, S0)
    ).

% ----- Command parsing -----

% Maps user input to a command atom. Aliases (? ! -) preserved for
% backward compatibility. Fails for anything that is not a command,
% leaving the caller to interpret the input as a move value.
parse_command('?', explain).
parse_command('!', hint).
parse_command('-', undo).
parse_command('/help', help).
parse_command('/?', help).
parse_command('/hint', hint).
parse_command('/explain', explain).
parse_command('/undo', undo).
parse_command('/resign', resign).
parse_command('/surrender', resign).
parse_command('/exit', exit).
parse_command('/quit', exit).

run_command(help)    :- show_help.
run_command(hint)    :- show_last_hint.
run_command(explain) :- show_last_explain.
run_command(undo)    :- handle_undo.
run_command(resign)  :- throw(resign_requested).
run_command(exit)    :- throw(exit_game).

show_help :-
    ui:title('  Comandos disponibles:'),
    writeln('    /help       esta ayuda'),
    writeln('    /hint       sugiere el mejor movimiento (alias: !)'),
    writeln('    /explain    ranking de la última decisión de la IA (alias: ?)'),
    writeln('    /undo       deshace el último movimiento (alias: -)'),
    writeln('    /resign     te rindes (en juegos de un jugador, abandonas)'),
    writeln('    /exit       abandona la partida actual (no cuenta en stats)'),
    forall(extra_command(Command, Description),
           format('    ~w  ~w~n', [Command, Description])),
    ui:prompt('  > ').

% ----- Move reads (interpret commands, then return the raw atom) -----

read_move_atom(S) :-
    read_line_to_string(user_input, S0),
    (   S0 == end_of_file
    ->  throw(exit_game)
    ;   atom_string(Raw, S0),
        downcase_atom(Raw, Lower),
        (   parse_command(Lower, Cmd)
        ->  run_command(Cmd),
            read_move_atom(S)
        ;   extra_command(Lower, _)
        ->  S = Lower
        ;   atom_concat('/', _, Lower)
        ->  ui:error('  Comando desconocido. /help para ver comandos.'),
            read_move_atom(S)
        ;   S = Lower
        )
    ).

read_move(N) :-
    read_move_atom(S),
    (   atom_number(S, N)
    ->  true
    ;   N = none
    ).

% ----- Command implementations -----

show_last_explain :-
    (   last_explain(Scores)
    ->  ui:title('  Última decisión de la IA:'),
        forall(member(V-M, Scores),
               format('    ~w → ~w~n', [M, V])),
        ui:prompt('  > ')
    ;   ui:warning('  (sin explicación disponible todavía)'),
        ui:prompt('  > ')
    ).

show_last_hint :-
    (   hint_provider(G),
        catch(call(G, Move), _, fail)
    ->  ui:hint('  Sugerencia: ~w', [Move]),
        ui:prompt('  > ')
    ;   ui:warning('  (sin sugerencia disponible)'),
        ui:prompt('  > ')
    ).

% Throws undo_requested on success. Fails quietly on unavailable undo.
handle_undo :-
    (   undo_handler(G)
    ->  (   catch(call(G), _, fail)
        ->  throw(undo_requested)
        ;   ui:warning('  (no se puede deshacer)'),
            ui:prompt('  > ')
        )
    ;   ui:warning('  (undo no disponible en este contexto)'),
        ui:prompt('  > ')
    ).
