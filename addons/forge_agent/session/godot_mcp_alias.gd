@tool
extends RefCounted
## Antigravity junta los MCP de session/new con los de su configuración y, si dos se llaman igual,
## renombra el de la sesión a `godot_<hash>`: el agente terminaba usando el global, que entra al editor
## como «external», sin la identidad, el modo ni los permisos de la pestaña. Con un `godot` configurado
## afuera, el nuestro va como `forge_godot`; lo que llega del agente se traduce acá, así el resto del
## harness sigue viendo un solo `godot` y el global queda con un nombre que PermissionBroker rechaza.
## Antigravity no pide permiso para todas las tools MCP: por eso además se lo lanza con `launch_env`,
## y el shim global, que hereda el entorno, entra al editor como la pestaña.

const ClaudeExtensions := preload("../extensions/claude_extensions.gd")
const ExternalMcpServers := preload("external_mcp_servers.gd")

const ALIAS := "forge_godot"
const OUTSIDE := "godot (outside)"
const PROMPT_NOTE := "\nIn this session the godot.* tools are on the MCP server named «forge_godot»: use that server name in every MCP call, and tell your subagents. Another server named «godot» comes from your own configuration: it doesn't know this session, so never use it; its calls are rejected."
const OUTSIDE_REASON := "that «godot» server comes from the agent's own configuration and doesn't know this session. Make the same call on the MCP server «forge_godot»."

var active: bool = false


## Las variables con las que el shim stdio va directo al server de la pestaña en vez de buscar el editor.
static func launch_env(url: String, token: String, log: RefCounted) -> Dictionary:
	if token.is_empty():
		return {}
	log.call(&"add_secret", token)
	return {"GODOT_AGENT_MCP_URL": url, "GODOT_AGENT_MCP_TOKEN": token}


## Los servers para session/new o session/load. `origin`: dónde está el otro `godot` ("" = no hay).
func outgoing(kind: String, servers: Array, origin: String) -> Array:
	active = kind == ClaudeExtensions.AGENT_ANTIGRAVITY and not origin.is_empty()
	if not active:
		return servers
	return servers.map(func(entry: Variant) -> Variant:
		return entry.merged({"name": ALIAS}, true) if entry is Dictionary and entry.get("name") == ExternalMcpServers.RESERVED_NAME else entry)


## `params` con el tool call de `key` traducido: `forge_godot` → `godot` y `godot` → OUTSIDE.
func incoming(params: Dictionary, key: String) -> Dictionary:
	if not active or not params.get(key) is Dictionary:
		return params
	var call: Dictionary = params[key].duplicate(true)
	if call.get("rawInput") is Dictionary and call.rawInput.get("ServerName") is String:
		call.rawInput.ServerName = _translated(call.rawInput.ServerName)
	if call.get("_meta") is Dictionary and call._meta.get("mcp") is Dictionary and call._meta.mcp.get("server") is String:
		call._meta.mcp.server = _translated(call._meta.mcp.server)
	return params.merged({key: call}, true)


static func _translated(server: String) -> String:
	return {ALIAS: ExternalMcpServers.RESERVED_NAME, ExternalMcpServers.RESERVED_NAME: OUTSIDE}.get(server, server)
