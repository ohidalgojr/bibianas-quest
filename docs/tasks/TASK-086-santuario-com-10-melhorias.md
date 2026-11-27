# TASK-086: Santuário com 10 melhorias

| Campo | Valor |
| --- | --- |
| Status | Em verificação (revisão cruzada pendente) |
| Aberta em | 2026-11-27 |
| Fase | 1 |
| GDD | 9 |
| ADRs | ADR-0071 (`RULES_VERSION` 25, sem mudança) |

## Objetivo

Tarefa C aprovada: 6 melhorias novas no Santuário, 3 por ala, dentro do teto de +10%.

## Fora do escopo

- Novas alas, Cemitério de Rivais, patentes.

## Critérios de aceite

- [x] 6 melhorias novas com efeito em `RunState`, custos 14 a 40, teto +10%.
- [x] Teste de catálogo (10 itens, custos, teto) e de cada efeito.
- [x] Corrigido o bug do texto de Ecos que colapsava em coluna de letras e escondia as abas.
- [x] Suíte verde e print.

## Arquivos afetados

- `game/core/run/sanctuary_rules.gd`, `game/core/run/run_state.gd`, `game/presentation/run/sanctuary_screen.gd`
- `tests/unit/test_sanctuary.gd`, `docs/adr/ADR-0071-*`

## Testes esperados

- `test_sanctuary.gd`: catálogo e efeitos novos.

## Regras que esta tarefa não pode quebrar

- Teto de +10% de bônus permanente (GDD §9); núcleo sem nós.

## Verificação

Suíte 397/397. Print `docs/tasks/prints/TASK-086-santuario.png` (Biblioteca; Arsenal não conferido em tela). Sem simulador.

## Revisão cruzada

Aprovada por revisor cruzado em 2026-11-27 (P0 nenhum; P1 corrigidos).
