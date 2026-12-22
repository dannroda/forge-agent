extends "test_case.gd"
## Antigravity con otro MCP `godot` en su configuración: el nuestro va como `forge_godot`, y el resto
## del harness lo sigue viendo como `godot`.

const GodotMcpAlias := preload("res://addons/forge_agent/session/godot_mcp_alias.gd")
const ClaudeExtensions := preload("res://addons/forge_agent/extensions/claude_extensions.gd")
const PermissionPolicy := preload("res://addons/forge_agent/session/permission_policy.gd")
const SessionController := preload("res://addons/forge_agent/session/session_controller.gd")
const SessionModel := preload("res://addons/forge_agent/session/session_model.gd")
const AgentLog := preload("res://addons/anvil_mcp/common/core/agent_log.gd")

const SERVERS: Array = [{"name": "godot", "command": "x"}, {"name": "scompass", "command": "y"}]


func _call(server: String) -> Dictionary:
	return {"toolCallId": server, "name": "call_mcp_tool", "kind": "execute", "title": "MCP Tool run", "rawInput": {"ServerName": server, "ToolName": "run", "Arguments": {}}}


func test_only_antigravity_with_a_collision() -> void:
	var alias := GodotMcpAlias.new()
	assert_eq(alias.outgoing(ClaudeExtensions.AGENT_CLAUDE, SERVERS, "user"), SERVERS, "Claude Code no cambia")
	assert_eq(alias.outgoing(ClaudeExtensions.AGENT_ANTIGRAVITY, SERVERS, ""), SERVERS, "sin otro godot no cambia")
	var params := {"toolCall": _call("godot")}
	assert_eq(alias.incoming(params, "toolCall"), params, "inactivo: godot es el nuestro")
	var sent := alias.outgoing(ClaudeExtensions.AGENT_ANTIGRAVITY, SERVERS, "user")
	assert_eq(sent.map(func(entry: Dictionary) -> String: return entry.name), ["forge_godot", "scompass"], "solo se renombra el nuestro")
	assert_eq(SERVERS[0].name, "godot", "sin tocar la entrada original")


func test_incoming_names() -> void:
	var alias := GodotMcpAlias.new()
	alias.active = true
	var ours: Dictionary = alias.incoming({"toolCall": _call("forge_godot")}, "toolCall").toolCall
	assert_true(PermissionPolicy.is_godot_mcp_tool(ours), "forge_godot es el del addon")
	var outside: Dictionary = alias.incoming({"toolCall": _call("godot")}, "toolCall").toolCall
	assert_false(PermissionPolicy.is_godot_mcp_tool(outside), "el de la configuración no")
	assert_true(PermissionPolicy.is_colliding_godot_mcp_server(PermissionPolicy.mcp_server_of(outside)), "y se rechaza")
	var meta: Dictionary = alias.incoming({"update": {"_meta": {"mcp": {"server": "forge_godot", "tool": "run"}}}}, "update").update
	assert_eq(meta._meta.mcp.server, "godot", "también por _meta.mcp")
	assert_eq(alias.incoming({"update": _call("scompass")}, "update").update, _call("scompass"), "los demás no cambian")


func test_controller_allows_ours_and_rejects_the_other() -> void:
	var controller := SessionController.new()
	controller.setup(SessionModel.new(), AgentLog.new(), "/tmp")
	controller.model.session_id = "s"
	assert_false("forge_godot" in controller.system_prompt(), "sin choque, el prompt no cambia")
	controller._godot_alias.active = true
	assert_true("forge_godot" in controller.system_prompt(), "el prompt dice qué server usar")
	var feedback: Array[String] = []
	controller.permissions.reject_feedback.connect(func(text: String, _label: String) -> void: feedback.append(text))
	var options: Array = [{"optionId": "yes", "kind": "allow_once", "name": "Yes"}, {"optionId": "no", "kind": "reject_once", "name": "No"}]
	var ours: Dictionary = await controller._on_request_permission({"sessionId": "s", "toolCall": _call("forge_godot"), "options": options})
	assert_eq(ours.outcome.get("optionId"), "yes", "el nuestro pasa: decide el server")
	assert_eq(controller.model.tool_call("forge_godot").display_name(), "godot.run", "se muestra como godot")
	var outside: Dictionary = await controller._on_request_permission({"sessionId": "s", "toolCall": _call("godot"), "options": options})
	assert_eq(outside.outcome.get("optionId"), "no", "el de la configuración se rechaza")
	assert_true(feedback.size() == 1 and "forge_godot" in feedback[0], "y el agente sabe cuál usar")


func test_launch_env_gives_the_tab_identity() -> void:
	var log := AgentLog.new()
	assert_eq(GodotMcpAlias.launch_env("http://127.0.0.1:1/mcp", "", log), {}, "sin server no hay variables")
	var env := GodotMcpAlias.launch_env("http://127.0.0.1:1/mcp", "token-de-la-pestana", log)
	assert_eq(env, {"GODOT_AGENT_MCP_URL": "http://127.0.0.1:1/mcp", "GODOT_AGENT_MCP_TOKEN": "token-de-la-pestana"}, "las que lee el shim")
	assert_false("token-de-la-pestana" in log.redact(str(env)), "el log no muestra el token")
