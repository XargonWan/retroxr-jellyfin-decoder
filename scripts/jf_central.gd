## The game's own Jellyfin connection (OPTIONS > Connectors), when this RetroXR has one.
##
## A RetroXR that exposes `api.media_servers()` signs in once for every object that wants the server: the decoder
## then asks IT for each call (it makes it as the player, the token never reaches this mod) and shows no
## connection menu of its own. An older RetroXR has no such method: `ms` stays null and the decoder keeps the sign-in
## it always had (jf_client.gd, decoder_options_2d.gd).
##
## `ms` is set once, from mod_main.gd's register(). A static var outlives the objects, which are built later.
extends RefCounted

const KIND := "jellyfin"

static var ms: Object = null


## This RetroXR has global connectors (whether or not the player has set Jellyfin up in them).
static func supported() -> bool:
	return ms != null


## The player has set Jellyfin up in OPTIONS > Connectors and left it on.
static func available() -> bool:
	return ms != null and bool(ms.call("is_configured", KIND))


## Remember the game's connections, if it offers them. Called by mod_main.gd.
static func adopt(api: Object) -> void:
	if api != null and api.has_method("media_servers"):
		ms = api.call("media_servers")
		print("[Jellyfin] this RetroXR has global connectors: the decoder uses OPTIONS > Connectors")
	else:
		ms = null
		print("[Jellyfin] this RetroXR has no global connectors: the decoder keeps its own sign-in")


static func server_url() -> String:
	return str(ms.call("server_url", KIND)) if ms != null else ""


static func user_id() -> String:
	return str((ms.call("account", KIND) as Dictionary).get("user_id", "")) if ms != null else ""


static func user_name() -> String:
	return str((ms.call("account", KIND) as Dictionary).get("user", "")) if ms != null else ""
