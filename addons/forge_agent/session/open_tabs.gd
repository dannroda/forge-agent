@tool
extends Node
## Las pestañas abiertas, guardadas mientras el editor corre: si se cae (o se cierra sin pasar por
## _exit_tree), al volver a abrirlo `offer` pregunta si reabrirlas. Al cerrarse bien el archivo se
## borra. Va al lado de RestartResume (.godot/agent_supervisor/), que cubre los reinicios planeados.

const I18n := preload("res://addons/anvil_mcp/common/core/i18n.gd")

const FILE := "open_tabs.json"
const SAVE_INTERVAL_S := 3.0

var _dir: String
## () -> Array: las pestañas como RestartResume.tab_entry (AgentPlugin.restart_tabs).
var _tabs_of: Callable
## Las de la vez anterior, si no se cerró bien ([] si sí).
var _left: Array = []
var _saved_text := ""


func _init(dir: String, tabs_of: Callable) -> void:
	_dir = dir
	_tabs_of = tabs_of
	_left = left_over(dir)


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = SAVE_INTERVAL_S
	timer.autostart = true
	timer.timeout.connect(save)
	add_child(timer)


func _exit_tree() -> void:
	_remove()


func _remove() -> void:
	if FileAccess.file_exists(_dir.path_join(FILE)):
		DirAccess.remove_absolute(_dir.path_join(FILE))


## Escribe las pestañas si cambiaron; sin pestañas con sesión, borra el archivo.
func save() -> void:
	var tabs: Array = _tabs_of.call()
	var text := JSON.stringify(tabs) if not tabs.is_empty() else ""
	if text == _saved_text:
		return
	_saved_text = text
	if text.is_empty():
		_remove()
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	var file := FileAccess.open(_dir.path_join(FILE), FileAccess.WRITE)
	if file:
		file.store_string(text)


## Las pestañas que quedaron de un cierre que no pasó por _exit_tree ([] si no hay o está roto).
static func left_over(dir: String) -> Array:
	var path := dir.path_join(FILE)
	if not FileAccess.file_exists(path):
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Array else []


## Con pestañas de un cierre inesperado, pregunta si reabrirlas: sí → `reopen({"tabs": …}, [])`
## (AgentPlugin._reopen_tabs); no → `otherwise`. Sin ellas, `otherwise` enseguida.
func offer(reopen: Callable, otherwise: Callable) -> void:
	if _left.is_empty():
		otherwise.call()
		return
	var dialog := ConfirmationDialog.new()
	dialog.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	dialog.title = I18n.t("Reopen the agent tabs")
	dialog.dialog_text = question(_left)
	dialog.ok_button_text = I18n.t("Reopen")
	dialog.cancel_button_text = I18n.t("Not now")
	var tabs := _left
	dialog.confirmed.connect(func() -> void: reopen.call({"tabs": tabs}, PackedStringArray()))
	dialog.canceled.connect(otherwise)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()
	_left = []


## El texto de la pregunta: cuántas pestañas y sus nombres, los que tienen uno propio.
static func question(tabs: Array) -> String:
	var names := PackedStringArray()
	for tab: Variant in tabs:
		if tab is Dictionary and not str(tab.get("label", "")).is_empty():
			names.append("«%s»" % tab.label)
	var text := I18n.t("The editor closed unexpectedly with %d agent tabs open. Reopen them with their sessions?") % tabs.size()
	return text if names.is_empty() else "%s\n\n%s" % [text, ", ".join(names)]
