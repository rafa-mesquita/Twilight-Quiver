class_name DayCycleKeys
extends RefCounted

# Estados do "dia" no mapa 1 ao longo da run: fim de tarde (wave 1) → pôr do sol
# (wave 7) → crepúsculo (wave 14+), interpolados por wave. Valores aprovados na
# prévia (docs/superpowers/specs/2026-12-02-crepusculo-e-sombras-design.md).
#   tint  = cor do CanvasModulate (tom do mundo)
#   skew  = inclinação das sombras projetadas (sol mudando de lado)
#   len   = comprimento das sombras (achatamento em y)
#   alpha = força das sombras
#   lamp  = energia das luzes dos postes

const KEYS: Array = [
	{"wave": 1, "tint": Color(1.00, 0.96, 0.92), "skew": -0.55, "len": 0.42, "alpha": 0.34, "lamp": 0.35},
	{"wave": 7, "tint": Color(0.90, 0.76, 0.84), "skew": 0.15, "len": 0.60, "alpha": 0.38, "lamp": 0.85},
	{"wave": 14, "tint": Color(0.64, 0.57, 0.84), "skew": 0.70, "len": 0.85, "alpha": 0.42, "lamp": 1.40},
]


static func state_for_wave(wave: int) -> Dictionary:
	if wave <= int(KEYS[0]["wave"]):
		return _state_of(KEYS[0])
	for i in range(1, KEYS.size()):
		var a: Dictionary = KEYS[i - 1]
		var b: Dictionary = KEYS[i]
		if wave <= int(b["wave"]):
			var t: float = float(wave - int(a["wave"])) / float(int(b["wave"]) - int(a["wave"]))
			return lerp_state(_state_of(a), _state_of(b), t)
	return _state_of(KEYS[KEYS.size() - 1])


static func lerp_state(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {
		"tint": (a["tint"] as Color).lerp(b["tint"], t),
		"skew": lerpf(a["skew"], b["skew"], t),
		"len": lerpf(a["len"], b["len"], t),
		"alpha": lerpf(a["alpha"], b["alpha"], t),
		"lamp": lerpf(a["lamp"], b["lamp"], t),
	}


# Arenas da Duskrose: mundo sem tom, sem sombra projetada, postes como na cena.
static func neutral_state() -> Dictionary:
	return {"tint": Color.WHITE, "skew": 0.0, "len": 0.5, "alpha": 0.0, "lamp": 0.0}


static func _state_of(k: Dictionary) -> Dictionary:
	return {"tint": k["tint"], "skew": k["skew"], "len": k["len"], "alpha": k["alpha"], "lamp": k["lamp"]}
