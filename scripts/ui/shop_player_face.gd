class_name ShopPlayerFace
extends Node2D

# Preview animado do personagem na shop, em camadas: head → shirt → cape(máscara)
# → hair (hair sempre na frente). Cada layer escolhe sua textura a partir do
# SkinLoadout. Acessórios desequipados ficam ocultos.
# A máscara mora no dir `cape` e é dirigida pelo slot cape ("Capa e Máscara"),
# então trocar a máscara (não o corpo) atualiza o retrato.
#
# Sheet esperado: 858x66 (13 frames de 66x66), idle loop. Border é 858x132
# (2 rows × 13 cols) — frame 0 da row 0 = back, frame 0 da row 1 = front,
# ambos estáticos.

const _HUD_DIR: String = "res://assets/Hud/playerHud"
const _FRAME_W: int = 66
const _FRAME_H: int = 66
const _FRAME_COUNT: int = 13
const _ANIM_FPS: float = 6.0

# Slot interno do SkinLoadout → subpasta em HUD/playerHud + node filho.
# Ordem do array determina z-order de criação (não usado em runtime — o
# .tscn já fixa a ordem de filhos).
const _LAYERS: Array[Dictionary] = [
	{"slot": &"body",  "dir": "head",  "node": "Head"},
	{"slot": &"shirt", "dir": "shirt", "node": "Shirt"},
	# "Capa e Máscara": o dir `cape` guarda a MÁSCARA da skin (presa ao slot cape,
	# igual ao in-game). Na cena renderiza ENTRE Shirt e Hair → máscara na frente
	# do rosto, abaixo do cabelo. (Ordem aqui é só pra apply_loadout; a cena fixa o
	# z-order real.)
	{"slot": &"cape",  "dir": "cape",  "node": "Cape"},
	{"slot": &"hair",  "dir": "hair",  "node": "Hair"},
]


func _ready() -> void:
	apply_loadout(SkinLoadout.load_loadout())


# Reconstrói a face a partir de um loadout arbitrário. A shop chama no _ready com
# o loadout salvo; a tela Player chama a cada troca de peça com o loadout em edição
# (preview ao vivo de como a skin fica no shop).
func apply_loadout(loadout: Dictionary) -> void:
	var base := SkinLoadout.loadout_base(loadout)
	for layer in _LAYERS:
		var node_name: String = String(layer["node"])
		var sprite: AnimatedSprite2D = get_node_or_null(node_name) as AnimatedSprite2D
		if sprite == null:
			continue
		var part: SkinPart = loadout.get(layer["slot"])
		if not SkinLoadout.part_fits_slot(part, layer["slot"], base):
			part = null
		if part == null and layer["slot"] != &"body":
			sprite.visible = false
			continue
		var tex: Texture2D = _resolve_texture(String(layer["dir"]), part)
		if tex == null:
			sprite.visible = false
			continue
		sprite.visible = true
		sprite.sprite_frames = _build_frames_for(tex)
		sprite.animation = &"idle"
		sprite.play("idle")


func _resolve_texture(dir_name: String, part: SkinPart) -> Texture2D:
	var path := resolve_texture_path(dir_name, part)
	return load(path) as Texture2D if not path.is_empty() else null


static func resolve_texture_path(dir_name: String, part: SkinPart) -> String:
	var base_dir := _HUD_DIR
	if part != null and part.base == SkinLoadout.BASE_F:
		var female_dir := _HUD_DIR + "/fem"
		if dir_name in ["head", "shirt"] or part.display_name not in SkinLoadout.FEMALE_LEGACY_PARTS:
			base_dir = female_dir
	# Tenta <skin_name>.png (lowercase) primeiro; senão default.png.
	if part != null and part.display_name != "":
		var custom_path: String = "%s/%s/%s.png" % [base_dir, dir_name, part.display_name.to_lower()]
		if ResourceLoader.exists(custom_path):
			return custom_path
	var default_path: String = "%s/%s/default.png" % [base_dir, dir_name]
	return default_path if ResourceLoader.exists(default_path) else ""


func _build_frames_for(texture: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"idle")
	frames.set_animation_loop(&"idle", true)
	frames.set_animation_speed(&"idle", _ANIM_FPS)
	for i in _FRAME_COUNT:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * _FRAME_W, 0, _FRAME_W, _FRAME_H)
		frames.add_frame(&"idle", atlas)
	return frames
