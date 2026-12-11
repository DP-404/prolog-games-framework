# Framework de Juegos con IA (Prolog)

[![CI](https://github.com/DP-404/prolog-games-framework/actions/workflows/ci.yml/badge.svg)](https://github.com/DP-404/prolog-games-framework/actions/workflows/ci.yml)

Framework extensible de juegos de mesa con IA basada en búsqueda adversarial
(negamax + poda alfa-beta). Cinco juegos incluidos: Nim, Tic-tac-toe,
Conecta 4, Reversi y Sudoku. Los cuatro primeros usan el motor de búsqueda;
Sudoku usa CLP(FD) para resolver y un DCG para leer movimientos.

El núcleo es declarativo: cada juego se describe con hechos y reglas, el estado
es un término inmutable que se pasa por argumento y la búsqueda es una relación
recursiva. La interfaz de consola, los comandos de sesión y la persistencia de
esos comandos son la parte imperativa, separada del motor.

## Requisitos

- SWI-Prolog 8.0+

## Ejecución

    cd app
    swipl main.pl

## Interfaz

El menú principal permite:

- Elegir juego.
- Ver el nombre y la descripción de cualquier juego antes de empezar.
- Configurar Jugador 2 como humano (PvP), IA (PvE) o IA vs IA (espectador).
- Elegir quién empieza (Jugador 1 o Jugador 2).
- Ajustar la dificultad (de la IA en los juegos con motor, del puzzle en Sudoku).

Al arrancar, el programa recuerda que los comandos de barra (`/help`, `/hint`,
etc.) solo funcionan dentro de una partida; en el menú de selección no se
interpretan.

Los juegos que declaran `mode(single)` omiten la configuración de Jugador 2 y
el turno inicial. Sudoku es el único juego de un jugador: la dificultad
seleccionada determina cuántas celdas vienen rellenas (fácil 35, medio 26,
difícil 17) y el tablero se genera al azar en cada partida con solución única.

Durante el turno humano, el prompt de movimiento acepta:

- Un número (o una letra, en Reversi) → movimiento. En Tic-tac-toe vale
  tanto la posición lineal `1`-`9` como fila+columna `11`-`33` (por ejemplo,
  `22` es la casilla central).
- En Sudoku, `columna fila valor` → por ejemplo `16 9` escribe un 9 en la
  columna 1, fila 6. También se aceptan `169`, `1 6 9` y separadores como
  comas o dos puntos. El valor `0` borra una celda escrita; las fijas no se
  pueden modificar.
- `/help` → lista de comandos disponibles.
- `/hint` o `!` → sugerencia del mejor movimiento. En Sudoku usa el solver
  CLP(FD), no el motor de búsqueda adversarial.
- `/explain` o `?` → traza de la última decisión de la IA: movimiento, valor,
  nodos explorados, cortes alfa-beta, línea principal y ranking de todos los
  movimientos legales.
- `/undo` o `-` → deshacer el último movimiento.
- `/resign` o `/surrender` → te rindes; en Sudoku equivale a abandonar.
- `/exit` → abandonar la partida actual (no cuenta en estadísticas).
- `/solve` → en Sudoku, muestra una solución del tablero actual.
- `/check` → en Sudoku, comprueba si el tablero actual sigue teniendo solución.

Un comando no consume el turno: al terminar su salida, el prompt del juego
vuelve a mostrarse para que el jugador escriba el movimiento.

El menú acumula estadísticas de la sesión (victorias J1 / J2 / empates) y las
muestra al volver tras cada partida. Una partida de Sudoku resuelta cuenta como
victoria de Jugador 1.

## Arquitectura

Tres capas funcionales con dependencia unidireccional, más una capa técnica
de despacho entre la interfaz y el motor:

    main.pl            (1) interfaz: menú, sesión, presentación
       │
       ▼
    core/dispatch.pl   (router) despacho dinámico, vía core/registry.pl
       │
       ▼
    search/minimax.pl  (2) motor: negamax + poda alfa-beta
       │
       ▼
    games/*.pl         (3) dominio: implementación del contrato
       │
       ▼
    puzzles/*.pl       (3) dominio auxiliar: generación y solver

Las tres capas funcionales son interfaz, motor y dominio. `dispatch.pl` no
tiene lógica de negocio: es un router que delega cada llamada al módulo del
juego. No cuenta como capa porque no aporta semántica, solo indirección.
`puzzles/sudoku.pl` pertenece al dominio: contiene la generación del tablero,
el modelo CLP(FD) y el DCG de lectura. `games/sudoku.pl` es un adaptador
delgado que traduce ese dominio al contrato del framework.

La presentación usa `core/ui.pl`, una capa semántica sobre `library(ansi_term)`:
títulos, turnos, avisos, errores, pistas y resultados se imprimen desde
predicados con nombre (`title/1`, `turn/1`, `warning/1`, etc.). Si la salida no
es una terminal, o si el flag `color_term` está en `false`, el texto se emite
sin secuencias ANSI.

Los tableros usan `ui:styled/3` para colorear celdas y caracteres de dibujo
(`┌ ─ │ ┼`) para los marcos. En Sudoku, las pistas fijas van en amarillo, los
valores del jugador en cian y los conflictos añaden fondo rojo sin ocultar el
color original de la celda. La consola debe usar UTF-8.

El flujo declarativo está en el dominio y el motor: las reglas del juego son
cláusulas, `legal_move/2` genera alternativas por backtracking y `findall/3`
las materializa para que el motor las evalúe. El motor y el dispatch no
conocen ningún juego concreto; solo el contrato y el registro. **Añadir un
juego que implemente el contrato no modifica el motor ni el dispatch.**

`search/minimax.pl` expone además `explain/5`, una variante instrumentada de la
misma búsqueda alfa-beta que devuelve la decisión como un término
`explanation(Move, Value, Nodes, Cuts, Line, Ranking)`: movimiento elegido,
valor, nodos visitados, cortes, línea principal y ranking completo. El motor no
imprime nada; `core/trace.pl` traduce ese término a líneas de texto y usa
`format_move/3` del juego cuando existe. La traza se guarda para `/explain` y
es, por tanto, datos inspeccionables y testeables, no salida de consola
capturada. El anuncio del movimiento de la IA solo muestra la jugada; el valor
y el recuento de nodos quedan bajo demanda en `/explain`.

## Contrato de juego

Cada juego es un módulo Prolog que declara sus metadatos y, además,
implementa diez predicados de contrato y, opcionalmente, seis avanzados.

Metadatos requeridos:

    name/1              description/1

Requeridos:

    initial_state/1     legal_move/2      apply_move/3
    terminal/2          evaluate/2        show/1
    human_move/2        first_player/1    turn/2
    swap_turn/2

El nombre y la descripción pertenecen al módulo del juego. El registry
descubre los archivos de `games/`, carga cada módulo y conserva solo los que
cumplen el contrato; los inválidos se avisan y se ignoran.

Opcionales (detectados vía current_predicate/1 en main.pl):

    search_depth/1      profundidad de búsqueda por defecto (default: 8)
    format_move/3       representación legible de un movimiento
    show_victory/1      visualización al finalizar la partida
    mode/1              two_player (default) o single
    initial_state/2     recibe una configuración (p. ej. dificultad) al crear el estado
    hint/2              alternativa a minimax para el comando /hint

Los requeridos los usan el motor y la interfaz. Los opcionales solo los usa
la interfaz si el juego los define. `mode(single)` evita los prompts de
Jugador 2 y del turno inicial; `initial_state/2` recibe la dificultad elegida
y `hint/2` evita que `/hint` use minimax en Sudoku.

## Añadir un juego

1. Crear `app/games/mi_juego.pl` implementando el contrato y exportando
   `name/1` y `description/1`. El nombre del archivo debe coincidir con el
   módulo: `mi_juego.pl` declara `:- module(mi_juego, ...)`.
2. Si la lógica de dominio es reutilizable o voluminosa, separarla en
   `app/puzzles/mi_juego.pl` y llamarla desde el adaptador, como hace Sudoku.

No hay que editar `registry.pl`: al arrancar se escanean los `.pl` de `games/`,
se cargan y se validan. Un archivo con error de carga o contrato incompleto
produce un warning y no aparece en el menú.

Para un juego de un jugador, añadir además `mode(single)`; si necesita recibir
la dificultad, `initial_state/2`; y si el hint no debe usar minimax, `hint/2`.
El motor, el dispatch y el menú se adaptan automáticamente, incluido el texto
`Jugar <nombre>` y la opción de ver la descripción.

## Conceptos declarativos demostrados

| Concepto | Dónde |
|---|---|
| Hechos y reglas | `games/*.pl`, `core/registry.pl` |
| Unificación y pattern matching | `apply_move/3`, `terminal/2` y `turn/2` en cada juego; meta-llamadas en `core/dispatch.pl` |
| Recursión | `minimax:value_ab/6`, `main:game_loop/7`, `reversi:walk_collect/8`, `sudoku_puzzle:segments/3` |
| `findall/3` para materializar backtracking | `minimax:move_scores/4`, `reversi:all_flips/4` |
| CLP(FD) | `puzzles/sudoku.pl`: `ins 1..9`, `all_distinct/1`, `labeling/2` |
| DCG | `puzzles/sudoku.pl`: `sudoku_move//1` |
| Meta-programación (`Game:predicate(...)`) | `core/dispatch.pl` |
| Búsqueda instrumentada que devuelve una traza como término | `minimax:explain/5` + `core/trace.pl` |
| Módulos Prolog | `core/`, `search/`, `games/`, `puzzles/` |
| If-then-else (`->`) | `main:play_turn/8`, `terminal/2` en cada juego |
| Cut (`!`) para determinismo y control de bucles | `terminal/2`, `human_move/2`, funciones de presentación |
| Negación por fallo (`\+`) sobre objetivos ground | `terminal/2` en Tic-tac-toe, Conecta 4 y Reversi |
| Inmutabilidad: estado por argumento | Motor y juegos (la UI mantiene buffers aparte) |
| `assert`/`retract` para estado de UI e infraestructura | `core/input.pl` (buffers de `? ! -` y comandos extra), `core/registry.pl` (ruta base y módulos descubiertos) |

El motor de búsqueda (`search/minimax.pl`) no usa `assert`/`retract`: el
estado del juego se pasa íntegramente por argumento. Las mutaciones están
fuera de la lógica de juego: `core/input.pl` mantiene buffers de UI para los
comandos `?`, `!` y `-`, y para los comandos extra de cada juego;
`core/registry.pl` guarda la ruta base y los módulos descubiertos en hechos
dinámicos.
Ninguna de esas mutaciones participa en la búsqueda ni en las reglas.

## Decisiones de diseño

1. **Negamax en lugar de minimax clásico.** Una sola función en lugar de dos
   simétricas (`maximizar` / `minimizar`). El valor del hijo se niega, y los
   parámetros alpha/beta se pasan negados. Misma semántica, menos código. El
   motor completo son unas 60 líneas.

2. **Descubrimiento automático en lugar de `use_module` hardcodeado.** El
   registry escanea `games/*.pl` y carga cada módulo vía `load_files/2` con
   `imports([])`, lo que evita conflictos entre módulos que exportan los
   mismos nombres. Después valida `name/1`, `description/1` y el contrato; si
   falta algo, avisa y omite el módulo. Añadir un juego es dejar su archivo en
   `games/`, sin tocar dispatch ni el menú.

3. **`read_move_atom/1` separado de `read_integer/1`.** `read_integer/1`
   solo lee un entero (menú y configuración) y no interpreta comandos.
   `read_move_atom/1` interpreta los comandos `?` `!` `-` y se usa solo en
   prompts de movimiento. Los juegos no implementan esos comandos: llaman a
   `input:read_move/1` (o `input:read_move_atom/1`) y reciben un entero (o
   átomo). Sudoku registra además `/solve` y `/check` como comandos extra
   temporales; `read_move_atom/1` los devuelve como átomos y el propio juego
   los interpreta.

4. **Undo vía `throw`/`catch`.** El comando `-` dispara
   `throw(undo_requested)` desde `input` hasta `game_loop`, pasando por
   `human_move` sin que este sepa que existe el undo. La alternativa
   (devolver un átomo `undo`) obligaría a cada juego a distinguir entre
   "entero" y "undo".

5. **Predicados opcionales vía `current_predicate/1`.** `format_move/3`,
   `show_victory/1`, `search_depth/1`, `mode/1`, `initial_state/2` y `hint/2`
   permiten a cada juego personalizar su comportamiento sin tocar el
   framework. `main.pl` detecta en runtime si el juego los define y actúa en
   consecuencia.

6. **Profundidad de búsqueda por juego.** Nim y Tic-tac-toe usan 8; Conecta 4
   y Reversi usan 4. La profundidad base se define en `search_depth/1` y se
   ajusta por nivel de dificultad en el menú (fácil reduce, difícil suma 1).
   En la práctica, Nim tarda alrededor de un segundo en la posición inicial y
   Tic-tac-toe unos décimos; Conecta 4 y Reversi tardan del orden de uno a
   tres segundos por movimiento al inicio.

7. **Move ordering en Conecta 4.** La lista `[4,3,5,2,6,1,7]` prueba primero
   el centro. Eso produce cortes alfa-beta más tempranos y reduce el tiempo
   de búsqueda al inicio de la partida.

8. **Sudoku sin forzar el contrato de dos jugadores.** `mode(single)` le dice
   a `main.pl` que no pregunte por Jugador 2 ni por el turno inicial. El
   adaptador conserva el contrato (`terminal/2`, `apply_move/3`, `show/1`,
   etc.) pero mantiene siempre el turno en `player1`. `initial_state/2` recibe
   la dificultad de forma explícita, sin estado dinámico, y `hint/2` evita que
   `/hint` llame a minimax, que no tiene sentido en un puzzle de un jugador.

9. **CLP(FD) en lugar de búsqueda adversarial para Sudoku.** El tablero se
   modela con 81 variables, `ins 1..9`, `all_distinct/1` por fila, columna y
   caja, y `labeling([ff], Vars)` para resolver. Los niveles fácil y medio
   parten de una cuadrícula completa construida con el patrón base y
   permutaciones aleatorias de dígitos, bandas y pilas; después vacían celdas
   al azar y conservan el cambio solo si el puzzle sigue teniendo solución
   única. El nivel difícil parte de un puzzle conocido de 17 pistas y le aplica
   simetrías de Sudoku (dígitos, bandas, pilas, líneas y transposición), porque
   el vaciado aleatorio casi nunca alcanza el mínimo teórico. El parser de
   movimientos es un DCG que ignora espacios y separadores.

10. **Estilos con nombre y una puerta genérica.** `core/ui.pl` concentra los
    estilos semánticos de los mensajes (`error/1`, `hint/1`, `victory/1`, etc.)
    y expone `styled/3` para las celdas de tablero. La interfaz usa los
    primeros; cada juego elige los atributos concretos de sus piezas. Cambiar
    un estilo de mensaje o desactivar el color es un cambio local.
    `ansi_format/3` ya respeta las terminales sin color y el flag `color_term`.

## Limitaciones conocidas

- Sin profundización iterativa con presupuesto de tiempo. La profundidad es
  fija por nivel de dificultad.
- Sin tabla de transposición. Posiciones repetidas se evalúan varias veces
  (relevante en Reversi, donde distintos órdenes de jugadas pueden llegar
  al mismo estado).
- Conecta 4 a profundidad 4 puede fallar bloqueos de amenazas lejanas
  (efecto horizonte). A profundidad 6+ juega mejor pero tarda bastante más
  por movimiento.
- Los tests verifican el contrato de cada juego, la terminación de partidas
  aleatorias y la ausencia de bloqueos, pero no la optimalidad de la IA.
  No hay tests de propiedades como "la IA nunca pierde desde una posición
  ganadora".
- Generar un Sudoku fácil o medio comprueba la unicidad de la solución con
  CLP(FD), por lo que puede tardar alrededor de un segundo al empezar la
  partida; el nivel difícil usa un puzzle de 17 pistas con simetrías y es
  inmediato.
- Las estadísticas de sesión no persisten entre ejecuciones del programa.

## Tests

    cd app
    swipl -g "load_files('tests.pl'), run_tests, halt" -t halt -q
    bash tests_e2e.sh

`tests_e2e.sh` ejecuta el programa real (`swipl main.pl`) con entradas
simuladas y comprueba el menú, las descripciones, `/hint` y `/undo` en los
cinco juegos, la restauración del prompt tras un comando, comandos
desconocidos, movimientos inválidos, rendición, abandono y estadísticas.

La suite (plunit) cubre:

- Contrato completo de cada juego (`initial_state`, `legal_move`,
  `apply_move`, `terminal`, `evaluate`).
- Casos específicos: victoria horizontal / vertical / diagonal, empate,
  gravedad en Conecta 4, volteo y pass en Reversi, y rechazo de movimientos
  ilegales.
- Registro, metadatos y modo de juego: descubrimiento de `games/*.pl`, lista
  de módulos válidos, nombre y descripción declarados por cada juego,
  validación del contrato, carga idempotente y detección de `mode(single)`
  solo cuando lo declara el módulo del juego.
- Sudoku: solver CLP(FD), tablero resuelto, rechazo de tableros inválidos,
  generación con el número de pistas y solución única de cada dificultad,
  parser DCG (incluido el valor 0 para borrar), hint (incluida la corrección
  de un valor erróneo), terminal y visualización.
- Una prueba de integración por juego con motor (`minimax:best_move/4`
  devuelve un movimiento legal o el esperado en una posición conocida), más
  los valores terminales de victoria, derrota y empate.
- Traza de la IA: `explain/5` elige el mismo movimiento que `best_move/4`,
  clasifica todos los legales, la línea principal es reproducible jugada a
  jugada, cuenta nodos y cortes, y `trace:render/4` formatea la línea y los
  movimientos con `format_move/3`.
- Formato legible de movimientos en los cinco juegos (`format_move/3`).
- Propiedades sobre partidas aleatorias: toda partida termina dentro de un
  límite de jugadas y ningún estado no terminal se queda sin movimientos
  legales.
- Roundtrip de los buffers de `input` (hint, undo, explain, comandos extra) y
  del parser y la ejecución de comandos (`/help` con comandos extra, `/hint`,
  `/explain`, `/undo`, `/resign`, `/exit`).
- Bucle de lectura de movimientos con entrada simulada: un comando no consume
  el turno y el prompt del juego se imprime otra vez.
- Estilos de consola: los predicados de `core/ui.pl` conservan el texto y no
  emiten secuencias ANSI cuando la salida se captura en un átomo.
- Tableros: marcos con caracteres de dibujo, piezas y fichas coloreadas con
  `●` (U+25CF), y detección de conflictos de Sudoku que marca también las
  celdas fijas implicadas.

## Estructura

    app/
    ├── main.pl              punto de entrada
    ├── core/
    │   ├── dispatch.pl      despacho dinámico a módulos
    │   ├── input.pl         lectura, comandos de UI y comandos extra
    │   ├── registry.pl      descubrimiento y validación de juegos
    │   └── ui.pl            estilos semánticos de consola
    ├── search/
    │   └── minimax.pl       negamax + poda alfa-beta
    ├── games/
    │   ├── nim.pl
    │   ├── tictactoe.pl
    │   ├── connect4.pl
    │   ├── reversi.pl
    │   └── sudoku.pl        adaptador al contrato
    ├── puzzles/
    │   └── sudoku.pl        generación, CLP(FD) y DCG
    └── tests.pl             suite plunit
