# Cogumelo da Capivara — animações (design curto)

## Por quê
O cogumelo da Capivara Joe é sem graça de pegar: hoje sobe 12px e some em 0,22s, quase
invisível. Ele também aparece do nada quando a Capivara dropa e fica parado no chão. Rafa
quer que fique mais bonito e gostoso de pegar.

## Abordagens
- **Animações por código, mantendo a arte** (escolhida): resolve a sensação de pegar sem arriscar o estilo.
- Arte nova (chapéu detalhado, variante de dano própria): fica pra depois, se o desenho ainda incomodar.
- As duas juntas: mais trabalho antes de saber se a animação já resolve.

## Design
Vale pros dois cogumelos (buff e dano), salvo onde indicado. A arte (3 quadros) fica igual.

1. ~~**Nascimento**~~ — removido depois do vídeo: o Rafa preferiu manter o aparecimento seco, porque coincide com a Capivara dropando. (Era: "pop" escala 0 → 1,25 → 1 e
   dá um quique curto (sobe ~6px e volta); a sombra cresce junto. ~0,35s.)
2. **Idle no chão:** balanço leve (respira em escala, ~2%) e, a cada ~1,5–3s, um esporo
   brilhante solta do chapéu e sobe devagar sumindo. Esporo na cor do cogumelo (rosa-claro
   no de buff, lilás no de dano).
3. **Pegar (só o de buff):**
   - squash (achata e estica) antes de sumir, ~0,3s no total, com o sprite voando um pouco pra cima até o player;
   - explosão de esporos/pintas (rosa e creme) em volta;
   - ícone do efeito subindo acima do player: seta pra cima ciano pra velocidade
     (a cura já mostra o "+N" verde que existe hoje); abençoado/L3+ mostra a seta e o "+N";
   - o player pisca rapidamente na cor do efeito (verde cura, ciano velocidade, os dois alternando no abençoado).
4. **Explosão do de dano** (inimigo pisa): mantém a expansão atual + estoura esporos lilás.

## Fora do escopo
Arte nova, mudanças de balance (valores de cura/buff), som.

## Fica a critério de quem implementar
Tempos e quantidades exatas de partículas, contanto que fique legível e não poluído quando
vários cogumelos são pegos em sequência.
