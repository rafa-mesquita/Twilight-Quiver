extends SceneTree

# As rampas seguem as cores do sprite aprovado, da sombra para a luz. O pano
# do capuz e o cabelo ocupam a mesma camada, mas têm paletas independentes.
const U = preload("res://_dev/ferramentas-skin/skin_gen_util.gd")
const WORLD := "res://assets/player/"
const HUD := "res://assets/Hud/playerHud/"
const MATERIALS := {
	"cabelo": [
		["9a8677", "b4a193", "b79c87", "cfb098", "dfc5ae", "e1bea3", "eed0b7", "f2d2ba", "f6ddcb", "fae5cf"],
		["954814", "b45b1e", "bf6326", "d7722e", "de7936", "e88138", "f1863c", "f88b40", "ff8f43", "ffa259"],
		["422621", "54312b", "59362f", "684038", "6e433b", "75483f", "7e4e45", "835249", "89564d", "9b6559"],
	],
	"capuz": [
		["381f3e", "513558", "67436f", "71497b", "7d5288", "8c6395"],
		["a4a2a4", "c1bfc1", "d9d7d9", "e9e9e9", "ededed", "ffffff"],
		["652020", "912929", "a42e2e", "ac3232", "d62323", "e95454"],
	],
	"fita": [["826677"], ["494244"], ["932e32"]],
	"camisa": [
		["03082c", "171b35", "1f2239", "292c44", "2a2d48", "3b415c", "826677"],
		["090909", "1f1f1f", "171717", "242424", "252525", "414141", "a7a0a4"],
		["d7d7d7", "ffffff", "bbbbbb", "dedbdb", "ededed", "ffffff", "ba6063"],
	],
	"calça": [
		["171b35", "292c44", "513558", "826677"],
		["101010", "262626", "454045", "bbbbbb"],
		["a9a2a4", "dedada", "ac3232", "ff9c9c"],
	],
	"capa": [
		["381f3e", "513558", "71497b", "7d5288", "c492cf"],
		["bbbbbb", "d7d7d7", "ededed", "fafafa", "ffffff"],
		["652020", "912929", "d62323", "e95454", "f68080"],
	],
}


func recolor(source: String, destination: String, materials: Array, variant: int) -> bool:
	var image := U.load_img(ProjectSettings.globalize_path(source))
	var colors := {}
	for material in materials:
		var ramps: Array = MATERIALS[material]
		for i in ramps[0].size():
			colors[ramps[0][i]] = ramps[variant][i]
	var missing := U.recolor(image, colors)
	if not missing.is_empty():
		push_error("%s: cores sem correspondência %s" % [source, missing])
		return false
	var path := ProjectSettings.globalize_path(destination)
	return DirAccess.make_dir_recursive_absolute(path.get_base_dir()) == OK and U.save_png(image, path) == OK


func _initialize() -> void:
	var failed := false
	var names := ["Gingerale", "Red_Velvet"]
	for i in names.size():
		var name: String = names[i]
		var lower := name.to_lower()
		for row in [
			[WORLD + "hair/Forest_Archer.png", WORLD + "fem/hair/" + name, ["cabelo", "capuz", "fita"]],
			[WORLD + "cape/Forest_Archer.png", WORLD + "fem/cape/" + name, ["capa"]],
			[WORLD + "fem/shirt/Forest_Archer.png", WORLD + "fem/shirt/" + name, ["camisa"]],
			[WORLD + "fem/legs/Forest_Archer.png", WORLD + "fem/legs/" + name, ["calça"]],
			[HUD + "hair/forest_archer.png", HUD + "fem/hair/" + lower, ["cabelo", "capuz"]],
			[HUD + "cape/default.png", HUD + "fem/cape/" + lower, ["capa"]],
			[HUD + "fem/shirt/forest_archer.png", HUD + "fem/shirt/" + lower, ["camisa"]],
		]:
			if not recolor(row[0], row[1] + ".png", row[2], i + 1):
				failed = true
	quit(int(failed))
