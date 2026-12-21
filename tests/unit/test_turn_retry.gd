extends "test_case.gd"
## «Reintentar» de un turno que terminó con error trae su mensaje: el dock lo reenvía en la misma
## sesión en vez de abrir una nueva (se perdía la conversación). El de una sesión que no arrancó no
## trae mensaje y vuelve a arrancar.

const SessionController := preload("res://addons/forge_agent/session/session_controller.gd")
const AgentLog := preload("res://addons/anvil_mcp/common/core/agent_log.gd")


func test_retry_of_a_failed_turn_carries_its_message() -> void:
	var controller := SessionController.new()
	controller.agent_log = AgentLog.new()
	var actions: Array[Dictionary] = controller._error_actions({"text": "seguí", "blocks": [{"type": "text", "text": "ctx"}]})
	assert_eq(str(actions[0].id), SessionController.ACTION_RETRY, "es Reintentar")
	assert_eq(str(actions[0].data.text), "seguí", "con el mensaje del turno")
	assert_eq((actions[0].data.blocks as Array).size(), 1, "y su contexto")
	var start_actions: Array[Dictionary] = controller._error_actions()
	assert_false((start_actions[0].data as Dictionary).has("text"), "sin turno: vuelve a arrancar la sesión")
