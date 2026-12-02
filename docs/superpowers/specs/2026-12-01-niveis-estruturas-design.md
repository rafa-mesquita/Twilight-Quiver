# Níveis de estrutura — Design

> 2026-12-01 · continua [2026-12-01-estruturas-novas-design.md](2026-12-01-estruturas-novas-design.md)

## Intenção

Estruturas viram um **investimento que cresce na run**, no mesmo espírito dos upgrades
de pets: comprar de novo uma estrutura que você já tem **melhora a que está no mapa**
(sobe de nível) em vez de colocar outra. O desenho não muda; os números melhoram e o
nível 3 traz uma habilidade extra. Em troca, o **nível 1 é mais fraco** que a estrutura
de hoje, mas elas **aparecem bem mais cedo** na loja — você começa a investir antes.

## Objetivos / não-objetivos

- **Objetivos:** 3 níveis por estrutura (as 6, inclusive a Torre de Flechas); preço
  único por nível pra todas; estruturas na loja bem mais cedo (janela 3–6); teste fácil no dev mode.
- **Não-objetivos:** arte diferente por nível no mundo (o sprite é o mesmo); indicador de
  nível em cima da estrutura no mapa; mais de 1 estrutura do mesmo tipo.
- **Anti-objetivo:** a loja virar só melhoria — sempre que existir estrutura que você
  ainda não tem, pelo menos 1 das 2 vagas oferece uma nova.

## Abordagens consideradas

- **A) Nível mora na própria estrutura (escolhida).** Cada estrutura tem `level` (1–3) e
  uma tabela de números por nível; subir de nível reaplica a tabela na instância que já
  está no mapa. O nível fica salvo em `owned_structures`, então volta certo depois de
  virar escombro ou de ser guardada na wave 14. Pouco código novo, aproveita a base
  `Structure`; cada estrutura controla os próprios números.
- **B) Uma cena por nível** — descartada: triplica cenas e configuração.
- **C) Multiplicador geral por tipo** — descartada: genérico demais (a Barricada precisa
  crescer em vida/atração, não em "dano").

## Números por nível

Nível 2 = a estrutura de hoje. Nível 3 = mais forte + **extra** (em negrito).

| Estrutura | Nível 1 | Nível 2 | Nível 3 |
|---|---|---|---|
| **Torre de Flechas** | só o lado esquerdo atira; 3s; 70% do dano; vida 200 | 2 lados; 3s; 80%; vida 300 | 2 lados; 2,2s; 90%; vida 400; **alcance 180→220** |
| **Obelisco de Raio** | a cada 4s; 14 dano; 1 salto; vida 180 | 3,2s; 20; 2 saltos; vida 250 | 2,4s; 26; **3 saltos**; vida 320 |
| **Barricada de Espinhos** | vida 500; atrai a 120px; espinhos 5/s | 750; 160px; 8/s | 1100; 200px; 12/s; **espinhos deixam lento (−25%, 1s)** |
| **Estandarte de Guerra** | aura 95px; +10% vel. ataque; +8% dano | 120px; +20%; +15% | 145px; +30%; +22%; **+15% vel. de movimento na aura** |
| **Torre Glacial** | a cada 3s; 2 dano; lentidão 30% + chão nevado lento; congela no 4º acerto (1s) | 2,5s; 3; 40%; 3º acerto (1,5s) | 2s; 4; 50%; 3º acerto (2s); **atira em 2 alvos** |
| **Fonte de Cura** | carrega em 10s; cura 25 de uma vez; raio 100px | 8s; 40; 130px | 5s; 80; 150px |

Vida das estruturas que não constam acima: Estandarte 150 / 200 / 260; Glacial 220 / 300 /
380; Fonte 150 / 200 / 260 (call do construtor: mesma proporção dos outros).

## Regras

- **Preço (todas iguais):** nível 1 = **7**, nível 2 = **11**, nível 3 = **25** de ouro.
  Sai a taxa antiga de "+3 por estrutura possuída".
- **Subir de nível:** aplica os números do novo nível na hora e **cura a estrutura por
  completo**. Escombro também pode ser melhorado (sobe de nível e já volta reconstruído).
- **Quando aparecem na loja (definido pelo Rafa):** em **1 loja sorteada por janela**:
  primeira janela waves **3–6**; depois **10–12**, **14–16**, **18–20** e assim por diante
  (janela de 3 waves a cada 4: 10+4k a 12+4k). O sorteio das waves é feito **no começo da
  run** (cada run tem um calendário diferente). A loja antes do boss da wave 14 (wave 13)
  nunca vende estrutura (já fica fora das janelas).
