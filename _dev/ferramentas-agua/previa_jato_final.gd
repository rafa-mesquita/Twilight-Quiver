extends Node2D

# Prévia do jato d'água JÁ no jogo (arrow.tscn real, is_tide, sem trocar nada):
# tiros retos, em ângulos (inclusive pra esquerda), Multi Arrow (3 juntos) e a
# Chuva de Flechas caindo. Rodar com janela + --write-movie:
#   "$G" --path . --screen 1 --audio-driver Dummy --write-movie out.avi --quit-after 780 res://_dev/ferramentas-agua/previa_jato_final.tscn

const ARROW := preload("res://scenes/skills/arrow.tscn")
const BG := preload("res://assets/Hud/maps/duskhollow.png")

var _t := 0.0
var _next := 0.3
var _n := 0
var _ents: Node2D


func _ready() -> void:
	var bg := Sprite2D.new()
	bg.texture = BG
	bg.z_index = -10
	add_child(bg)
	_ents = Node2D.new()
	_ents.y_sort_enabled = true
	add_child(_ents)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.0, 4.0)
	add_child(cam)


func _process(delta: float) -> void:
	_t += delta
	if _t < _next:
		return
	_n += 1
	if _t < 4.5:
		# Retos + ângulos variados a partir do centro-esquerda.
		_next += 0.4
		var angs := [0.0, -0.45, 0.4, PI, PI - 0.5, -PI * 0.5, PI * 0.5, 0.0]
		_shoot(Vector2(-60, 0), Vector2.from_angle(angs[_n % angs.size()]))
	elif _t < 8.0:
		# Multi Arrow: leque de 3.
		_next += 0.6
		for a in [-0.18, 0.0, 0.18]:
			_shoot(Vector2(-200, -40 + 60 * (_n % 2)), Vector2.from_angle(a))
	elif _t < 12.5:
		_next += 0.12
		var a: Node2D = ARROW.instantiate()
		a.is_tide = true
		a.is_rain = true
		a.play_shoot_sound = false
		a.position = Vector2(randf_range(-180, 180), randf_range(-100, 100))
		_ents.add_child(a)


func _shoot(from: Vector2, dir: Vector2) -> void:
	var a: Node2D = ARROW.instantiate()
	a.is_tide = true
	a.speed = 110.0
	a.lifetime = 1.6
	a.position = from
	a.direction = dir
	_ents.add_child(a)
