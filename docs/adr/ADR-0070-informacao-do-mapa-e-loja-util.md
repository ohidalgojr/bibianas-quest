# ADR-0070: Poder previsto no mapa e loja só quando serve

| Campo | Valor |
| --- | --- |
| Status | Aceito |
| Data | 2026-11-27 |
| Tarefa | TASK-085 |
| GDD | 9, 15 |

## Contexto

`docs/design/REVISAO-ECONOMIA-E-PODER.md` (itens 2 e 3), aprovada pelo Orlando: o jogador não vê o que a luta dá nem o quanto uma opção é mais perigosa, e a loja abre sem nada que ele possa comprar.

## Decisão

1. A bolha de cada luta no mapa mostra `+X Poder`, lido de `RunRules.power_gain` (só leitura, a fórmula do GDD §9 não muda), e `mais forte` quando o nível é maior que o da luta mais fraca entre as opções da camada (só com duas ou mais lutas). O ouro genérico "ouro" some.
2. `RunState.shop_is_useless()`: depois da recompensa, a loja não abre se não há drop pendente, a skill não é comprável e o ouro é menor que o preço de qualquer item que ela poderia vender. A tela chama `leave_shop()` direto; nenhum sorteio é tocado.
3. O botão "Atualizar" só aparece quando dá para pagar. Os cartões em 2 colunas com ícone já existiam.
4. Nenhuma regra muda; `RULES_VERSION` fica em 25.

## Alternativas

- Pular a loja dentro de `_open_shop`: descartado, a tela de recompensa depende da fase `SHOP`.
- Perigo por comparação de atributos com o inimigo: descartado por ora; exige estimar o dano real.

## Consequências

Menos telas inúteis na 1ª Descida. O "mais forte" é relativo às opções, não ao herói: não avisa que todas as opções são fortes demais.
