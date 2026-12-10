## The decoder on a RetroXR with global connectors, in the real game: it connects through the game's own connection
## (canned here), shows no sign-in of its own and says where to fix it. Needs no video and no player.
##
##   python3 tests/run_net_tests.py --scene tests/central_tests.tscn
extends Node

const Api = preload("res://mods/xargon.jellyfin/scripts/jf_api.gd")
const Central = preload("res://mods/xargon.jellyfin/scripts/jf_central.gd")

const EXPECTED_CASES := 12

var _cases := 0
var _failed := 0


func _check(ok: bool, what: String) -> void:
	_cases += 1
	if not ok:
		_failed += 1
		print("[jf-central] FAIL ", what)


func _eq(a: Variant, b: Variant, what: String) -> void:
	_cases += 1
	if a != b:
		_failed += 1
		print("[jf-central] FAIL ", what, ": got ", a, " want ", b)


func _wait_for(cond: Callable, seconds: float = 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while not cond.call() and float(Time.get_ticks_msec() - t) / 1000.0 < seconds:
		await get_tree().process_frame
	return cond.call()


## The game's own Jellyfin connection (`api.media_servers()`), canned: the public info and the views are all it knows.
class FakeMs extends RefCounted:
	var configured := true
	var calls: Array = []

	func is_configured(_kind: String) -> bool:
		return configured

	func server_url(_kind: String) -> String:
		return "http://game.example:8096" if configured else ""

	func account(_kind: String) -> Dictionary:
		return {"user_id": "U1", "user": "alice", "device_id": "dev-game"} if configured else {}

	func request(_kind: String, _host: Node, endpoint: String, _method: int = 0, _body: Variant = null) -> Dictionary:
		calls.append(endpoint)
		if endpoint.begins_with("/System/Info/Public"):
			return {"ok": true, "code": 200, "data": {"ServerName": "Game Server"}}
		if endpoint.begins_with("/Users/U1/Views"):
			return {"ok": true, "code": 200, "data": {"Items": [{"Id": "L1", "Name": "Films", "CollectionType": "movies"}]}}
		return {"ok": true, "code": 200, "data": {}}

	func open_url(_kind: String, endpoint: String, _params: Dictionary = {}) -> String:
		return "http://game.example:8096" + endpoint + "&api_key=FROM-THE-GAME"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://mods/xargon.jellyfin/scenes/jellyfin_decoder.tscn")
	_check(scene != null, "the decoder scene loads")
	await _central_mode(scene)
	print("[jf-central] %d cases, %d failed" % [_cases, _failed])
	if _cases != EXPECTED_CASES:
		print("[jf-central] FAIL expected %d cases, ran %d" % [EXPECTED_CASES, _cases])
		get_tree().quit(1)
		return
	get_tree().quit(1 if _failed > 0 else 0)


## A RetroXR with global connectors: the decoder connects through the game's connection and has no sign-in of its own.
func _central_mode(scene: PackedScene) -> void:
	var ms := FakeMs.new()
	Central.ms = ms
	var d: Node = scene.instantiate()
	add_child(d)
	d.ignore_gravity = true
	d.freeze = true
	_check(await _wait_for(func() -> bool: return d.link == "ready"), "central: it connects by itself through the game's connection")
	_check(d._client.is_central() and d._client.token == "", "central: and holds no token")
	_eq(d.user_name, "alice", "central: as the game's account")
	# What it hands the player is the game's address, with the game's credential, built from a path.
	d._media_source = "MS1"
	d._play_session = "PS1"
	_eq(d._stream_address("ep1"), "http://game.example:8096" + Api.stream_path("ep1", "MS1", "PS1") + "&api_key=FROM-THE-GAME", "central: the stream is opened at the game's address")
	d._row = {"id": "ep1"}
	_check(d._hls_url(1, -1, 10.0).begins_with("http://game.example:8096/Videos/ep1/master.m3u8?") and d._hls_url(1, -1, 10.0).contains("FROM-THE-GAME"), "central: and the transcode too")
	# Nothing of the old sign-in works, and nothing is written for it.
	d.ui_set_server("http://other.example:8096")
	d.ui_sign_in("bob", "pw")
	d.ui_quick_connect()
	_eq(d.link, "ready", "central: the old sign-in calls change nothing")
	var written := FileAccess.get_file_as_string(OS.get_environment("XENU_JF_SETTINGS"))
	_check(not written.contains("other.example") and not written.contains("access_token") and not written.contains("FROM-THE-GAME"), "central: and keep no address or token of its own")
	# The game's sign-in refused: say where to fix it.
	d._on_auth_failed()
	_eq(d.link, "need_connector", "central: a refused sign-in points at OPTIONS > Connectors")
	_check(d.link_text.contains("OPTIONS > Connectors"), "central: and says so")
	# Not set up in the game: it waits, and connects once it is.
	ms.configured = false
	d._set_link("idle", "")
	d.connect_now()
	_eq(d.link, "need_connector", "central: Jellyfin not set up in the game: it says so, asking for no address")
	ms.configured = true
	d._connector_wait = 3.0
	d._process(0.1)
	_check(await _wait_for(func() -> bool: return d.link == "ready"), "central: set up meanwhile, it connects on its own")
	d.queue_free()
	Central.ms = null
