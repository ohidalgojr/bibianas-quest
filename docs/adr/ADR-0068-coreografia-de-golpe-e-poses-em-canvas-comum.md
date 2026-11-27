# ADR-0068: coreografia do golpe lenta e poses da Bibiana em canvas comum

| Campo | Valor |
| --- | --- |
| Status | Aceito |
| Data | 2026-11-27 |
| Tarefa | TASK-082 |
| GDD | 6, 17 |

## Contexto

Playtest do Orlando: "caminhar está ridículo, e atacar também está ruim, muito rápido e artificial". Causa técnica da caminhada: cada quadro de pose era recortado pelo próprio retângulo de conteúdo, então pés e escala saltavam entre quadros. Causa do ataque: aproximação de 0,44 s, preparação de 0,18 s e bote de 0,08 s, sem pausa de tensão.

## Decisão

1. Todas as poses `bibiana_warrior_*` são geradas por `tools/make_pose_set.py` num canvas comum (440×330), mesma escala (figura de 240 px) e pés ancorados na base central. `ModelRegistry.figure_px` define o tamanho do sprite nesses canvases (`pixel_size = 1 / 240`), então trocar de quadro não move nem escala a figura.
2. Golpe em quatro tempos: caminhada de 0,64 s com ciclo de 4 quadros a 0,12 s, balanço de corpo e poeira a cada dois passos; preparação de 0,30 s; tensão de 0,09 s; bote de 0,13 s com o arco de corte no meio do movimento; recuperação de 0,30 s; recuo em guarda de 0,52 s. O impacto cai a cerca de 1,1 s do comando.
3. `Combat3DStage.hero_ready()` espera a Bibiana voltar à marca; `CombatScreen._play` a chama antes de cada evento, sem animações sobrepostas. Qualquer pose que cancele o golpe zera `_hero_busy`.
4. Nenhuma regra, fórmula ou sorteio muda; `RULES_VERSION` fica em 24.

## Alternativas

- Interpolar quadros intermediários da caminhada: descartado, o problema era o alinhamento, não a quantidade de quadros.
- Encurtar a animação para jogos rápidos: o botão 2x já divide o `time_scale`.

## Consequências

Cada golpe da Bibiana leva cerca de 2 s no 1x (1 s no 2x). Poses novas devem passar por `make_pose_set.py`.
