# Base feminina + skin Maid — design

Data: 2026-12-04 · Pedido do Rafa: uma skin de **maid** (empregada: vestido preto, avental e babados
brancos, tiara de babado, óculos roxo — referência de pixel art que ele mandou). Seria a **primeira skin
feminina** do Twilight Quiver. Ele não sabia como estruturar e pensou numa área própria pras femininas.

## Intenção
Abrir o jogo pra skins femininas de verdade, não só "roupa de mulher no corpo de homem". A Maid é a
primeira, mas o objetivo do Rafa é **criar mais skins femininas** depois — então a estrutura precisa
deixar a próxima barata de fazer.

Duas coisas fazem a skin "ler" como feminina (palavras do Rafa):
- **Retrato do HUD:** o rosto atual tem olho e sobrancelha de traço masculino. É a maior preocupação dele —
  um rosto feminino próprio, e não saber se ele combina com as peças masculinas.
- **No mundo (32×32):** **busto 1 pixel pra frente e barriga 1 pixel pra trás.**

## Metas, não-metas, anti-metas
- **Meta:** base feminina com silhueta e rosto próprios; uma **Feminina padrão liberada desde o começo**;
  a **Maid** como primeira skin feminina travada; estrutura que deixa a próxima feminina ser "só arte".
- **Não-meta:** novas animações ou novo tamanho de sprite (o layout 32×32 de 8 linhas continua igual);
  vários tons de pele femininos nesta leva (fica pra depois); mexer em gameplay.
- **Anti-meta:** pixel de pele "vazando" pra fora de uma camisa, vão entre roupa e corpo, ou rosto feminino
  com traço masculino. Se alguma combinação permitida pela tela ficar quebrada, falhou.

## Abordagens consideradas
- **A — Base feminina separada (escolhida pelo Rafa).** Na tela de skins o jogador escolhe Masculino ou
  Feminino; busto/barriga/rosto moram no **corpo** feminino; peças que dependem do tronco são próprias de
  cada base. Nada quebra; custa desenhar as peças de tronco femininas do zero.
- **B — Formas na roupa, mistura livre.** Corpo igual, busto desenhado no corpete da Maid, rosto feminino
  vira só mais um "Corpo". Mais barato, mas: a barriga 1px pra trás é impossível (camada de cima não apaga
  pixel do corpo), e combinações como rosto feminino + barba ou vestido em rosto masculino ficam abertas.
  Descartada porque não resolve a preocupação do Rafa.
- **C — Tudo separado por base (inclusive cabelo/arco/aljava/capa).** Mais seguro visualmente, mas a base
  feminina nasceria quase vazia. Descartada: arco, aljava, capa e cabelo não tocam no tronco.

## Como funciona — o que o jogador vê

```
[ Masculino | Feminino ]          ← escolhe a base (vale pro mundo e pro retrato)
[ Kits | Corpo | Camisa | Calça | Cabelo | Capa | Aljava | Arco ]
  Kits / Corpo / Camisa / Calça → só os da base escolhida
  Cabelo / Capa / Aljava / Arco → todos (compartilhados entre as bases)
```

- **Peças por base:** `body` (corpo + rosto do retrato), `shirt`, `legs` (e `alfaja`, que também fica no
  tronco). Pra a base masculina, são as peças de hoje, sem mudança.
- **Peças compartilhadas:** `hair`, `cape` (inclui a máscara do retrato), `quiver`, `bow`. A base feminina
  já nasce com todos os cabelos/capas/aljavas/arcos liberados que o jogador tem. **Decidido pelo Rafa.**
  Efeito aceito: cabelos femininos (o comprido, o da Maid com tiara+óculos) também aparecem na base masculina,
  e arco/aljava da Maid podem ser usados por personagens masculinos.
- **Trocar de base** põe corpo/camisa/calça no padrão daquela base; as peças compartilhadas ficam como
  estavam. *(Minha call: lembrar o último corpo/camisa/calça de cada base é um bônus aceitável se sair barato.)*
- **Aba Kits** lista só os kits da base escolhida. Escolher um kit da outra base não acontece (não aparece).
- **Masculino é o padrão** pra saves antigos e contas novas — ninguém muda de base sem querer.
- Peças compartilhadas que "ficam esquisitas" num rosto feminino (barba do Pirata, gola do Conde) **ficam
  permitidas** por enquanto. *(Minha call; dá pra esconder depois com uma lista de exceções se incomodar.)*

## Restrições de arte (valem pra toda peça feminina)
- **Mundo:** mesmo layout de todas as peças (192×256, grid 6×8, linhas Idle/Walk/Attack/…/Death/Dash;
  aljava/arco_back 192×224; arco_front 160×64). O corpo feminino é o `Default` com **busto +1px pra frente
  e barriga −1px pra trás** em todos os quadros; **cabeça, braços, pés e mãos idênticos ao masculino**
  (é isso que deixa cabelo/arco/aljava/capa compartilhados encaixarem).
  ⚠ O sprite é visto **de frente** (os dois olhos aparecem; tronco nas linhas 17–23 do idle), então
  "busto pra frente / barriga pra trás" vira forma no peito + cintura afinando. O primeiro passe gera duas
  variantes (silhueta vs. volume) pro Rafa escolher.
- **Retrato do HUD (858×66, 13 quadros):** o rosto feminino **mantém o contorno da cabeça masculina** —
  só mudam os traços de dentro (olho, cílios, sobrancelha, e o que mais o Rafa quiser acima da linha do
  nariz; as cabeças do retrato terminam no nariz). Assim os cabelos e máscaras compartilhados encaixam.
