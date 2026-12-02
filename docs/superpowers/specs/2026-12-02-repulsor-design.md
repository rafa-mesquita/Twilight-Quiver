# Repulsor — skill de empurrar (par do Gráviton)

## Por quê
Ideia do Rafa: uma skill da mesma família do Gráviton, mas que **empurra** os inimigos
em vez de puxar. Usa a mesma escada de níveis: nos primeiros níveis dispara com menos
ataques e, nos mais altos, passa a dar dano.
O Gráviton junta os inimigos e combina com dano em área. O Repulsor **abre espaço**:
é a escolha de quem quer manter os inimigos longe enquanto atira.

## Decisões do Rafa
- **Direção do empurrão: pra longe do player** (escolha B). Os inimigos atingidos recuam
  juntos, continuam na frente dele, agrupados e na linha de tiro. Não espalha pros lados.

## Comportamento
- Contador igual ao do Gráviton: a cada X ataques, a salva inteira sai "repulsora"
  (todas as flechas da salva compartilham o flag, inclusive as do Tilisko).
- Quando uma flecha repulsora acerta (inimigo ou objeto), sai uma onda no ponto do impacto.
  Todo inimigo no raio é empurrado na direção **player → inimigo**.
- Empurrão via `apply_knockback(dir, força)` que os inimigos já têm.
  Distância percorrida ≈ força² / 800 (desaceleração padrão de 400).
- **Chefes e Cubo de Pedra:** já ignoram empurrão (`apply_knockback` vazio) e só levam o dano.
  O grupo `cc_immune` também não é empurrado.
- **Aliados tanques:** inimigo cujo alvo atual (`current_target`) é um `tank_ally`
  (Claudio, Verde) **não é empurrado**. Só leva o dano. Assim o tanque não perde a atenção dos inimigos.
- **Salva com várias flechas:** o empurrão não soma (cada acerto troca a velocidade).
  O dano tem trava por inimigo de 1.5s, no mesmo molde da trava do Gráviton.
- O dano escala com o stat Dano (`_apply_dmg_pct_to_dps`), pode dar crítico como o Gráviton
  e aparece no painel de dano (TAB) como fonte própria.

## Níveis

| Nível | Dispara | Raio | Força (≈ distância) | Dano |
|---|---|---|---|---|
| L1 | a cada 3 ataques | 45px | 190 (≈45px) | — |
| L2 | a cada 2 ataques | 45px | 240 (≈70px) | — |
| L3 | a cada 2 ataques | 60px | 240 (≈70px) | 10 |
| L4 | a cada 2 ataques | 60px | 270 (≈90px) | 20 |

💎 **Diamante:** o dano começa já no L2 (10) e o L4 ganha +25% (20 → 25).

## Exclusão
Repulsor e Gráviton são **exclusivos** (um anula o outro, e os dois usam a mesma
regra de "a cada X ataques"). Grupo novo `["graviton", "repulsor"]` em
`wave_shop.EXCLUSIVE_PAIRS` **e** em `wave_manager._UPGRADE_MUTEX_GROUPS`.

## Visual e som
- Onda que **expande** do ponto do impacto pra fora (o inverso dos anéis do Gráviton, que convergem),
  no mesmo cinza claro do Gráviton pra parecerem irmãos. Um flash curto no inimigo empurrado.
- Som: um "tum" grave curto. Na falta de arte e som próprios, usar os do Gráviton como provisórios.
- Arte do card: provisória com a do Gráviton até o Rafa desenhar.

## Textos (4 idiomas)
- `SHOP_UPG_REPULSOR`: Repulsor / Repulsor / Repulsor / Répulseur
- `SHOP_REPULSOR_DESC_1..4`, seguindo a tabela de níveis
- `SHOP_DIAMANTE_DESC_REPULSOR`, `DMG_PANEL_REPULSOR`

## Integração (checklist de upgrade novo)
Loja (`UPGRADE_POOL`, descrições, cor e card iguais aos do Gráviton, que não tem categoria) +
`FREE_UPGRADE_POOL` + `FREE_REWARD_CARD_PATHS` + `get_upgrade_count` + `apply_upgrade` +
chip no HUD (`UPGRADE_DISPLAY_ORDER`) + `_BUILD_UPGRADE_IDS` + painel de dev (botão no ArcoContent) +
`damage_panel.SOURCE_LABELS` + `_augment_title_for` + versão diamante + `reset` do contador
no mesmo lugar do `reset_graviton_counter`.

## Abordagens
- **Escolhida (B):** empurrão pra longe do player, a partir do ponto de impacto.
  Mantém o grupo junto e na frente, compra espaço e fica bem diferente do Gráviton.
- Descartada (A): empurrão em todas as direções a partir do impacto (o espelho exato do Gráviton).
  Espalha os inimigos pros lados, tira eles da linha de tiro, da Multi Arrow e das áreas
  (fogo, Totem, Maré) e arranca inimigos de cima dos tanques.
- Descartada (C): onda centrada no player a cada X ataques. Só limpa quem está colado
  e deixa de ser uma skill de flecha.

## Escolhas minhas (o Rafa pode corrigir)
- O nome **Repulsor** (alternativa: Antigráviton).
- Todos os números da tabela e a trava de 1.5s.
- A direção é calculada de player → inimigo, e não pela direção da flecha.
  Assim funciona igual para Ricochete, Espectral e Tilisko, cujas flechas não saem do player.
- A exceção dos tanques vale só para `tank_ally`. Estruturas e a Barricada de Espinhos não entram.
- Implementação: um `repulsor_wave.gd` (nó de uma vez só, no molde do `stone_aoe.gd`)
  disparado em `arrow.gd` ao lado do `_spawn_graviton_pulse`.

## Fica pro builder
Timing e alcance exatos da onda visual, o SFX e a mira da onda quando a flecha bate num objeto.
