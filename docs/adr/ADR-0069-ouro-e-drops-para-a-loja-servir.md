# ADR-0069: mais ouro e mais drops para a loja servir

| Campo | Valor |
| --- | --- |
| Status | Aceito |
| Data | 2026-11-27 |
| Tarefa | TASK-083 |
| GDD | 10, 15 |

## Contexto

Playtest do Orlando: "o personagem quase não ganha dinheiro e loot, então a loja está inútil". A revisão de economia (`docs/design/REVISAO-ECONOMIA-E-PODER.md`) media 150 a 230 de ouro por Descida de 4 camadas e achava saudável, mas o jogador humano sentiu o contrário: a Descida do cenário 1 tem poucas lutas, a primeira loja aparece com ouro menor que o item mais barato e equipamento só cai em 12% das lutas comuns. A decisão do arquiteto: balancear em favor do jogador antes de criar conteúdo novo.

## Decisão

1. Ouro por inimigo: `round(16 × N × U(0,8; 1,2) × m_tipo)` (antes 10). Os multiplicadores de tipo e o baú (1 a 3 vezes uma batalha comum) não mudam; o baú acompanha o ouro.
2. Chance de equipamento por inimigo: comum 20% (12), mutado 38% (30), elite 45% (35), mini boss 100% (igual).
3. Chance de consumível de cura: comum 40% (30), mutado 52% (45), elite 55% (50), mini boss 65% (igual).
4. Preços, venda a 40%, loja e pesos de raridade não mudam. Poder não muda (o arquiteto aprovou só mostrá-lo).
5. `RULES_VERSION` sobe para 25.

## Alternativas

- Baixar os preços: descartado, o GDD §15 quer economia apertada e o problema é a renda.
- Ouro extra só na 1ª Descida: descartado por agora, mexe menos no meio do jogo mas não resolve as Descidas seguintes.

## Consequências

Um nível 3 comum rende cerca de 48 de ouro (antes 30); a Descida do cenário 1 deve render 250 a 370, o suficiente para um equipamento e poções na 1ª loja útil. Simulador não rodado (CLAUDE.md regra 9): o efeito em dificuldade vem só de mais equipamento; recalibrar depois do playtest. Se o jogador sobrar ouro, subir os preços antes de cortar a renda.
