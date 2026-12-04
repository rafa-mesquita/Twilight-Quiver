extends SceneTree

# Gera a skin NOTURNO por recolor por ramp (cinza-azulado escuro), a partir de:
# hair ← Hawk, cape ← Urban, shirt ← Hawk, legs ← Hawk, aljava/arco ← Sputnik_Warrior.
# O corpo é assets/player/skin/Urban_Noturno.png (strip_body_dupes contra ele).
# Rodar: Godot_console --headless --path . -s _dev/ferramentas-skin/gerar_skin_noturno.gd
# Falha (exit 1) se sobrar cor sem mapeamento.
const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
const NAME := "Noturno"
const P := "assets/player/"
const H := "assets/Hud/playerHud/"

const RAMP_HAIR := ["c8d0e0", "e4e8f0"]
const RAMP_CAPE := ["11152a", "1e2644", "34406a", "5e6c96"]
const RAMP_SHIRT := ["1a2038", "2c3656", "44507a", "5e6c96"]
const RAMP_LEGS := ["11152a", "1a2038", "2c3656"]
const RAMP_QUIVER := ["1a2038", "2c3656", "7d8aa6"]
const RAMP_BOW := ["3a4258", "7d8aa6", "c8d0e0"]

var errors := 0


# Recolore src por ramp e grava em dst; body != null → strip_body_dupes (slots do mundo).
func gen(src: String, dst: String, ramp: Array, body: Image) -> void:
	var im := U.load_img(src)
	var m := U.ramp_map(im, PackedStringArray(ramp))
	var unmapped := U.recolor(im, m)
	if not unmapped.is_empty():
		errors += 1
		print("  ERRO ", src, " cores nao mapeadas: ", unmapped)
	if body != null:
		U.strip_body_dupes(im, body)
	if U.save_png(im, dst) != OK:
		errors += 1


func _init() -> void:
	print("== HUD ==")
	gen(H + "hair/hawk.png", H + "hair/noturno.png", RAMP_HAIR, null)
	gen(H + "cape/urban.png", H + "cape/noturno.png", RAMP_CAPE, null)
	gen(H + "shirt/hawk.png", H + "shirt/noturno.png", RAMP_SHIRT, null)
	print("== mundo ==")
	var body := U.load_img(P + "skin/Urban_Noturno.png")
	gen(P + "hair/Hawk.png", P + "hair/" + NAME + ".png", RAMP_HAIR, body)
	gen(P + "cape/Urban.png", P + "cape/" + NAME + ".png", RAMP_CAPE, body)
	gen(P + "shirt/Hawk.png", P + "shirt/" + NAME + ".png", RAMP_SHIRT, body)
	gen(P + "legs/Hawk.png", P + "legs/" + NAME + ".png", RAMP_LEGS, body)
	gen(P + "quiver/Sputnik_Warrior.png", P + "quiver/" + NAME + ".png", RAMP_QUIVER, body)
	for side in ["back", "front"]:
		gen(P + "bow/Sputnik_Warrior_" + side + ".png", P + "bow/" + NAME + "_" + side + ".png", RAMP_BOW, null)
	print("erros: ", errors)
	quit(1 if errors > 0 else 0)
