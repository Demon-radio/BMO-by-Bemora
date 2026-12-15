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

	var menu: PopupMenu = app.get_node("PopupMenu")
	if menu.visible:
		_fail("Context menu must be hidden at startup")
		return
	if absf(app.safe_movement_delta(10.0) - app.MAX_MOVEMENT_DELTA) > 0.0001:
		_fail("A long frame must not create a large movement jump")
		return
	if absf(app.safe_movement_delta(0.016) - 0.016) > 0.0001:
		_fail("Normal frame timing should be preserved")
		return
	if app.safe_movement_delta(-1.0) != 0.0:
		_fail("Negative frame time must be ignored")
		return
	if app.audio.volume_db >= 0.0:
		_fail("Default song volume should not boost audio above 0 dB")
		return
	if app.get_node_or_null("BMO/Window") != null:
		_fail("The redundant transparent child window must not exist")
		return
	if not menu.id_pressed.is_connected(Callable(app, "_on_popup_menu_id_pressed")):
		_fail("Context menu actions must be connected")
		return
	if menu.get_item_index(app.Menu_IDS.ABOUT) < 0:
		_fail("Help and About must be reachable from the context menu")
		return
	var expected_version := FileAccess.get_file_as_string("res://VERSION").strip_edges()
	if expected_version.is_empty() or not app._about_message().contains("version " + expected_version):
		_fail("Help and About must expose the current product version")
		return
	if not app.mainWindow.close_requested.is_connected(Callable(app, "_on_close_requested")):
		_fail("Window close must be connected to the application shutdown handler")
		return

	var negative_screen := Rect2i(-1920, -1080, 1920, 1080)
	var valid_position: Vector2i = app.clamp_position_to_rect(
		Vector2i(-1500, -700), negative_screen, Vector2i(375, 425)
	)
	if valid_position != Vector2i(-1500, -700):
		_fail("A valid position on a negative-coordinate display was changed: %s" % valid_position)
		return
	var clamped_position: Vector2i = app.clamp_position_to_rect(
		Vector2i(-4000, 4000), negative_screen, Vector2i(375, 425)
	)
	if clamped_position != Vector2i(-1920, -425):
		_fail("An off-screen position did not clamp to the negative-coordinate display: %s" % clamped_position)
		return

	var settings := ConfigFile.new()
	settings.set_value("settings", "version", 1)
	settings.set_value("window", "x", -100000)
	settings.set_value("window", "y", 100000)
	settings.set_value("window", "screen", 0)
	settings.set_value("behavior", "snap", false)
	settings.set_value("behavior", "always_on_top", false)
	settings.set_value("audio", "muted", true)
	settings.set_value("audio", "volume", 0.35)
	if not app._apply_settings(settings):
		_fail("Valid in-memory settings were rejected")
		return
	var usable_rect: Rect2i = app._screen_rect(0)
	var window_position: Vector2i = app.mainWindow.position
	var window_size: Vector2i = app.mainWindow.size
	if window_position.x < usable_rect.position.x or window_position.y < usable_rect.position.y:
		_fail("Restored window position escaped the usable screen bounds")
		return
	if window_position.x + window_size.x > usable_rect.end.x or window_position.y + window_size.y > usable_rect.end.y:
		_fail("Restored window size escaped the usable screen bounds")
		return
	if app.snap_enabled or app.always_on_top or not app.muted or absf(app.song_volume - 0.35) > 0.001:
		_fail("Saved behavior or audio preferences were not restored")
		return
	if app.mainWindow.always_on_top:
		_fail("Always-on-top preference was not applied to the window")
		return
	app.movement_paused = true
	app._set_follow(true)
	if not app.follow or app.movement_paused:
		_fail("Enabling follow should resume movement and enable following")
		return
	app._set_follow(false)
	if app.follow:
		_fail("Disabling follow should leave follow mode off")
		return

	var original_songs: Array = app.songs.duplicate()
	app.songs = ["res://main.gd"]
	app.song_queue.clear()
	app.last_song = ""
	app.singing = true
	if app.play_next_song():
		_fail("A non-audio resource must be skipped rather than played")
		return
	if app.singing or app.audio.playing:
		_fail("An invalid-only playlist must stop cleanly")
		return
	app.songs = original_songs

	var invalid_settings := ConfigFile.new()
	invalid_settings.set_value("settings", "version", 99)
	if app._apply_settings(invalid_settings):
		_fail("Unsupported settings version must be rejected")
		return

	print("PASS: menu/help, movement timing, audio failure handling, follow transitions, negative-screen clamping, settings, and close wiring")
	root.remove_child(app)
	app.free()
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
