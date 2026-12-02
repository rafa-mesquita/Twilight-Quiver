# Árvores quebráveis — design curto

**Por quê:** o mapa vai abrindo ao longo da partida (menos cobertura atrás de árvore) e fica
coerente com as estruturas, que já quebram. Aprovado pelo Rafa em 2026-12-02.

## O que muda pro jogador
- Todo projétil que bate no tronco conta 1 tiro, de qualquer fonte (player, torre, aliado, inimigo).
- Vida da árvore: 5 tiros, igual pra qualquer tamanho (Rafa, 2026-12-02; começou 40×escala → 6 → 5).
- Cada tiro: tremidinha curta + algumas folhas soltando (cor da copa).
- Ao zerar: copa some numa explosão de folhas, animação de desabar das estruturas (achata/treme/poeira)
  + som de madeira rachando. Fica só o toco até o fim do round — renasce no início do próximo round (Rafa, 2026-12-02).
- Toco: sombra encolhe pro toco, sem fade de transparência; bloqueia tiro/passagem só no tamanho dele
  (ou nada, se o desenho ficar rente ao chão — decisão pela arte).
- Vale nos dois mapas que usam `arvore.tscn` / `arvore_2.tscn` (main e wave14_map).

## Abordagens consideradas
- **Contar impactos no tronco (escolhida):** o `TrunkBody` (layer 2) já para os projéteis que colidem
  com parede: `arrow.gd` (player, torres, arqueiro inimigo), `boomerang.gd`, `insect_projectile.gd`,
  `mage_projectile.gd`. Cada um avisa a árvore no ramo de "bateu em corpo".
- Vida por dano (HP): descartada — o Rafa pediu "X tiros", e dano faria flecha forte derrubar em 3 tiros.
- Area2D de detecção na árvore: descartada — projéteis têm `collision_layer = 0`, a área não os vê.

## Arte
- Os dois tipos têm o mesmo tronco; muda a cor da copa. Um toco por tipo (folhas caídas na cor da copa),
  48×17 no mesmo enquadramento do `Trunk` (offset −24,−11) → troca o frame, escala vem do nó raiz.
- Fonte em `.aseprite` pro Rafa retocar; PNG exportado em `assets/props/`.

## Calls minhas (ajustáveis)
- 40 tiros-base, constante única. Tremida 0.12s ±1px. 3–5 folhas por tiro, 18–24 na quebra.
- Colisão do toco decidida depois da arte aprovada.
