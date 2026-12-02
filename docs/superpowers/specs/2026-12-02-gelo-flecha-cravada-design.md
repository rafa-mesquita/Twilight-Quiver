# Marca de gelo da flecha de gelo cravada em objetos — design curto

## Por quê
Quando a flecha de gelo (Fica Frio) crava num objeto do mapa, nada acontece no objeto. O
Rafa quer que o ponto de impacto congele: gelo forte no centro, ficando mais transparente
para fora. É feedback visual do elemento, que deixa o mapa reagindo aos tiros.

## Abordagens
- **A — Gelo pintado no desenho do objeto** (escolhida): uma cópia dos sprites do objeto
  com um shader de gelo cuja máscara é radial, centrada no ponto de impacto. Fica só dentro
  do contorno do objeto. É a mesma técnica de cópia de sprites da `ProjectedShadow`.
- B — Mancha redonda na ponta da flecha: mais simples, mas vaza para a grama em volta de postes
  e troncos e parece borrão no chão.

## Design
- **Quando:** uma flecha com `is_ice` crava num objeto (ramo de "superfície sólida" do
  `arrow.gd`, o mesmo que hoje chama `BreakableProp.notify_hit`). Vale para objetos que têm
  sprites próprios: árvores, postes, estruturas, props. Objeto sem sprite (borda invisível)
  não ganha nada.
- **Visual:**
  - azul-gelo claro, quase branco no centro, opaco no ponto de impacto e caindo suave até
    sumir num raio de ~14px (escala do mundo);
  - só pinta pixels do objeto (usa o alfa do sprite);
  - borda levemente "cristalizada" (ruído pixelado) para não parecer um círculo perfeito;
  - ao cravar, 3–5 cristaizinhos brilham no centro e somem.
- **Duração:** igual à flecha cravada (7,5s) e some junto quando a flecha some.
- **Várias flechas:** cada uma tem sua mancha, com no máximo 4 por objeto. A 5ª remove a mais antiga.
- **Acompanha o objeto:** se o sprite anima (copa balançando) ou troca (árvore/poste quebrando),
  o gelo acompanha o quadro/visibilidade. Quando o objeto quebra, as manchas da parte
  que caiu somem com ela.

## Fora do escopo
Flecha cravada em inimigo; outras flechas elementais; som; mudança de gameplay (é só visual).

## Fica a critério de quem implementar
Cor exata, raio e intensidade do ruído, desde que fique legível de dia e de noite e
combine com o pixel art (sem contorno escuro).
