# Framework de Juegos con IA (Prolog)

Framework extensible de juegos de mesa con IA basada en búsqueda adversarial
(negamax + poda alfa-beta). Cuatro juegos incluidos: Nim, Tic-tac-toe,
Conecta 4, Reversi.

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
- Configurar Jugador 2 como humano (PvP), IA (PvE) o IA vs IA (espectador).
- Elegir quién empieza (Jugador 1 o Jugador 2).
- Ajustar la dificultad de la IA (fácil / medio / difícil).

Durante el turno humano, el prompt de movimiento acepta:

- Un número (o una letra, en Reversi) → movimiento.
- `/help` → lista de comandos disponibles.
- `/hint` o `!` → sugerencia del mejor movimiento.
- `/explain` o `?` → ranking de la última decisión de la IA.
- `/undo` o `-` → deshacer el último movimiento.
- `/resign` o `/surrender` → te rindes; cuenta como derrota.
- `/exit` → abandonar la partida actual (no cuenta en estadísticas).

El menú acumula estadísticas de la sesión (victorias J1 / J2 / empates) y las
muestra al volver tras cada partida.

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

Las tres capas funcionales son interfaz, motor y dominio. `dispatch.pl` no
tiene lógica de negocio: es un router que delega cada llamada al módulo del
juego. No cuenta como capa porque no aporta semántica, solo indirección.

El flujo declarativo está en el dominio y el motor: las reglas del juego son
cláusulas, `legal_move/2` genera alternativas por backtracking y `findall/3`
las materializa para que el motor las evalúe. El motor y el dispatch no
conocen ningún juego concreto; solo el contrato y el registro. **Añadir un
juego no modifica el motor, ni el dispatch, ni el menú.**

## Contrato de juego

Cada juego es un módulo Prolog que implementa diez predicados requeridos y,
opcionalmente, tres avanzados.

Requeridos:

    initial_state/1     legal_move/2      apply_move/3
    terminal/2          evaluate/2        show/1
    human_move/2        first_player/1    turn/2
    swap_turn/2

Opcionales (detectados vía current_predicate/1 en main.pl):

    search_depth/1      profundidad de búsqueda por defecto (default: 8)
    format_move/3       representación legible de un movimiento
    show_victory/1      visualización al finalizar la partida

Los requeridos los usan el motor y la interfaz. Los opcionales solo los usa
la interfaz si el juego los define.

## Añadir un juego

1. Crear `app/games/mi_juego.pl` implementando el contrato.
2. Añadir una línea a `app/core/registry.pl`:

       game(mi_juego, 'games/mi_juego.pl', 'Jugar Mi Juego').

Nada más. El motor, el dispatch y el menú se adaptan automáticamente.

## Conceptos declarativos demostrados

| Concepto | Dónde |
|---|---|
| Hechos y reglas | `games/*.pl`, `core/registry.pl` |
| Unificación y pattern matching | `apply_move/3`, `terminal/2` y `turn/2` en cada juego; meta-llamadas en `core/dispatch.pl` |
| Recursión | `minimax:value_ab/6`, `main:game_loop/7`, `reversi:walk_collect/8` |
| `findall/3` para materializar backtracking | `minimax:move_scores/4`, `reversi:all_flips/4` |
| Meta-programación (`Game:predicate(...)`) | `core/dispatch.pl` |
| Módulos Prolog | `core/`, `search/`, `games/` |
| If-then-else (`->`) | `main:play_turn/8`, `terminal/2` en cada juego |
| Cut (`!`) para determinismo y control de bucles | `terminal/2`, `human_move/2`, funciones de presentación |
| Negación por fallo (`\+`) sobre objetivos ground | `terminal/2` en Tic-tac-toe, Conecta 4 y Reversi |
| Inmutabilidad: estado por argumento | Motor y juegos (la UI mantiene buffers aparte) |
| `assert`/`retract` para estado de UI e infraestructura | `core/input.pl` (buffers de `? ! -`), `core/registry.pl` (ruta base) |

El motor de búsqueda (`search/minimax.pl`) no usa `assert`/`retract`: el
estado del juego se pasa íntegramente por argumento. Las mutaciones están
fuera de la lógica de juego: `core/input.pl` mantiene buffers de UI para los
comandos `?`, `!` y `-`, y `core/registry.pl` guarda la ruta base en un hecho
dinámico al cargarse. Ninguna de esas mutaciones participa en la búsqueda ni
en las reglas.