- Sem contorno escuro uniforme (regra do projeto): só subtons da cor da peça.
- **Primeiro marco de arte = o rosto feminino do retrato**, mostrado ao Rafa antes do resto (é a parte
  que mais preocupa ele). Ver de relance como ele fica com 3–4 cabelos/máscaras masculinos por cima.

## Conteúdo desta leva

### Feminina padrão (liberada desde o começo)
- **Nome do kit:** `Default` dentro da base feminina (mesmo papel do Default masculino).
- **Corpo:** pele do Default + busto/barriga; rosto feminino no retrato.
- **Camisa / Calça:** roupa simples equivalente ao Default masculino, redesenhada no tronco feminino.
- **Cabelo:** um **cabelo comprido** novo, liberado. Como cabelo é compartilhado, ele aparece também na base
  masculina (efeito colateral aceitável — é só uma opção a mais).
- Arco/aljava/capa: os Default de hoje.

### Maid (primeira skin feminina travada)
- **Nome do kit:** `Maid`.
- **Desbloqueio:** **loja de pétalas, 350 pétalas** — mesmo preço da World Cup (decisão do Rafa). Quest
  tipo `shop_petals` com label `PLAYER_QUEST_SHOP_PETALS` / texto igual ao da World Cup; entrada nova no
  catálogo da loja (`loja_petalas.gd`) com descrição própria.
- **Corpo:** o corpo feminino padrão (peça partilhada, mesmo esquema de `Hawk_Destiny`) — a Maid não tem
  tom de pele próprio.
- **Camisa:** corpete preto com **avental branco** e babados na gola/ombros.
- **Calça:** **saia** preta com barra de babado branco + meias escuras; a saia precisa acompanhar a
  caminhada, o tiro, a morte (deitada) e o dash quadro a quadro.
- **Cabelo:** cabelo + **tiara de babado branca** + **óculos roxo**. *(Minha call: o óculos vai no cabelo,
  no mundo e no retrato, porque no mundo o slot capa é a capa de verdade e não tem onde pôr óculos; e no
  retrato a máscara sem peça cai no padrão roxo. Efeito: não dá pra tirar o óculos separado.)*
- **Capa:** nenhuma no mundo. No retrato, sem máscara (precisa garantir que "capa vazia" não puxe a máscara
  padrão roxa por fallback).
- **Arco / aljava:** próprios, preto-e-branco no tema (*minha call — o Rafa não respondeu; se preferir menos
  arte, caem no Default e somem 2 folhas animadas do escopo*).
- **Paleta:** preto `#1a1a22`-ish e cinzas escuros pro vestido, branco/marfim pro avental e babados, roxo do
  óculos da referência. Valores finais no gerador, conferidos com o Rafa.

## Onde mexe (mapa pro builder)
- `skin_loadout.gd` — base no loadout salvo (`[skin] base`, padrão masculino), varredura de peças por base
  pros slots de tronco, Default por base, kits/overrides/quest da Maid, `get_parts_by_skin_name` sabendo a
  base do kit.
- `skin_manager.gd` — nada muda se o corpo feminino continuar 192×256 no mesmo layout.
- `shop_player_face.gd` — rosto/camisa do retrato resolvidos pela base; capa vazia sem fallback roxo.
- `skin_select.gd` (+ cena) — seletor Masculino/Feminino, filtro das abas e dos kits.
- Telas que montam um kit pelo nome: `loja_petalas.gd` (miniatura; hoje completa peça avulsa com o Default
  masculino), `skin_unlock_toast.gd`, `hud.gd` (painel de unlock) — precisam montar a Maid na base certa.
- `translations.csv` (`keys,pt_BR,en,es,fr`): rótulos da base (Masculino/Feminino), nome e descrição da Maid
  na loja.
- Testes headless em `_dev/tests/` (carregar/salvar base, varredura por base, troca de base, Maid travada
  até comprar, saves antigos continuam masculinos) sem corromper o `settings.cfg` do APPDATA.

## Armadilhas já vistas no código
- **Corpo da Feminina padrão não pode travar junto com a Maid.** `_kits_using_shared_part` só isenta peças
  chamadas `Default`; se o corpo feminino tiver outro nome e o kit Maid apontar pra ele via override, o corpo
  ficaria travado até comprar a Maid. O corpo padrão feminino tem que ser sempre livre.
- **"Sem capa" da Maid.** Escolher um kit hoje completa slot vazio com a capa Default, e a UI não oferece
  mais "Nenhum". *(Minha call: a Maid ganha uma peça de capa vazia própria — PNG transparente no mundo e
  `cape/maid.png` transparente no retrato —, o que resolve o mundo e o fallback roxo do retrato juntos.)*
- Leaderboard/backend não recebem o loadout: a base nova não precisa de mudança no servidor.

## O que fica com o builder
- Layout de pastas/nomes das peças femininas (ex.: pasta própria por base vs prefixo no nome) — só precisa
  não colidir `Default` com `Default` e continuar com auto-discovery.
- Como desenhar a primeira versão (gerador em `_dev/ferramentas-skin/` a partir do Default, como nas skins
  do morcego) e o fluxo de retoque do Rafa no `.aseprite`.
- Visual exato do seletor de base, desde que caiba na tela atual de skins.
- Ordem de entrega, com o rosto do retrato primeiro.

## Custo de arte (estimativa)
Mundo: 1 corpo feminino + 4 peças de tronco (camisa/calça da Feminina e da Maid) + 2 cabelos + arco/aljava
da Maid — cada uma com as 8 linhas de animação (~27 quadros úteis; a saia é a mais trabalhosa).
Retrato: 1 rosto feminino + 2 camisas + 2 cabelos (13 quadros cada).

Não sobe versão nem commita sem o Rafa pedir.
