extends Node2D

@onready var mainWindow: Window = get_window()
@onready var alarm: ColorRect = $ColorRect
@onready var timer: Timer = $Timer
@onready var anim: AnimationPlayer = $BMO/AnimationPlayer
@onready var char_sprite: AnimatedSprite2D = $BMO/AnimatedSprite2D
@onready var emit: CPUParticles2D = $CPUParticles2D
@onready var menu: PopupMenu = $PopupMenu
@onready var audio: AudioStreamPlayer = $BMO/AudioStreamPlayer

const WINDOW_SETTINGS_PATH := "user://bmo_settings.cfg"
const WINDOW_SETTINGS_VERSION := 1
const SONG_VOLUME_DB := 0.0
const WALK_SPEED := 200.0
const FOLLOW_SPEED := 360.0
const SNAP_DISTANCE := 22
const MAX_MOVEMENT_DELTA := 0.05
const HEADLESS_FALLBACK_RECT := Rect2i(0, 0, 1920, 1080)

enum Menu_IDS {
	FOLLOW,
	SING,
	PAUSE,
	SNAP,
	ALWAYS_ON_TOP,
	VOLUME_DOWN,
	VOLUME_UP,
	MUTE,
	RESET_POSITION,
	QUIT,
	ABOUT,
}

enum STATE {
	IDLE,
	WALK,
	LOOK,
	SLEEP,
	LAUGH,
	DANGER,
}

signal walking
signal not_walking
signal alert_on
signal alert_off

var song := ""
var song_queue: Array = []
var last_song := ""
var songs: Array = [
	"res://assets/Audio/song_egg.mp3",
	"res://assets/Audio/song_horse.mp3",
	"res://assets/Audio/song_comealong.mp3",
	"res://assets/Audio/song_pop_bacon_pancakes.wav",
	"res://assets/Audio/song_pop_oh_bmo.wav",
	"res://assets/Audio/song_big_01_fresh_potatoes.wav",
	"res://assets/Audio/song_big_02_island_anthem.wav",
	"res://assets/Audio/song_big_03_adventure_theme.wav",
	"res://assets/Audio/song_big_04_bmo_party.wav",
]

var player_size := Vector2i(375, 425)
var is_walking := false
var follow := false
var picked := false
var singing := false
var alarm_bool := false
var movement_paused := false
var snap_enabled := true
var always_on_top := true
var muted := false
var song_volume := 0.8
var walk_direction := 1
var up_direction := 1
var drag_offset := Vector2i.ZERO
var is_petting := false
var alarm_colors := [Color.hex(12285814), Color.hex(5177344)]


func _ready() -> void:
	randomize()
	alarm.hide()
	alarm.position = Vector2.ZERO
	alarm.size = Vector2(player_size)
	mainWindow.min_size = player_size
	mainWindow.size = player_size
	menu.hide()
	_build_menu()
	_apply_song_volume()
	if not mainWindow.close_requested.is_connected(_on_close_requested):
		mainWindow.close_requested.connect(_on_close_requested)
	if not audio.finished.is_connected(_on_song_finished):
		audio.finished.connect(_on_song_finished)
	if not _load_settings():
		_place_at_default_position()
	_update_menu_labels()


func _exit_tree() -> void:
	if is_instance_valid(mainWindow):
		_save_settings()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _screen_count() -> int:
	return maxi(1, DisplayServer.get_screen_count())


func _screen_rect(screen_index: int) -> Rect2i:
	var index := clampi(screen_index, 0, _screen_count() - 1)
	var rect := DisplayServer.screen_get_usable_rect(index)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return HEADLESS_FALLBACK_RECT
	return rect


func screen_index_for_point(point: Vector2i) -> int:
	var nearest_screen := 0
	var nearest_distance := 9223372036854775807
	for index in range(_screen_count()):
		var rect := _screen_rect(index)
		if rect.has_point(point):
			return index
		var closest := Vector2i(
			clampi(point.x, rect.position.x, rect.end.x - 1),
			clampi(point.y, rect.position.y, rect.end.y - 1)
		)
		var distance := point.distance_squared_to(closest)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_screen = index
	return nearest_screen


