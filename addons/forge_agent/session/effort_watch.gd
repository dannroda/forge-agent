@tool
extends RefCounted
## El esfuerzo que se cambia por fuera del dock (Remote Control). claude-agent-acp no se entera: Claude
## Code no lo informa en ningún mensaje, y el selector quedaba con el valor de antes. Sí lo escribe en
## su transcript, en cada respuesta (`effort`), así que se lee de ahí cuando el agente responde.
## Solo cambia lo que muestra el selector: pedirle el valor al agente podría pisar otro cambio hecho
## desde el celular mientras tanto.

const SessionModel := preload("session_model.gd")
const OutsideInput := preload("outside_input.gd")
const ModeModels := SessionModel.ModeModels

## Claude Code escribe el transcript un momento después de mandar la respuesta.
const SETTLE_S := 0.5
## «Default»: lo decide Claude Code según el modelo, así que no hay con qué comparar la primera respuesta.
const DEFAULT := "default"

var _model: SessionModel
## () -> String: el transcript de la sesión ("" si no hay).
var _transcript: Callable
var _session: String = ""
## El esfuerzo de la última respuesta leída.
var _seen: String = ""
## El que se eligió por fuera; "" = vale el que informa el agente.
var _outside: String = ""
var _waiting: bool = false


func setup(model: SessionModel, transcript: Callable) -> void:
	_model = model
	_transcript = transcript
	model.config_options_changed.connect(_on_options_changed)
	model.usage_changed.connect(_on_usage_changed)
	model.state_changed.connect(_on_state_changed)


## El agente aceptó `value` para la opción `id`, pedida desde el dock: queda en el modelo y, si es el
## esfuerzo o el modelo, deja de valer lo que se eligió por fuera. `answer`: el resultado del request.
func apply_choice(id: String, value: String, answer: Variant) -> void:
	var option := ModeModels.effort_option(_model.config_options)
	if id == str(option.get("id", "")):
		# Una respuesta que ya estaba en curso trae todavía el de antes: no es un cambio.
		if _seen.is_empty():
			_seen = str(option.get("currentValue", ""))
		_outside = ""
	elif id == str(_model.model_option().get("id", "")):
		_seen = ""  # cada modelo tiene el suyo
		_outside = ""
	if answer is Dictionary and answer.get("configOptions") is Array:
		_model.apply_update({"sessionUpdate": "config_option_update", "configOptions": answer.configOptions})
	else:
		_model.set_config_value(id, value)


## Lee el esfuerzo de la última respuesta y, si cambió por fuera, lo pone en el selector.
func read() -> void:
	_waiting = false
	var option := ModeModels.effort_option(_model.config_options)
	if option.is_empty() or _session != _model.session_id:
		return
	var effort := last_effort(OutsideInput.read_tail(_transcript.call()))
	var before := _seen
	var shown := str(option.get("currentValue", ""))
	if effort.is_empty():
		return
	_seen = effort
	if effort in [shown, before] or (before.is_empty() and shown == DEFAULT) or not ModeModels.offers(option, effort):
		return
	_outside = effort
	_model.set_config_value(str(option.id), effort)


## El `effort` de la última respuesta del agente principal; "" si no está.
static func last_effort(lines: PackedStringArray) -> String:
	for i in range(lines.size() - 1, -1, -1):
		if not lines[i].contains("\"effort\":\""):
			continue  # antes de parsear: hay líneas muy largas
		var data: Variant = JSON.parse_string(lines[i])
		if data is Dictionary and data.get("type") == "assistant" and data.get("isSidechain") != true and data.get("effort") is String:
			return data.effort
	return ""


func _on_usage_changed(_used: int, _size: int) -> void:
	if _waiting or _model.replaying:
		return
	_waiting = true
	(Engine.get_main_loop() as SceneTree).create_timer(SETTLE_S).timeout.connect(read)


func _on_state_changed(state: SessionModel.SessionState) -> void:
	if state == SessionModel.SessionState.DISCONNECTED:
		_session = ""  # al reabrirla, Claude Code vuelve al esfuerzo de su configuración


func _on_options_changed(_options: Array) -> void:
	var option := ModeModels.effort_option(_model.config_options)
	if _session != _model.session_id:
		_session = _model.session_id
		_outside = ""
		# Las respuestas de antes de reabrir la sesión no son un cambio.
		_seen = "" if str(option.get("currentValue", DEFAULT)) == DEFAULT else last_effort(OutsideInput.read_tail(_transcript.call()))
	elif not _outside.is_empty() and not option.is_empty():
		option["currentValue"] = _outside  # el agente manda la lista entera con el valor que él conoce