## Decisiones de diseño

1. **Negamax en lugar de minimax clásico.** Una sola función en lugar de dos
   simétricas (`maximizar` / `minimizar`). El valor del hijo se niega, y los
   parámetros alpha/beta se pasan negados. Misma semántica, menos código. El
   motor completo son unas 60 líneas.

2. **Registry declarativo en lugar de `use_module` hardcodeado.** Los juegos
   se cargan dinámicamente en runtime vía `load_files/2` con `imports([])`,
   lo que evita conflictos entre módulos que exportan los mismos nombres.
   Añadir un juego es una línea en el registry, no un cambio en dispatch.

3. **`read_move_atom/1` separado de `read_integer/1`.** `read_integer/1`
   solo lee un entero (menú y configuración) y no interpreta comandos.
   `read_move_atom/1` interpreta los comandos `?` `!` `-` y se usa solo en
   prompts de movimiento. Los juegos no saben que esos comandos existen:
   llaman a `input:read_move/1` (o `input:read_move_atom/1`) y reciben un
   entero (o átomo).

4. **Undo vía `throw`/`catch`.** El comando `-` dispara
   `throw(undo_requested)` desde `input` hasta `game_loop`, pasando por
   `human_move` sin que este sepa que existe el undo. La alternativa
   (devolver un átomo `undo`) obligaría a los 4 juegos a distinguir entre
   "entero" y "undo".

5. **Predicados opcionales vía `current_predicate/1`.** `format_move/3`,
   `show_victory/1` y `search_depth/1` permiten a cada juego personalizar
   su comportamiento sin tocar el framework. `main.pl` detecta en runtime
   si el juego los define y actúa en consecuencia.

6. **Profundidad de búsqueda por juego.** Nim y Tic-tac-toe usan 8; Conecta 4
   y Reversi usan 4. La profundidad base se define en `search_depth/1` y se
   ajusta por nivel de dificultad en el menú (fácil reduce, difícil suma 1).
   En la práctica, Nim tarda alrededor de un segundo en la posición inicial y
   Tic-tac-toe unos décimos; Conecta 4 y Reversi tardan del orden de uno a
   tres segundos por movimiento al inicio.

7. **Move ordering en Conecta 4.** La lista `[4,3,5,2,6,1,7]` prueba primero
   el centro. Eso produce cortes alfa-beta más tempranos y reduce el tiempo
   de búsqueda al inicio de la partida.

## Limitaciones conocidas

- Sin profundización iterativa con presupuesto de tiempo. La profundidad es
  fija por nivel de dificultad.
- Sin tabla de transposición. Posiciones repetidas se evalúan varias veces
  (relevante en Reversi, donde distintos órdenes de jugadas pueden llegar
  al mismo estado).
- Conecta 4 a profundidad 4 puede fallar bloqueos de amenazas lejanas
  (efecto horizonte). A profundidad 6+ juega mejor pero tarda bastante más
  por movimiento.
- Los tests verifican el contrato de cada juego, no la optimalidad de la IA.
  No hay tests de propiedades como "la IA nunca pierde desde una posición
  ganadora".
- Las estadísticas de sesión no persisten entre ejecuciones del programa.

## Tests

    cd app
    swipl -g "load_files('tests.pl'), run_tests, halt" -t halt -q

La suite (plunit) cubre:

- Contrato completo de cada juego (`initial_state`, `legal_move`,
  `apply_move`, `terminal`, `evaluate`).
- Casos específicos: victoria horizontal / vertical / diagonal, empate,
  gravedad en Conecta 4, volteo en Reversi.
- Una prueba de integración por juego (`minimax:best_move/4` devuelve un
  movimiento legal o el esperado en una posición conocida).
- Roundtrip de los buffers de `input` (hint, undo, explain) y del parser de
  comandos (`/help`, `/hint`, `/explain`, `/undo`, `/resign`, `/exit`).

## Estructura

    app/
    ├── main.pl              punto de entrada
    ├── core/
    │   ├── dispatch.pl      despacho dinámico a módulos
    │   ├── input.pl         lectura y comandos de UI (? ! -)
    │   └── registry.pl      registro declarativo de juegos
    ├── search/
    │   └── minimax.pl       negamax + poda alfa-beta
    ├── games/
    │   ├── nim.pl
    │   ├── tictactoe.pl
    │   ├── connect4.pl
    │   └── reversi.pl
    └── tests.pl             suite plunit
