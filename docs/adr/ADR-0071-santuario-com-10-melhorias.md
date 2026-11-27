# ADR-0071: Santuário com 10 melhorias

| Campo | Valor |
| --- | --- |
| Status | Aceito |
| Data | 2026-11-27 |
| Tarefa | TASK-086 |
| GDD | 9 |

## Contexto

O Santuário tinha 4 melhorias (61 Ecos) e a meta acabava em 6 a 8 Descidas (`docs/design/REVISAO-ECONOMIA-E-PODER.md`, item 5). O Orlando aprovou 6 melhorias novas, 3 por ala, dentro do teto de +10% de bônus numérico permanente (GDD §9).

## Decisão

Biblioteca: Tomo do Segundo Fôlego (22 Ecos, inicia com a skill), Crônica do Coveiro (26, +1 Brasa a cada fogueira acesa), Almanaque da Sorte (30, +2 SORTE).
Arsenal: Cinto de Poções (14, +1 Poção Turva inicial), Lâmina do Ferreiro (32, +6% FOR), Bolsa do Cobrador (40, +10% de todo ouro ganho; no mínimo +1 por ganho).
Total 10 melhorias e 213 Ecos. Os efeitos são opcionais por desbloqueio: sem eles a Descida é idêntica, então sementes e `RULES_VERSION` (25) não mudam. Constantes em `SanctuaryRules`; efeitos em `RunState`.

## Alternativas

- Subir os Ecos por vitória: descartado, só acelera o fim da meta.
- Bônus acima de 10% ou de HP/DEF de novo: descartado pelo teto.

## Consequências

A meta dura cerca de 3,5 vezes mais. O ouro extra e a SORTE interagem com o ADR-0069 (mais ouro); recalibrar depois do playtest. O Cobrador sobe o ouro de venda de drops? Não: só entra por `_gain_gold` (lutas, baús, eventos).
