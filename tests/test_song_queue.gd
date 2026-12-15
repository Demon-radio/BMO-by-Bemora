extends SceneTree

const MAIN_SCENE_PATH: String = "res://node_2d.tscn"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed_scene: PackedScene = load(MAIN_SCENE_PATH)
	if packed_scene == null:
		_fail("Could not load the main scene")
		return
	var app = packed_scene.instantiate()
	root.add_child(app)
	await process_frame

	var available: Array = app._get_available_songs()
	if available.size() < 2:
		_fail("Expected at least two available songs; got %d" % available.size())
		return

	var played: Dictionary = {}
	for index in range(available.size()):
		var selected: String = app.get_next_song()
		if not available.has(selected):
			_fail("Playlist returned an unavailable song: %s" % selected)
			return
		if played.has(selected):
			_fail("Playlist repeated a song before the bag was exhausted: %s" % selected)
			return
		played[selected] = true

	if played.size() != available.size():
		_fail("Playlist did not return every available song exactly once")
		return

	var previous: String = app.last_song
	var next: String = app.get_next_song()
	if next == previous:
		_fail("Playlist repeated the final song immediately after refilling its bag")
		return

	print("PASS: %d available songs play once per shuffle bag with no boundary repeat" % available.size())
	root.remove_child(app)
	app.free()
	packed_scene = null
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
