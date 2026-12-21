@tool
extends RefCounted
## El menú del agente de una pestaña: los agentes, las cuentas del elegido y «Manage agents…». Lo
## abre el selector de agente de la fila del composer y también está en «⋯ → Agent ▸» (con el dock
## angosto el selector se esconde). Qué hace cada ítem lo decide el dock.

const I18n := preload("res://addons/anvil_mcp/common/core/i18n.gd")
const AgentAccounts := preload("../../session/agents/agent_accounts.gd")

## «Manage agents…» (no choca con los índices de los perfiles).
const MANAGE := 1000
## Las cuentas: ACCOUNT + índice, y «Other folder…».
const ACCOUNT := 2000
const ACCOUNT_OTHER := 1999


## Llena `menu`: un ítem por perfil (el id es su índice), `active` marcado, y si el agente tiene
## cuentas (`accounts_menu`, de AgentAccounts.menu) una sección con ellas. Devuelve las cuentas, en el
## orden de sus ids.
static func fill(menu: PopupMenu, profiles: Array, active: RefCounted, accounts_menu: Dictionary) -> Array[Dictionary]:
	menu.clear()
	for i in profiles.size():
		menu.add_radio_check_item(profiles[i].display_name, i)
		menu.set_item_checked(menu.item_count - 1, active != null and profiles[i].id == active.id)
		menu.set_item_tooltip(menu.item_count - 1, profiles[i].command_line())
	var accounts: Array[Dictionary] = accounts_menu.get("accounts", [] as Array[Dictionary])
	var variable := str(accounts_menu.get("variable", ""))
	if not variable.is_empty():
		# Cada pestaña con su cuenta: otra carpeta de configuración, otro login.
		menu.add_separator(I18n.t("%s account") % active.display_name)
		for i in accounts.size():
			var account := accounts[i]
			var text := AgentAccounts.label_of(account) if not str(account.dir).is_empty() else I18n.t("The agent's default")
			menu.add_radio_check_item(text, ACCOUNT + i)
			menu.set_item_checked(menu.item_count - 1, account.dir == accounts_menu.current)
			menu.set_item_tooltip(menu.item_count - 1, "%s=%s" % [variable, account.dir] if not str(account.dir).is_empty() else I18n.t("Without %s: the agent uses its own folder.") % variable)
		menu.add_item(I18n.t("Other folder…"), ACCOUNT_OTHER)
		menu.set_item_tooltip(menu.item_count - 1, I18n.t("Another configuration folder for this agent (%s). An empty one is a new account: the session asks you to sign in.") % variable)
	if not profiles.is_empty():
		menu.add_separator()
	menu.add_item(I18n.t("Manage agents…"), MANAGE)
	return accounts