func clamp_position_to_rect(position_value: Vector2i, bounds: Rect2i, window_size: Vector2i) -> Vector2i:
	var max_x: int = maxi(bounds.position.x, bounds.end.x - window_size.x)
	var max_y: int = maxi(bounds.position.y, bounds.end.y - window_size.y)
	return Vector2i(
		clampi(position_value.x, bounds.position.x, max_x),
		clampi(position_value.y, bounds.position.y, max_y)
	)


func _screen_for_window() -> int:
	var center := mainWindow.position + mainWindow.size / 2
	return screen_index_for_point(center)


func safe_movement_delta(delta: float) -> float:
	return clampf(delta, 0.0, MAX_MOVEMENT_DELTA)


func _place_at_default_position() -> void:
	var screen_index := clampi(mainWindow.current_screen, 0, _screen_count() - 1)
	var rect := _screen_rect(screen_index)
	var start := Vector2i(
		rect.position.x + (rect.size.x - player_size.x) / 2,
		rect.end.y - player_size.y - 12
	)
	_set_window_position(start, screen_index)


func _set_window_position(requested: Vector2i, screen_index: int = -1) -> void:
	var index := screen_index
	if index < 0:
		index = screen_index_for_point(requested + mainWindow.size / 2)
	index = clampi(index, 0, _screen_count() - 1)
	mainWindow.current_screen = index
	mainWindow.position = clamp_position_to_rect(requested, _screen_rect(index), mainWindow.size)


func _load_settings() -> bool:
	var config := ConfigFile.new()
	if config.load(WINDOW_SETTINGS_PATH) != OK:
		return false
	return _apply_settings(config)


func _apply_settings(config: ConfigFile) -> bool:
	if int(config.get_value("settings", "version", 0)) != WINDOW_SETTINGS_VERSION:
		return false
	var saved_x = config.get_value("window", "x", null)
	var saved_y = config.get_value("window", "y", null)
	if not (saved_x is int or saved_x is float) or not (saved_y is int or saved_y is float):
		return false
	var screen_index := clampi(int(config.get_value("window", "screen", 0)), 0, _screen_count() - 1)
	snap_enabled = bool(config.get_value("behavior", "snap", true))
	always_on_top = bool(config.get_value("behavior", "always_on_top", true))
	muted = bool(config.get_value("audio", "muted", false))
	song_volume = clampf(float(config.get_value("audio", "volume", 1.0)), 0.0, 1.0)
	_set_window_position(Vector2i(int(saved_x), int(saved_y)), screen_index)
	mainWindow.always_on_top = always_on_top
	_apply_song_volume()
	return true


