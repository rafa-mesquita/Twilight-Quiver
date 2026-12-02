extends SceneTree

# Toda estrutura da loja toca um som ao virar escombro (antes só a barricada tinha).

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	for e in StructureCatalog.ENTRIES:
		var s: Node = load(String(e["scene"])).instantiate()
		check(s.destroy_sound != null, "%s tem som de destruicao" % e["id"])
		s.free()
	quit(1 if failures > 0 else 0)
