# Marca de fogo da flecha cravada — design curto

**Pedido (Rafa):** um efeito de fogo na flecha de fogo cravada num objeto, igual ao que foi feito com a de gelo (`2026-12-02-gelo-flecha-cravada-design.md`).

## O que é
Quando a Flecha de Fogo (`is_fire`) crava num objeto do mapa ou numa estrutura, uma marca de **brasa que esfria** é pintada só no desenho do objeto, no ponto da flecha:

- **Ao cravar:** a marca está laranja-amarela brilhante no centro, vermelha pra fora. Saem 4–6 faíscas laranja.
- **Primeiros ~3s:** a brasa esfria. A borda apaga primeiro e o centro por último: laranja → vermelho → carvão.
  - Enquanto está quente, sobe um fiapo de fumaça cinza.
  - A fumaça para quando a brasa esfria.
- **Depois:** fica só a mancha de queimado, carvão escuro no centro e marrom na borda, até a flecha sumir. A marca some junto com a flecha (mesmo fade).

## Regras (iguais ao gelo)
- Mesmo raio (~14px no mundo), máscara radial com borda quebrada e degraus de pixel art. Sem contorno escuro.
- Vale em todos os objetos e estruturas que o gelo cobre. Paredes invisíveis não ganham marca.
- No máximo **4 marcas por objeto**, contando gelo e fogo juntos. A mais antiga sai primeiro.
- Só visual. Não muda dano nem queimadura (BurnDoT).
- A marca é iluminada como o objeto embaixo (mesmo `light_mask`).

## Abordagens
- **Escolhida: reaproveitar a `IceFrostMark`.** A marca de fogo usa a mesma lógica de copiar os sprites e seguir a flecha. Muda o shader (cores + calor que cai com o tempo) e as partículas (faíscas + fumaça). É pouco código novo, e qualquer objeto que ganha gelo ganha fogo.
- Chamas animadas no objeto: mais chamativo, mas pesa mais e polui o combate. Descartado pelo Rafa.
- Só queimado fixo: discreto demais.

## Para o construtor
- Classe base comum, ou `FireScorchMark` herdando de `IceFrostMark`, com um `attach` próprio.
- Tempo exato do esfriamento e tons finais: ajustar no vídeo de prévia.
- Gancho no `arrow.gd`: `_stick_in_place`, ao lado do gelo, com `elif is_fire`. Se a flecha for gelo e fogo ao mesmo tempo (Roleta/combos), vale o gelo.
