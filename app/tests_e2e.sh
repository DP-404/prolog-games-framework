#!/usr/bin/env bash
# End-to-end tests: drive the real console program with piped input.
# These cover what the plunit suite cannot see: main's session loop, command
# registration, the prompts and the actual menu flow.
#
# Run from app/:  bash tests_e2e.sh

set -u
cd "$(dirname "$0")"

pass=0
fail=0

run() {
    printf '%s' "$1" | swipl main.pl 2>&1
}

expect() { # label, output, needle
    if printf '%s' "$2" | grep -qF -- "$3"; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        printf 'FAIL %s: missing "%s"\n' "$1" "$3"
        printf '%s\n' "$2" | tail -n 20
    fi
}

reject() { # label, output, needle
    if printf '%s' "$2" | grep -qF -- "$3"; then
        fail=$((fail + 1))
        printf 'FAIL %s: unexpected "%s"\n' "$1" "$3"
    else
        pass=$((pass + 1))
    fi
}

expect_at_least() { # label, output, needle, minimum
    n=$(printf '%s' "$2" | grep -oF -- "$3" | wc -l)
    if [ "$n" -ge "$4" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        printf 'FAIL %s: expected at least %s "%s", got %s\n' "$1" "$4" "$3" "$n"
    fi
}

check_hint() { # label, input, expected hint fragment
    local out
    out=$(run "$2")
    expect "$1: hint" "$out" 'Sugerencia:'
    expect "$1: hint text" "$out" "$3"
    reject "$1: no missing hint" "$out" 'sin sugerencia'
    reject "$1: undo available" "$out" 'no se puede deshacer'
    expect "$1: exits" "$out" 'Adiós.'
}

# ----- Menu and description -----

out=$(run $'6\n1\n\n7\n')
expect 'description' "$out" 'Conecta 4'
expect 'menu exits' "$out" 'Adiós.'

out=$(run '')
expect 'EOF exits' "$out" 'Adiós.'

# ----- /hint and /undo in every two-player game -----

check_hint 'connect4' \
    $'1\n2\n1\n1\n/hint\n4\n/undo\n/exit\n7\n' 'columna 4'
check_hint 'nim' \
    $'2\n2\n1\n1\n/hint\n1\n1\n/undo\n/exit\n7\n' 'montón 1'
check_hint 'reversi' \
    $'3\n2\n1\n1\n/hint\na\n/undo\n/exit\n7\n' '→ ('
check_hint 'tictactoe' \
    $'5\n2\n1\n1\n/hint\n5\n/undo\n/exit\n7\n' 'fila 2, columna 2'

# Sudoku is single-player and uses its own hint/2.
out=$(run $'4\n1\n/hint\n/solve\n/exit\n7\n')
expect 'sudoku: hint' "$out" 'Sugerencia:'
reject 'sudoku: no missing hint' "$out" 'sin sugerencia'
expect 'sudoku: solve' "$out" 'Solución:'
expect 'sudoku: exits' "$out" 'Adiós.'

# ----- Prompts come back after commands -----

out=$(run $'1\n2\n1\n1\n/help\n4\n/exit\n7\n')
expect 'help: listing' "$out" 'Comandos disponibles'
expect_at_least 'help: prompt restored' "$out" 'Columna (1-7): ' 2

out=$(run $'1\n2\n1\n1\n/explain\n4\n/exit\n7\n')
expect 'explain: empty buffer' "$out" 'sin explicación'
expect_at_least 'explain: prompt restored' "$out" 'Columna (1-7): ' 2

out=$(run $'1\n2\n1\n1\n4\n?\n4\n/exit\n7\n')
expect 'explain: principal line' "$out" 'Línea principal:'
expect 'explain: node count' "$out" 'Nodos explorados:'
reject 'explain: not the empty message' "$out" 'sin explicación'

out=$(run $'1\n2\n1\n1\n/foo\n9\n4\n/exit\n7\n')
expect 'unknown command' "$out" 'Comando desconocido'
expect 'invalid move' "$out" 'Columna inválida'

# ----- The move line stays clean; search details belong to /explain -----

out=$(run $'1\n2\n1\n1\n4\n/exit\n7\n')
expect 'ai move: announced' "$out" 'IA juega:'
reject 'ai move: no value or node count' "$out" 'valor '

# ----- AI vs AI is a spectator mode, but /exit must still leave the game -----

out=$(run $'1\n3\n1\n1\n/exit\n\n7\n')
expect 'ai vs ai: abandon' "$out" 'Partida abandonada.'
expect 'ai vs ai: exits' "$out" 'Adiós.'

# ----- Abandon vs resign and session statistics -----

out=$(run $'1\n2\n1\n1\n/exit\n\n7\n')
expect 'abandon: notice' "$out" 'Partida abandonada.'
reject 'abandon: no stats' "$out" 'Victorias J1'

out=$(run $'1\n2\n1\n1\n/resign\n\n7\n')
expect 'resign: notice' "$out" 'Jugador 1 se rinde.'
expect 'resign: winner' "$out" 'GANA Jugador 2'
expect 'resign: stats' "$out" 'Victorias J1: 0'

# ----- Sudoku undo is still a graceful warning -----

out=$(run $'4\n1\n/undo\n/solve\n/exit\n7\n')
expect 'sudoku: expected undo warning' "$out" 'no se puede deshacer'
expect 'sudoku: solve after undo' "$out" 'Solución:'

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
