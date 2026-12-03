extends CanvasLayer

# Mostra application/config/version no canto inferior direito da tela. O botão
# "(?)" clicável LOGO À ESQUERDA da versão (que reabre o modal de patch notes) só
# aparece quando `show_help = true` — setado apenas na instância do MAIN MENU. Nas
# outras telas (HUD, loja, leaderboard, settings, skins) fica só a versão.
# O botão e a label são nós reais da cena (ver version_label.tscn) — não criados em
# código — pra renderizarem de forma confiável quando a cena é instanciada dentro de
# outra. O CanvasLayer fica em layer alto (100) pra a versão e o modal ficarem acima de tudo.

const _RELEASE_CLIENT := preload("res://scripts/systems/release_client.gd")
const _RELEASE_NOTES_MODAL: PackedScene = preload("res://scenes/ui/release_notes_modal.tscn")
const _MODAL_NODE_NAME: String = "PatchNotesModalInstance"

# Só o main_menu liga isso (na instância do .tscn). Default false = só a versão.
@export var show_help: bool = false

@onready var _version_label: Label = $Row/Version
@onready var _help_button: Button = $Row/Help

var _busy: bool = false

# Acesso escondido ao dev mode: SECRET_TAPS cliques no número da versão dentro de
# SECRET_WINDOW_MS pedem o código (main_menu abre o modal). Só na instância do
# menu principal (show_help) — nas outras telas os cliques não fazem nada.
signal secret_unlocked_requested
const SECRET_TAPS: int = 5
const SECRET_WINDOW_MS: int = 2000
var _tap_times: Array[int] = []


func _ready() -> void:
	var v: String = str(ProjectSettings.get_setting("application/config/version", ""))
	_version_label.text = v
	_help_button.visible = show_help
	if show_help:
		_help_button.pressed.connect(_on_help_pressed)
		# Só aqui o número recebe clique: nas outras telas (HUD) ele fica IGNORE
		# pra não engolir cliques do jogo no canto da tela.
		_version_label.mouse_filter = Control.MOUSE_FILTER_STOP
		_version_label.gui_input.connect(_on_version_gui_input)


func _on_version_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		register_tap(Time.get_ticks_msec())


# Registra um clique no número da versão. Retorna true (e emite o sinal) quando
# os últimos SECRET_TAPS cliques cabem em SECRET_WINDOW_MS; aí zera a contagem.
func register_tap(now_ms: int) -> bool:
	if not show_help:
		return false
	_tap_times.append(now_ms)
	while _tap_times.size() > SECRET_TAPS:
		_tap_times.pop_front()
	if _tap_times.size() == SECRET_TAPS and now_ms - _tap_times[0] <= SECRET_WINDOW_MS:
		_tap_times.clear()
		secret_unlocked_requested.emit()
		return true
	return false


func _on_help_pressed() -> void:
	if _busy or _modal_open():
		return
	_busy = true
	var client: Node = _RELEASE_CLIENT.new()
	add_child(client)
	client.latest_fetched.connect(_on_latest_fetched)
	client.fetch_latest()


func _on_latest_fetched(release: Dictionary) -> void:
	_busy = false
	var version: String = String(release.get("version", ""))
	var notes: String = String(release.get("notes", ""))
	if version.is_empty() or notes.is_empty():
		return  # fetch falhou — silencioso
	if _modal_open():
		return
	var modal: Control = _RELEASE_NOTES_MODAL.instantiate()
	modal.name = _MODAL_NODE_NAME
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Filho deste CanvasLayer (layer 100) pra ficar acima de tudo.
	add_child(modal)
	modal.show_release(version, notes)


func _modal_open() -> bool:
	return has_node(_MODAL_NODE_NAME)