- **Estrutura grátis na wave 7 (definido pelo Rafa):** na loja depois da wave 7 você ganha
  **1 estrutura aleatória de graça** (substitui a "torre grátis"). Call minha: sorteada
  entre as que você **ainda não tem**, entra no **nível 2** (como a torre grátis entrava),
  com colocação normal; se já tiver todas, uma das suas (abaixo do nível 3) sobe 1 nível.
- **As 2 vagas:** sorteiam entre estruturas **não possuídas** (entram no nível 1 e você
  escolhe onde colocar, como hoje) e **possuídas abaixo do nível 3** (melhoria, aplicada
  direto, sem colocação). Enquanto houver estrutura não possuída, **no máximo 1** vaga é
  melhoria. Com todas possuídas, as 2 podem ser melhorias. Nada a oferecer → card
  bloqueado "Você já tem todas".
- **Comprar na loja:** continua 1 estrutura por loja (nova ou melhoria).
- **Cartas:** cada carta de estrutura passa a ter **3 versões** (frames) com **1 a 3
  marquinhas** embaixo, igual às cartas de status; a loja mostra o frame do nível que você
  está comprando. As cartas que o Rafa retocou viram a base dos 3 frames (só muda a
  marquinha).

### Detalhes decididos na revisão (calls minhas, pra o Rafa conferir)

- **Marquinhas das cartas:** feitas por script em cima dos PNGs que o Rafa retocou (os 3
  frames de cada carta = a carta dele + 1, 2 ou 3 marquinhas). O `.aseprite` de cada carta
  ganha os 3 frames também, pra ele retocar se quiser. A cor do título continua a mesma.
- **Carta de melhoria:** mesmo nome + "II"/"III" no título quando couber nos 282px
  (senão só o nome), as marquinhas do nível e o preço. Sem texto de "o que melhora" na
  carta (as cartas de estrutura não têm descrição hoje).
- **Glacial nível 3 (2 alvos):** cada cristal conta o acerto no inimigo que atingiu (a
  contagem já é por inimigo); os dois tiros contam, cada um no seu alvo.
- **Sorteio das vagas:** a mesma estrutura nunca aparece nas 2 vagas; se só sobrar 1 coisa
  pra oferecer, a outra vaga mostra o card bloqueado "Você já tem todas"; o reroll da loja
  sorteia de novo com as mesmas regras.
- **Estandarte nível 3 (+15% movimento):** só pro player, como os outros bônus dele.

## Testes no dev mode (aprovado pelo Rafa)

Uma **seção própria "Estruturas"** no painel de dev, juntando tudo que é de estrutura:
- **"Loja c/ Estruturas"**: abre a loja de teste com as vagas de estrutura liberadas em
  qualquer wave (respeitando o que você já tem: oferece novas e melhorias normalmente).
- Pra cada estrutura: **"Spawn"** e **"+1 nível"** — se não existe, nasce no nível 1 perto
  do player; se existe, sobe um nível (mostra o nível atual no botão, ex: "Obelisco Nv 2").
- **Calendário da run**: texto mostrando em quais waves a loja vai ter estrutura.
- **"Estrutura grátis (wave 7)"**: dispara a entrega da estrutura aleatória pra testar.

## Como foi decidido / o que fica com o construtor

- Decidido pelo Rafa: 3 níveis; modelo dos pets (mesmo desenho, números melhores, extras
  às vezes); preço único 7/11/25; aparecer mais cedo e ser mais fraca no começo; teste
  fácil no dev mode.
- Proposto por mim e aceito (o Rafa só corrigiu o preço): os números da tabela, os
  extras do nível 3, regra de no máximo 1 vaga de melhoria. (O calendário por janelas e
  a estrutura grátis aleatória da wave 7 foram definidos pelo Rafa depois.)
- Fica com o construtor: como guardar a tabela de níveis em cada script; o desenho exato
  das marquinhas (seguir as cartas de status); textos novos (ex: título da carta de
  melhoria pode ganhar "II"/"III" se couber nos 282px) nas 4 línguas.

> **Fonte reformulada (2026-12-02, pedido do Rafa):** em vez de cura contínua em área, ela carrega uma cura (10/8/5s) e, pronta, entrega 25/40/80 de uma vez quando o player (ferido) entra no raio 100/130/150 (o 200/260/300 do pedido era o diâmetro); só então o cooldown recomeça. Só o player é curado (aliados e estruturas não). Vida 150/200/260.
