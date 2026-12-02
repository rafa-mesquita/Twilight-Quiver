# Crepúsculo ao longo da run + sombras projetadas — Design

> 2026-12-02. O visual foi aprovado pelo Rafa a partir das prévias (spike) desta sessão.

## Intenção

Dar ao mapa 1 o clima "Twilight": o dia vai **escurecendo ao longo da run inteira**,
do fim de tarde até o crepúsculo/noite. Os objetos do mapa ganham **sombras projetadas
leves** que giram e esticam conforme o sol baixa. Os postes acendem aos poucos, e dentro
da luz deles as sombras quase somem. É o passo antes do mapa 2.

## Decidido com o Rafa (pelas prévias)

- **Duração do "dia":** a run inteira, não um dia por wave. A wave 1 é fim de tarde e
  a noite chega nas waves mais altas. O mapa nunca volta a clarear do nada.
- **Sombras:** projetadas a partir do próprio sprite (uma cópia preta e translúcida,
  achatada e inclinada a partir do pé). **Todas na mesma direção** (os props
  espelhados são compensados).
- **Luz apaga sombra:** dentro da poça de luz dos postes acesos, a sombra quase
  desaparece. A força desse efeito acompanha o quanto os postes estão acesos.
- **Forte na base, transparente na ponta:** força cheia até ~40% do comprimento,
  depois some até ~40% da força na ponta.

## Momentos-chave (valores da prévia aprovada)

| Momento | Tom do mundo | Inclinação | Comprimento | Força da sombra | Postes |
|---|---|---|---|---|---|
| Wave 1 – fim de tarde | (1.00, 0.96, 0.92) | +0,35 | 0,42 | 0,34 | 0,35 |
| Wave 7 – pôr do sol | (0.90, 0.76, 0.84) | +0,55 | 0,60 | 0,38 | 0,85 |
| Wave 14+ – crepúsculo | (0.64, 0.57, 0.84) | +0,80 | 0,85 | 0,42 | 1,40 |

Entre esses momentos, os valores são interpolados por wave. Da wave 14 em diante, ficam
no crepúsculo.

## Calls do construtor (pra o Rafa conferir jogando)

- **Transição:** no começo de cada wave, os valores vão do estado atual até os da
  wave nova em ~20 s, suave. Durante a loja não muda nada.
- **Arenas da Duskrose (waves 14 e 21):** o tom volta ao normal, porque a arena tem o
  visual próprio, e o mapa 1 fica escondido nelas. Na wave seguinte o crepúsculo volta.
- **Quem ganha sombra projetada:** props do mapa (árvores, casas, postes, poço,
  cercas) e as estruturas compradas. Player, inimigos e aliados continuam só com a
  sombra de contato atual, pra não poluir o combate.
- **Casas:** a sombra é mais curta (×0,6), pra não virar um bloco chapado.
- **Legibilidade:** barras de vida, números de dano e círculos de área não escurecem
  com o tom do mundo.
- **Animação:** a sombra copia o quadro de animação do sprite (árvore balançando,
  estrutura virando escombro).
- **Dev panel:** botões "Dia: tarde / pôr do sol / crepúsculo" pra testar o visual sem
  jogar até a wave 14.

## Não-objetivos

- Sombras de luz pontual (o poste projetar sombra ao contrário). Só o "sol" projeta.
- Mudar o mapa 2 / arenas.
- Janelas acesas nas casas e vagalumes (ideias pra depois).

## Abordagens consideradas

- **A) Sombra = cópia do sprite com shader (escolhida):** fica fiel ao desenho, um
  shader só e barata. Foi o que a prévia mostrou.
- **B) Sombras desenhadas à mão por prop:** dá controle total da arte, mas é trabalho
  de arte pra cada objeto e cada ângulo.
- **C) LightOccluder2D + luz direcional do Godot:** gera sombras "duras" de polígono,
  pouco pixel-art, e o efeito de "forte na base, some na ponta" fica difícil.

> **Ajuste pós-teste (2026-12-02):** a inclinação começou em −0,55 (sol cruzando), mas perto da wave 5 a sombra apontava reto pra cima e sumia atrás do próprio objeto (o Rafa notou nas estruturas). Agora o sol fica sempre do mesmo lado: +0,35 → +0,55 → +0,80, e a sombra só gira um pouco e alonga.
