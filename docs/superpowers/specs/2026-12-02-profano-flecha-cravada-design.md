# Marca do Disparo Profano cravado — design curto

**Pedido (Rafa):** "o profano eu queria que saísse uma fumaça roxa". É a mesma família do gelo e do fogo cravados.

**Decidido com o Rafa:**
- **Fumaça + mancha.**
- **Só em objetos e estruturas**, não em inimigos.

## O que é
Quando o Disparo Profano (`is_curse`) crava num objeto do mapa ou numa estrutura:
- **Mancha roxa de maldição** pintada só no desenho do objeto. O centro é lavanda/roxo forte e a borda violeta escura, sumindo pra fora. Usa o mesmo shader e a mesma máscara do gelo, só com outras cores.
- **Fumaça roxa contínua** subindo do ponto da flecha durante todo o tempo em que ela fica cravada. São fiapos lentos, que ficam translúcidos e somem.
- Tudo some junto com a flecha.

## Regras (iguais ao gelo e ao fogo)
- No máximo 4 marcas por objeto, somando todos os tipos.
- Paredes invisíveis não ganham marca.
- Só visual.
- Prioridade quando a flecha tem mais de um elemento: gelo > fogo > profano.

## Abordagem
`CurseStainMark extends IceFrostMark`:
- Sobrescreve as cores do material por um gancho `_configure_material(mat)`.
- Sobrescreve as partículas com a fumaça contínua em `_spawn_impact_fx`.
- Gancho no `arrow.gd`: `elif is_curse` em `_stick_in_place`.