func _save_settings() -> void:
	if not is_instance_valid(mainWindow):
		return
	var config := ConfigFile.new()
	config.set_value("settings", "version", WINDOW_SETTINGS_VERSION)
	config.set_value("window", "x", mainWindow.position.x)
	config.set_value("window", "y", mainWindow.position.y)
	config.set_value("window", "screen", _screen_for_window())
	config.set_value("behavior", "snap", snap_enabled)
	config.set_value("behavior", "always_on_top", always_on_top)
	config.set_value("audio", "muted", muted)
	config.set_value("audio", "volume", song_volume)
	var error := config.save(WINDOW_SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save BMO desktop settings: %s" % error_string(error))


func _build_menu() -> void:
	menu.clear()
	menu.add_item("Follow mouse", Menu_IDS.FOLLOW)
	menu.add_item("Sing a Song", Menu_IDS.SING)
	menu.add_separator()
	menu.add_item("Pause wandering", Menu_IDS.PAUSE)
	menu.add_check_item("Snap to screen edges", Menu_IDS.SNAP)
	menu.add_check_item("Always on top", Menu_IDS.ALWAYS_ON_TOP)
	menu.add_separator()
	menu.add_item("Volume down", Menu_IDS.VOLUME_DOWN)
	menu.add_item("Volume up", Menu_IDS.VOLUME_UP)
	menu.add_item("Mute songs", Menu_IDS.MUTE)
	menu.add_item("Reset position", Menu_IDS.RESET_POSITION)
	menu.add_separator()
	menu.add_item("Help & About", Menu_IDS.ABOUT)
	menu.add_item("Quit BMO", Menu_IDS.QUIT)
	if not menu.id_pressed.is_connected(_on_popup_menu_id_pressed):
		menu.id_pressed.connect(_on_popup_menu_id_pressed)


func _set_menu_item_label(item_id: int, label: String) -> void:
	var index := menu.get_item_index(item_id)
	if index >= 0:
		menu.set_item_text(index, label)


func _set_menu_item_checked(item_id: int, checked: bool) -> void:
	var index := menu.get_item_index(item_id)
	if index >= 0:
		menu.set_item_checked(index, checked)


func _update_menu_labels() -> void:
	_set_menu_item_label(Menu_IDS.FOLLOW, "Stop following" if follow else "Follow mouse")
	_set_menu_item_label(Menu_IDS.SING, "Stop singing" if singing else "Sing a Song")
	_set_menu_item_label(Menu_IDS.PAUSE, "Resume wandering" if movement_paused else "Pause wandering")
	_set_menu_item_label(Menu_IDS.MUTE, "Unmute songs" if muted else "Mute songs")
	var volume_percent := roundi(song_volume * 100.0)
	_set_menu_item_label(Menu_IDS.VOLUME_DOWN, "Volume: %d%%  −" % volume_percent)
	_set_menu_item_label(Menu_IDS.VOLUME_UP, "Volume: %d%%  +" % volume_percent)
	_set_menu_item_checked(Menu_IDS.SNAP, snap_enabled)
	_set_menu_item_checked(Menu_IDS.ALWAYS_ON_TOP, always_on_top)


func _apply_song_volume() -> void:
	if muted or song_volume <= 0.001:
		audio.volume_db = -80.0
	else:
		audio.volume_db = SONG_VOLUME_DB + linear_to_db(song_volume)
	audio.bus = "Master"
	_update_menu_labels()


func _about_message() -> String:
	var app_version := "0.0.0"
	var version_file := FileAccess.open("res://VERSION", FileAccess.READ)
	if version_file != null:
		var version_text := version_file.get_as_text().strip_edges()
		if not version_text.is_empty():
			app_version = version_text
	return (
		"BMO Desktop Pet by Bemora — version " + app_version + "\n\n"
		+ "Right-click BMO for controls. Left-click to pick up or put down; "
		+ "Shift + left-click to pet.\n\n"
		+ "Follow, singing, wandering, screen snapping, volume and window position "
		+ "can be changed from the menu. Preferences are saved on this device."
	)


func _show_about() -> void:
	OS.alert(_about_message(), "Help & About — BMO by Bemora")


func _get_available_songs() -> Array:
	var available: Array = []
	for path in songs:
		if ResourceLoader.exists(path):
			available.append(path)
	return available


func _refill_song_queue() -> void:
	var available := _get_available_songs()
	if last_song != "" and available.size() > 1 and available.has(last_song):
		available.shuffle()
		if available.back() == last_song:
			var swap_idx := randi_range(0, available.size() - 2)
			var tmp = available.back()
			available[available.size() - 1] = available[swap_idx]
			available[swap_idx] = tmp
	else:
		available.shuffle()
	song_queue = available


func get_next_song() -> String:
	if song_queue.is_empty():
		_refill_song_queue()
	if song_queue.is_empty():
		last_song = ""
		return ""
	last_song = song_queue.pop_back()
	return last_song


func play_next_song() -> bool:
	var attempts_left := _get_available_songs().size()
	while attempts_left > 0:
		song = get_next_song()
		if song.is_empty():
			break
		attempts_left -= 1
		var loaded = ResourceLoader.load(song)
		if not loaded is AudioStream:
			push_warning("Skipping unavailable or invalid BMO audio: %s" % song)
			continue
		audio.stream = loaded as AudioStream
		_apply_song_volume()
		audio.play()
		return true
	singing = false
	audio.stop()
	_update_menu_labels()
	return false


func _on_song_finished() -> void:
	if not singing:
		return
	if song_queue.is_empty() and _get_available_songs().size() <= 1:
		_stop_singing()
		return
	if play_next_song() and anim.current_animation != "sing":
		anim.play("sing")


func _process(delta: float) -> void:
	if picked:
		_drag_pet()
	elif follow and not movement_paused:
		_follow_mouse(delta)
	elif is_walking and not movement_paused:
		_walk(delta)


func _follow_mouse(delta: float) -> void:
	var mouse := DisplayServer.mouse_get_position()
	var target := mouse - mainWindow.size / 2
	var target_screen := screen_index_for_point(mouse)
	target = clamp_position_to_rect(target, _screen_rect(target_screen), mainWindow.size)
	var offset := target - mainWindow.position
	var distance := offset.length()
	if distance <= 10.0:
		if anim.current_animation != "idle_blink":
			anim.play("idle_blink")
		return
	if abs(offset.x) > 1.0:
		char_sprite.flip_h = offset.x < 0
		var direction := "walk_diag_dwn" if offset.y >= 0 else "walk_diag_up"
		if anim.current_animation != direction:
			anim.play(direction)
		var step: Vector2 = Vector2(offset).normalized() * minf(
			distance, FOLLOW_SPEED * safe_movement_delta(delta))
		_set_window_position(mainWindow.position + Vector2i(roundi(step.x), roundi(step.y)), target_screen)


func _drag_pet() -> void:
	var mouse := DisplayServer.mouse_get_position()
	var target := mouse - drag_offset
	var target_screen := screen_index_for_point(mouse)
	_set_window_position(target, target_screen)
	if target.x >= _screen_rect(target_screen).get_center().x:
		char_sprite.flip_h = true
	else:
		char_sprite.flip_h = false


func _snap_to_screen_edges() -> void:
	if not snap_enabled:
		return
	var screen_index := _screen_for_window()
	var rect := _screen_rect(screen_index)
	var target := mainWindow.position
	if abs(target.x - rect.position.x) <= SNAP_DISTANCE:
		target.x = rect.position.x
	elif abs((target.x + mainWindow.size.x) - rect.end.x) <= SNAP_DISTANCE:
		target.x = rect.end.x - mainWindow.size.x
	if abs(target.y - rect.position.y) <= SNAP_DISTANCE:
		target.y = rect.position.y
	elif abs((target.y + mainWindow.size.y) - rect.end.y) <= SNAP_DISTANCE:
		target.y = rect.end.y - mainWindow.size.y
	_set_window_position(target, screen_index)


func _walk(delta: float) -> void:
	var screen_index := _screen_for_window()
	var rect := _screen_rect(screen_index)
	var min_x := rect.position.x
	var max_x: int = maxi(min_x, rect.end.x - mainWindow.size.x)
	var min_y := rect.position.y
	var max_y: int = maxi(min_y, rect.end.y - mainWindow.size.y)
	var step := Vector2(walk_direction, up_direction).normalized() * WALK_SPEED * safe_movement_delta(delta)
	var next := mainWindow.position + Vector2i(roundi(step.x), roundi(step.y))
	if next.x <= min_x or next.x >= max_x:
		walk_direction *= -1
		char_sprite.flip_h = walk_direction < 0
	if next.y <= min_y or next.y >= max_y:
		up_direction *= -1
	var direction := "walk_diag_dwn" if up_direction > 0 else "walk_diag_up"
	if anim.current_animation != direction:
		anim.play(direction)
	_set_window_position(next, screen_index)


func choose_direction() -> void:
	walk_direction = 1 if randi_range(0, 1) == 1 else -1
	up_direction = 1 if randi_range(0, 1) == 1 else -1
	char_sprite.flip_h = walk_direction < 0


func _on_walking() -> void:
	if movement_paused:
		return
	timer.wait_time = 1.4
	timer.start()


func _on_not_walking() -> void:
	is_walking = false


func _on_timer_timeout() -> void:
	if alarm_bool:
		alarm.color = alarm_colors[1] if alarm.color == alarm_colors[0] else alarm_colors[0]
		return
	if anim.current_animation != "intro_anim" and not emit.emitting and not is_walking and not movement_paused:
		is_walking = true
		choose_direction()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_update_menu_labels()
			var mouse_position := DisplayServer.mouse_get_position()
			menu.popup(Rect2i(mouse_position, Vector2i.ZERO))
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			if event.shift_pressed:
				is_petting = true
				emit.emitting = true
				return
			_toggle_pickup()
		elif is_petting:
			is_petting = false
			emit.emitting = false
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and menu.visible:
			menu.hide()


func _toggle_pickup() -> void:
	if picked:
		picked = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_snap_to_screen_edges()
		anim.play("pickup_end")
		_save_settings()
		return
	if alarm_bool:
		_on_bmo_alert_off()
	if singing:
		_stop_singing()
	if follow:
		follow = false
	if movement_paused:
		movement_paused = false
	is_walking = false
	picked = true
	drag_offset = DisplayServer.mouse_get_position() - mainWindow.position
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	anim.play("pickup_lift")
	anim.queue("pickup_loop")
	_update_menu_labels()


func _set_follow(enabled: bool) -> void:
	if enabled:
		if singing:
			_stop_singing()
		if picked:
			picked = false
		if movement_paused:
			movement_paused = false
		is_walking = false
		follow = true
		anim.play("walk_diag_dwn")
	else:
		follow = false
		if not singing and not picked:
			anim.play("idle_blink")
	_update_menu_labels()


func _stop_singing() -> void:
	singing = false
	audio.stop()
	if not follow and not picked:
		anim.play("idle_blink")
	_update_menu_labels()


func _set_singing(enabled: bool) -> void:
	if not enabled:
		_stop_singing()
		return
	if follow:
		_set_follow(false)
	if picked:
		picked = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	is_walking = false
	singing = true
	if play_next_song():
		anim.play("sing")
	else:
		singing = false
	_update_menu_labels()


func _on_popup_menu_id_pressed(item_id: int) -> void:
	match item_id:
		Menu_IDS.FOLLOW:
			_set_follow(not follow)
		Menu_IDS.SING:
			_set_singing(not singing)
		Menu_IDS.PAUSE:
			movement_paused = not movement_paused
			if movement_paused:
				is_walking = false
				_set_follow(false)
			_update_menu_labels()
		Menu_IDS.SNAP:
			snap_enabled = not snap_enabled
			_update_menu_labels()
			_save_settings()
		Menu_IDS.ALWAYS_ON_TOP:
			always_on_top = not always_on_top
			mainWindow.always_on_top = always_on_top
			_update_menu_labels()
			_save_settings()
		Menu_IDS.VOLUME_DOWN:
			song_volume = clampf(song_volume - 0.1, 0.0, 1.0)
			_apply_song_volume()
			_save_settings()
		Menu_IDS.VOLUME_UP:
			song_volume = clampf(song_volume + 0.1, 0.0, 1.0)
			_apply_song_volume()
			_save_settings()
		Menu_IDS.MUTE:
			muted = not muted
			_apply_song_volume()
			_update_menu_labels()
			_save_settings()
		Menu_IDS.RESET_POSITION:
			_place_at_default_position()
			_save_settings()
		Menu_IDS.QUIT:
			_quit_app()
		Menu_IDS.ABOUT:
			_show_about()


func _on_bmo_alert_on() -> void:
	alarm.show()
	alarm.size = Vector2(mainWindow.size)
	timer.wait_time = 0.166666667
	alarm_bool = true
	timer.start()


func _on_bmo_alert_off() -> void:
	alarm.hide()
	alarm_bool = false
	timer.wait_time = 1.4
	anim.play("idle_danger_end")


func _quit_app() -> void:
	_save_settings()
	audio.stop()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().quit()


func _on_close_requested() -> void:
	_quit_app()
