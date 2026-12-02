class_name StructureSchedule
extends RefCounted

# Calendário de estruturas da loja: 1 loja sorteada por janela de waves.
# 1ª janela 3–6; depois janelas de 3 waves a cada 4 (10–12, 14–16, 18–20...).
# As lojas antes de wave de boss (6, 13, 20) são excluídas no roll (wave_manager).
const FIRST_WINDOW := Vector2i(3, 6)
const SECOND_WINDOW_START: int = 10
const WINDOW_LENGTH: int = 3
const WINDOW_STEP: int = 4


# Janelas [início, fim] (inclusive) cujo início é <= max_wave.
static func windows_up_to(max_wave: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if FIRST_WINDOW.x <= max_wave:
		out.append(FIRST_WINDOW)
	var start: int = SECOND_WINDOW_START
	while start <= max_wave:
		out.append(Vector2i(start, start + WINDOW_LENGTH - 1))
		start += WINDOW_STEP
	return out


# Sorteia 1 wave por janela (ordem crescente). Feito no começo da run.
# `excluded`: lojas que nunca vendem estrutura (as que abrem antes de uma wave de
# boss) — a janela sorteia entre as waves que sobram.
static func roll(max_wave: int, rng: RandomNumberGenerator, excluded: Array[int] = []) -> Array[int]:
	var out: Array[int] = []
	for w in windows_up_to(max_wave):
		var options: Array[int] = []
		for n in range(w.x, w.y + 1):
			if not excluded.has(n):
				options.append(n)
		if not options.is_empty():
			out.append(options[rng.randi_range(0, options.size() - 1)])
	return out
