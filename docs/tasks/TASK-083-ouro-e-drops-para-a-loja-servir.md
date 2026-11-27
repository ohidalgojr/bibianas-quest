# TASK-083: ouro e drops para a loja servir

| Campo | Valor |
| --- | --- |
| Status | Em verificação (revisão cruzada pendente) |
| Aberta em | 2026-11-27 |
| Fase | 1 |
| GDD | 10, 15 |
| ADRs | ADR-0069 (`RULES_VERSION` 25) |

## Objetivo

Aumentar o ouro e os drops para que a loja deixe de ser inútil (feedback de playtest).

## Fora do escopo

- Preços, Poder, Santuário, tela da loja, simulador.

## Critérios de aceite

- [x] `GOLD_PER_LEVEL` 16, drops de equipamento 20/38/45 e de consumível 40/52/55 (comum/mutado/elite).
- [x] GDD §10 e §15 atualizados no mesmo commit; `RULES_VERSION` 25.
- [x] Testes de fórmula de ouro atualizados com a seção do GDD.
- [x] Suíte verde.

## Arquivos afetados

- `game/core/run/run_rules.gd`, `game/core/core_version.gd`, `docs/GDD.md`, `docs/adr/ADR-0069-*`, `tests/unit/test_run_rules.gd`

## Testes esperados

- `test_run_rules.gd`: ouro por nível e tipo.

## Regras que esta tarefa não pode quebrar

- Fórmula do GDD só muda com ADR e `RULES_VERSION` incrementado.

## Verificação

Suíte 395/395 (`RULES_VERSION` 25). Testes de distribuição e de ouro atualizados de propósito (ADR-0069). Simulador não rodado (CLAUDE.md regra 9).

## Revisão cruzada

Aprovada por revisor cruzado em 2026-11-27 (P0 nenhum; P1 corrigidos).
