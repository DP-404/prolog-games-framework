# Framework de Juegos con IA (Prolog)

Proyecto final de Programación Declarativa.

Framework extensible de juegos de mesa con IA basada en búsqueda adversarial
(minimax + poda alfa-beta). Juegos implementados: Nim y Tic-tac-toe.

## Objetivos

- Demostrar programación declarativa pura (sin `assert`/`retract` en la lógica).
- Diseñar un contrato de juego que permita añadir juegos sin tocar el motor.
- Implementar un motor genérico de búsqueda con poda alfa-beta.

## Stack

- SWI-Prolog 8.0+

## Ejecución

    swipl main.pl

## Estructura

    core/dispatch.pl     Despacho dinámico juego → módulo
    search/minimax.pl    Motor negamax con poda alfa-beta
    games/nim.pl         Implementación del contrato para Nim
    games/tictactoe.pl   Implementación del contrato para Tic-tac-toe
    main.pl              Menú, bucle de juego, interfaz

## Contrato de juego

Cada juego es un módulo Prolog que implementa:

    initial_state/1      legal_move/2         apply_move/3
    terminal/2           evaluate/2           show/1
    human_move/2         first_player/1       turn/2

Los seis primeros los usa el motor minimax. Los tres últimos los usa la
interfaz (`main.pl`). El motor no conoce ningún juego concreto: solo el
contrato.

## Arquitectura

Tres capas con dependencia unidireccional:

    main.pl              (interfaz)
       │
       ▼
    core/dispatch.pl     (despacho dinámico)
       │
       ▼
    search/minimax.pl    (motor genérico)
       │
       ▼
    games/*.pl           (dominio: reglas de cada juego)

El motor y el dispatch no conocen ningún juego por nombre. Solo conocen el
contrato.

## Conceptos declarativos demostrados

- Hechos y reglas
- Unificación y pattern matching
- Recursión
- `findall` para materializar soluciones del backtracking
- Meta-predicados (`sum_list`, `forall`)
- Meta-programación (`Game:predicate(...)`)
- Módulos Prolog
- If-then-else
- Inmutabilidad: estado pasado por argumento, sin `assert`/`retract`
- Negación por fallo
- Cut solo para determinismo

## Limitaciones conocidas

- Profundidad fija (8). Tictactoe a 8 puede fallar por horizonte.
- Sin profundización iterativa ni gestión de tiempo.
- Sin tests automatizados.