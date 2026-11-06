# Framework de Juegos con IA (Prolog)

Proyecto final de Programación Declarativa.

Framework extensible de juegos de mesa con IA basada en búsqueda adversarial
(minimax + poda alfa-beta). Juegos objetivo: Nim y Tic-tac-toe.

## Objetivos

- Demostrar programación declarativa pura (sin `assert`/`retract` en la lógica).
- Diseñar un contrato de juego que permita añadir juegos sin tocar el motor.
- Implementar un motor genérico de búsqueda con poda alfa-beta.
- Interfaz de consola: Jugador 2 configurable como humano o IA, y control de
  quién empieza.

## Stack

- SWI-Prolog 8.0+
- VS Code con extensión `vscode-swi-prolog`

## Ejecución

    swipl main.pl