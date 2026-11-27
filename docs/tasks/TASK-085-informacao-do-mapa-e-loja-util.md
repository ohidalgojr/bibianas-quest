# TASK-085: Poder previsto no mapa e loja só quando serve

| Campo | Valor |
| --- | --- |
| Status | Em verificação (revisão cruzada pendente) |
| Aberta em | 2026-11-27 |
| Fase | 1 |
| GDD | 9, 15 |
| ADRs | ADR-0070 (`RULES_VERSION` 25, sem mudança) |

## Objetivo

Tarefa A aprovada: informar o Poder e o perigo relativo no mapa e pular a loja inútil.

## Fora do escopo

- Fórmula de Poder; preço dourado nos cartões; perigo contra os atributos do herói.

## Critérios de aceite

- [x] Bolha de luta com `+X Poder` e `mais forte` entre opções; chefe sem `mais forte`.
- [x] Loja pulada quando nada é comprável; "Atualizar" apagado removido.
- [x] Teste de `shop_is_useless`; teste de tela tolera loja pulada.
- [x] Suíte verde e print.

## Arquivos afetados

- `game/presentation/map3d/map3d_screen.gd`, `game/presentation/game_screen.gd`, `game/presentation/run/run_panel_screen.gd`, `game/core/run/run_state.gd`
- `tests/unit/test_run_state.gd`, `tests/unit/test_game_screen.gd`

## Testes esperados

- `test_run_state.gd`: `shop_is_useless` com ouro baixo, alto e drop pendente.

## Regras que esta tarefa não pode quebrar

- Apresentação não recalcula regra (usa `RunRules.power_gain`); núcleo sem nós.

## Verificação

Suíte 396/396. Print `docs/tasks/prints/TASK-085-mapa-poder.png`. Não joguei uma Descida inteira com janela.

## Revisão cruzada

Aprovada por revisor cruzado em 2026-11-27 (P0 nenhum; P1 corrigidos).
