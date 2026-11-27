# TASK-084: texturas nas peças do cenário que ainda estavam lisas

| Campo | Valor |
| --- | --- |
| Status | Em verificação (revisão cruzada pendente) |
| Aberta em | 2026-11-27 |
| Fase | 1 |
| GDD | 17, 18 |
| ADRs | ADR-0042 (cânone visual), ADR-0064 |

## Objetivo

Playtest: "o cenário tá ficando bom, mas ainda tem trechos sem textura". Texturizar degraus, tabuleiros de ponte, colunas, grades e entulho.

## Fora do escopo

- Novos assets; telhados longos de ardósia de baixo contraste.

## Critérios de aceite

- [x] Degraus, base de pedra, grades e entulho usam texturas pintadas existentes, sem alterar o terreno.
- [x] Sem novos MultiMesh por peça (mesmo orçamento de primitivas).
- [x] Suíte verde e print do tabuleiro.

## Arquivos afetados

- `game/presentation/scenario/scenario_renderer.gd`

## Testes esperados

- Suíte existente (`test_scenario_*`, `test_map3d`) cobre o orçamento de primitivas.

## Regras que esta tarefa não pode quebrar

- Orçamento de 60 mil primitivas (GDD §18).

## Verificação

Suíte 395/395. Print `docs/tasks/prints/TASK-084-tabuleiro.png` (lavapipe). Não aferi o desempenho em celular.

## Revisão cruzada

Aprovada por revisor cruzado em 2026-11-27 (P0 nenhum; P1 corrigidos).
