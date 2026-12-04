extends SceneTree

# Simulação da animação completa das skins Conde e Noturno: as 8 linhas do sheet
# do mundo nas velocidades do jogo + retrato da HUD em loop (6 fps), lado a lado.
# Grava PNGs numerados em OUT_DIR (arg) pra virar vídeo no ffmpeg.
# Rodar: Godot_console --headless --path . -s res://_dev/ferramentas-skin/animacao_skins_morcego.gd -- <OUT_DIR>
const ROOT := "C:/Users/rafam/Desktop/Rpositórios Github - claude/Pessoal/Twilight-Quiver/"
const P := "assets/player/"
const H := "assets/Hud/playerHud/"
const FPS := 30
const S := 6    # escala do mundo
const HS := 3   # escala da HUD
const BG := Color(0.102, 0.063, 0.188)
const FG := Color(0.9, 0.85, 1.0)
const GOLD := Color(1, 0.8, 0.3)
const ROWS := [3, 4, 5, 6, 3, 2, 4, 4]
const HUD_FPS := 6.0

# [linha, nome, fps, repetições, segura no último quadro (s)]
const SEQ := [
	[0, "IDLE", 4.0, 3, 0.0],
	[1, "WALK", 7.0, 4, 0.0],
	[2, "ATACK", 8.0, 3, 0.35],
	[3, "DAMAGE", 10.0, 3, 0.3],
	[4, "ARROW HIT", 8.0, 3, 0.3],
	[5, "INDICADOR", 3.0, 3, 0.0],
	[6, "DEATH", 2.5, 1, 1.2],
	[7, "DASH", 18.0, 5, 0.25],
	[7, "DASH LENTO", 4.0, 2, 0.3],
]

const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101111011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "/": "001001010100100",
	"0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010",
	"8": "111101111101111", "9": "111101111001110",
}


func L(p: String) -> Image:
	var i := Image.load_from_file(ROOT + p)
	i.convert(Image.FORMAT_RGBA8)
	return i


func text(dst: Image, s: String, x: int, y: int, sc: int, col: Color) -> void:
	var cx := x
	for ch in s.to_upper():
		if FONT.has(ch):
			var g: String = FONT[ch]
			for i in 15:
				if g[i] == "1":
					dst.fill_rect(Rect2i(cx + (i % 3) * sc, y + (i / 3) * sc, sc, sc), col)
		cx += 4 * sc


func kit(body: String, n: String) -> Dictionary:
	var d := {"skin": L(P + "skin/" + body + ".png")}
	for s in ["legs", "quiver", "shirt", "cape", "hair"]:
		d[s] = L(P + s + "/" + n + ".png")
	d["bowb"] = L(P + "bow/" + n + "_back.png")
	d["bowf"] = L(P + "bow/" + n + "_front.png")
	return d


func blit(dst: Image, src: Image, sx: int, sy: int) -> void:
	if sy + 32 <= src.get_height() and sx + 32 <= src.get_width():
		dst.blend_rect(src, Rect2i(sx, sy, 32, 32), Vector2i.ZERO)


# Mesma ordem de camadas da folha de revisão (arco de trás, corpo..cabelo, arco da frente no ataque/morte).
func cell(k: Dictionary, row: int, col: int) -> Image:
	var c := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var front: bool = row == 2 or row == 6
	if not front and row < 7:
		blit(c, k["bowb"], col * 32, row * 32)
	for p in ["skin", "legs", "quiver", "shirt", "cape", "hair"]:
		blit(c, k[p], col * 32, row * 32)
	if front and col < 5:
		c.blend_rect(k["bowf"], Rect2i(col * 32, 0 if row == 2 else 32, 32, 32), Vector2i.ZERO)
	c.resize(32 * S, 32 * S, Image.INTERPOLATE_NEAREST)
	return c


# Retrato: moldura de trás (linha 0), cape, head, shirt, hair, moldura da frente (linha 1).
func hud_frames(head: String, n: String) -> Array:
	var border := L(H + "border.png")
	var layers := [L(H + "cape/" + n + ".png"), L(H + "head/" + head + ".png"),
		L(H + "shirt/" + n + ".png"), L(H + "hair/" + n + ".png")]
	var out := []
	for f in 13:
		var im := Image.create(66, 66, false, Image.FORMAT_RGBA8)
		im.fill(BG)
		im.blend_rect(border, Rect2i(f * 66, 0, 66, 66), Vector2i.ZERO)
		for l in layers:
			im.blend_rect(l, Rect2i(f * 66, 0, 66, 66), Vector2i.ZERO)
		im.blend_rect(border, Rect2i(f * 66, 66, 66, 66), Vector2i.ZERO)
		im.resize(66 * HS, 66 * HS, Image.INTERPOLATE_NEAREST)
		out.append(im)
	return out


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else ROOT + "_dev/conceitos-skin/anim_frames"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var skins := [
		["CONDE", kit("Conde", "Conde"), hud_frames("conde", "conde")],
		["NOTURNO", kit("Urban_Noturno", "Noturno"), hud_frames("urban_noturno", "noturno")],
	]
	var colw := 32 * S + 40 + 66 * HS
	var W := 2 * colw + 3 * 40
	var Ht := 60 + 32 * S + 70
	var n := 0
	var t := 0.0
	for step in SEQ:
		var row: int = step[0]
		var fps: float = step[2]
		var nf: int = ROWS[row]
		var dur: float = nf / fps * step[3] + step[4]
		var steps := int(round(dur * FPS))
		for i in steps:
			var local := float(i) / FPS
			var fi := int(local * fps)
			fi = min(fi % nf if local < nf / fps * step[3] else nf - 1, nf - 1)
			var img := Image.create(W, Ht, false, Image.FORMAT_RGBA8)
			img.fill(BG)
			var hf := int(t * HUD_FPS) % 13
			for s in skins.size():
				var x0 := 40 + s * (colw + 40)
				text(img, skins[s][0], x0, 16, 5, GOLD)
				img.blend_rect(cell(skins[s][1], row, fi), Rect2i(0, 0, 32 * S, 32 * S), Vector2i(x0, 60))
				img.blend_rect(skins[s][2][hf], Rect2i(0, 0, 66 * HS, 66 * HS), Vector2i(x0 + 32 * S + 40, 60))
			text(img, "%s  %d/%d" % [step[1], fi + 1, nf], 40, 60 + 32 * S + 24, 5, FG)
			img.save_png(out_dir + "/f%05d.png" % n)
			n += 1
			t += 1.0 / FPS
	print("frames: ", n)
	quit(0)
