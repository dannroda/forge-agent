extends "test_case.gd"
## El esfuerzo cambiado por fuera del dock (Remote Control) se ve en el selector: se lee del transcript,
## no pisa lo que elige el usuario ni se pierde cuando el agente vuelve a mandar sus opciones.

const AgentLog := preload("res://addons/anvil_mcp/common/core/agent_log.gd")
const EffortWatch := preload("res://addons/forge_agent/session/effort_watch.gd")
const SessionController := preload("res://addons/forge_agent/session/session_controller.gd")
const SessionModel := preload("res://addons/forge_agent/session/session_model.gd")

const SESSION := "session-0001"

var _path: String = ""


func _options(effort: String) -> Array:
	return [{"id": "model", "category": "model", "currentValue": "opus", "options": [{"value": "opus"}]},
		{"id": "effort", "category": "thought_level", "currentValue": effort,
			"options": ["default", "medium", "high", "xhigh"].map(func(v: String) -> Dictionary: return {"value": v, "name": v})}]


func _reply(effort: Variant, extra: Dictionary = {}) -> String:
	return JSON.stringify({"type": "assistant", "effort": effort}.merged(extra))


func _write(lines: Array) -> void:
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("\n".join(PackedStringArray(lines)) + "\n")


## Una sesión abierta con `effort` y `lines` ya en el transcript.
func _open(name: String, effort: String, lines: Array = []) -> SessionController:
	_path = ProjectSettings.globalize_path(temp_dir(name).path_join("t.jsonl"))
	_write(lines)
	var controller := SessionController.new()
	controller.setup(SessionModel.new(), AgentLog.new(), "/tmp/project")
	controller.transcript_path_override = _path
	controller.model.apply_session(SESSION, {"configOptions": _options(effort)})
	return controller


func _shown(controller: SessionController) -> String:
	return str(SessionModel.ModeModels.effort_option(controller.model.config_options).currentValue)


func _read(controller: SessionController, lines: Array) -> String:
	_write(lines)
	controller.effort_watch.read()
	return _shown(controller)


func test_last_effort_is_the_main_agents() -> void:
	var lines := PackedStringArray([_reply("high"), _reply("xhigh", {"isSidechain": true}), "{\"type\":\"user\",\"effort\":\"medium\"}", _reply(null), "{roto \"effort\":\"low\""])
	assert_eq(EffortWatch.last_effort(lines), "high")
	assert_eq(EffortWatch.last_effort(PackedStringArray()), "")


func test_change_from_outside_shows_and_stays() -> void:
	var controller := _open("effort_outside", "medium", [_reply("medium")])
	assert_eq(_read(controller, [_reply("medium"), _reply("xhigh")]), "xhigh", "cambió por fuera")
	controller.model.apply_update({"sessionUpdate": "config_option_update", "configOptions": _options("medium")})
	assert_eq(_shown(controller), "xhigh", "el agente manda el valor que él conoce: no lo pisa")
	assert_eq(_read(controller, [_reply("medium")]), "medium", "y vuelve si se vuelve atrás")


func test_first_reply_of_a_new_session() -> void:
	assert_eq(_read(_open("effort_new", "medium"), [_reply("xhigh")]), "xhigh", "cambió antes de la primera respuesta")
	assert_eq(_read(_open("effort_default", "default"), [_reply("high")]), "default", "Default no dice cuál es: no es un cambio")
	assert_eq(_read(_open("effort_unknown", "medium"), [_reply("raro")]), "medium", "uno que el modelo no ofrece no se muestra")


func test_choice_in_the_dock_wins() -> void:
	var controller := _open("effort_chosen", "medium")
	controller.effort_watch.apply_choice("effort", "high", null)
	assert_eq(_read(controller, [_reply("medium")]), "high", "la respuesta en curso trae el de antes")
	assert_eq(_read(controller, [_reply("high")]), "high")
	assert_eq(_read(controller, [_reply("xhigh")]), "xhigh", "un cambio posterior por fuera sí")
	controller.effort_watch.apply_choice("effort", "medium", {"configOptions": _options("medium")})
	assert_eq(_shown(controller), "medium", "elegir en el dock deja sin efecto lo de afuera")


func test_reopened_session_keeps_the_agents_value() -> void:
	var controller := _open("effort_reopened", "medium", [_reply("xhigh")])
	assert_eq(_read(controller, [_reply("xhigh")]), "medium", "lo de antes de reabrir no es un cambio")


func test_usage_update_reads_the_transcript() -> void:
	var controller := _open("effort_usage", "medium", [_reply("medium")])
	_write([_reply("high")])
	controller.model.apply_update({"sessionUpdate": "usage_update", "used": 10, "size": 100})
	await (Engine.get_main_loop() as SceneTree).create_timer(EffortWatch.SETTLE_S + 0.2).timeout
	assert_eq(_shown(controller), "high")
