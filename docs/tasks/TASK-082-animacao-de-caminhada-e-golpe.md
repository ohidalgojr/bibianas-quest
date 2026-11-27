# TASK-082: animação de caminhada e golpe da Bibiana

| Campo | Valor |
| --- | --- |
| Status | Em verificação (revisão cruzada pendente) |
| Aberta em | 2026-11-27 |
| Fase | 1 |
| GDD | 6, 17 |
| ADRs | ADR-0068 (`RULES_VERSION` 24, sem mudança) |

## Objetivo

Corrigir o feedback de playtest "caminhar ridículo, atacar rápido e artificial": poses alinhadas num canvas comum, coreografia de golpe mais lenta e legível, sem sobreposição de animações.

## Fora do escopo

- Animação dos inimigos, texturas do cenário, economia, UI de combate.

## Critérios de aceite

- [x] Quadros da caminhada sem salto de pés ou escala (`make_pose_set.py`, canvas comum).
- [x] Golpe em 4 tempos com impacto a cerca de 1,1 s, tensão visível e recuo em guarda.
- [x] `hero_ready()` evita animações sobrepostas.
- [x] Suíte verde e tira de quadros em `docs/tasks/prints/`.

## Arquivos afetados

- `tools/make_pose_set.py`, `assets/bibiana/sprites/bibiana_warrior_*.png`
- `game/presentation/stage/model_registry.gd`, `game/presentation/combat3d/combat3d_stage.gd`, `game/presentation/combat/combat_screen.gd`, `game/presentation/camp3d/scene3d_backdrop.gd`

## Testes esperados

- `tests/unit/test_combat3d.gd` (existente): constantes, passada, retorno à base.

## Regras que esta tarefa não pode quebrar

- A apresentação não sorteia nem recalcula regra.

## Verificação

Suíte 395/395 (RULES_VERSION 24 neste commit). Tira `docs/tasks/prints/TASK-082-golpe.png` (10 quadros, 120 ms a 2,1 s) mostra a figura estável durante a caminhada. Capturado com lavapipe, então os tempos do print são aproximados; não foi sentido em aparelho real.

## Revisão cruzada

Aprovada com ressalvas por revisor de game feel. Corrigido: alcance 1,5 e bote mais curto (menos sobreposição herói/inimigo), corte no fim do bote, recuo interrompido em vitória/derrota, constante morta removida. **Sobra (P1/P2):** pose de espada baixa de follow-through (pede quadro novo), golpes seguidos sem encadeamento, troca de velocidade no meio do golpe, impacto do ataque do inimigo antes da investida.
