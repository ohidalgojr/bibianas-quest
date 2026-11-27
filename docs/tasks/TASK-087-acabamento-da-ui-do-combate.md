# TASK-087: acabamento da UI do combate (barras e ação principal)

| Campo | Valor |
| --- | --- |
| Status | Em verificação (revisão cruzada pendente) |
| Aberta em | 2026-11-27 |
| Fase | 1 |
| GDD | 6, 17 |
| ADRs | ADR-0042 (cânone visual) |

## Objetivo

Playtest: "a UI do combate ainda pode melhorar". Barras dessaturadas no tom do cenário gótico e Atacar destacado como ação principal.

## Fora do escopo

- Histórico de combate, previsões por skill, preview de ameaça (próximas tarefas).

## Critérios de aceite

- [x] Barras de HP e MP em tons escuros, sem verde e azul de interface padrão.
- [x] Atacar com borda dourada; Defender e abas sem destaque.
- [x] Suíte verde e print.

## Arquivos afetados

- `game/presentation/combat/combat_screen.gd`

## Testes esperados

- Suíte existente (`test_combat_screen.gd`, `test_combat_drawers.gd`).

## Regras que esta tarefa não pode quebrar

- A tela não recalcula regra.

## Verificação

Suíte 397/397. Print `docs/tasks/prints/TASK-087-combate.png` (lavapipe).

## Revisão cruzada

Pendente: a UI do combate não passou por revisão própria.
