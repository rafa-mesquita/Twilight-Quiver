# Geada animada (área nevada do gelo) — design curto

**Pedido do Rafa (2026-12-03):** a área de slow do gelo L2 "só aparece no chão, não tem animação, é muito repentina". Dar um talento visual, nos quatro lugares que usam a geada.

## Hoje
- `IceSlowArea` (`scripts/skills/ice_slow_area.gd`): 13 tiles 16×16 em losango, alpha 0.6, aparecem prontos; fade do nó inteiro nos últimos 0.5s. Usada pela Flecha de Gelo L2, pelo Mago de Gelo e pela Torre Glacial.
- `FrostwispField` (Brisa Gelada, L3): cópia própria com 23 tiles, alpha 0.55, fade igual.

## Decidido
- Vale pros **quatro** (flecha L2, Mago de Gelo, Torre Glacial, Brisa Gelada).
- **Só visual.** Colisão, slow, dano e duração não mudam; o slow pega desde o primeiro frame como hoje.
- **Nascimento (~0.35s):** a geada se espalha do centro pra fora por anéis (centro → anel → pontas); cada tile cresce de 0 com um clarão branco e assenta no alpha normal. Lufada de cristaizinhos no centro no impacto.
- **Enquanto dura:** brilho frio pulsando leve no conjunto + poucos cintilantes subindo.
- **Fim:** derrete de fora pra dentro (pontas primeiro), encolhendo e sumindo no tempo de fade atual.

## Abordagens
1. **Efeito compartilhado `FrostFloorFx`** (escolhida): um nó visual que as duas áreas criam com seus offsets de tile. Um lugar só pra manter, os quatro ficam iguais.
2. Animar cada script separadamente: duplica código e deixa a Brisa divergir com o tempo.
3. Shader no tile: mais flexível, mas não dá o "espalhar por anéis" sem mexer na textura e é mais difícil de ajustar.

## Calls minhas
- Tempo por anel 0.07s; crescimento 0.18s com leve overshoot (1.15 → 1.0).
- Partículas no mesmo z do chão (−1 absoluto), atrás de inimigos e do player, igual aos tiles.
- Prévia em vídeo antes de fechar.
