class_name Game
extends Node2D
## Runs the waves, the scoring and the win/lose state.

enum State { TITLE, PLAYING, WON, OVER }

const MAX_HURT := 15
const VISITOR_COUNT := 36
const BREAK_TIME := 3.5
const PLANT_BONUS := 50
const PERFECT_BONUS := 100  # times the number of perfect blocks in a row
const LONGEST_STREAK := 5
const PERFECTS_PER_VISITOR := 3  # so many perfect blocks bring back one hurt visitor
const WAVE_BONUS := 200
const FLAWLESS_BONUS := 300
const RECOVERED_PER_WAVE := 2
const LAST_WAVE := 10  # holding out this long wins; it also gets no harder after that
const WIN_BONUS := 1000
const ANY_GAMEPAD := -1
## The wave in which each kind of vehicle turns up for the first time.
const FIRST_WAVES := {Vehicle.Kind.CAR: 1, Vehicle.Kind.VAN: 2, Vehicle.Kind.TRUCK: 3, Vehicle.Kind.BIKE: 5}

var save_path := "user://best.cfg"
var state := State.TITLE
var paused := false
var muted := false
var score := 0
var best := 0
var wave := 0
var hurt := 0
var hurt_in_wave := 0  # counts everybody, also those who have recovered since
var recovered := 0
var flawless := false
var stopped := 0
var streak := 0
var perfects := 0
var to_spawn := 0
var spawn_timer := 0.0
var break_timer := 0.0
var shake := 0.0
var end_reason := ""
var end_tip := ""
var is_record := false
var last_approach := -1
var approaches := Market.approaches()

@onready var visitors: Node2D = $Visitors
@onready var mugs: Node2D = $Mugs
@onready var vehicles: Node2D = $Vehicles
@onready var bollard: Bollard = $Bollard
@onready var effects: Effects = $Effects
@onready var sfx: Sfx = $Sfx


func _ready() -> void:
	_register_input()
	_load_save()
	AudioServer.set_bus_mute(0, muted)
	bollard.game = self
	$UI/Hud.game = self
	_fill_visitors()


func _exit_tree() -> void:
	_save_best()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == State.PLAYING:
			_set_paused(true)
		sfx.set_paused(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		sfx.set_paused(paused)


func _load_save() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	# Values of any other type mean that the file is damaged.
	var saved_best: Variant = config.get_value("score", "best", 0)
	if saved_best is int:
		best = saved_best
	var saved_muted: Variant = config.get_value("sound", "muted", false)
	if saved_muted is bool:
		muted = saved_muted


func _register_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"plant": [KEY_SPACE], "start": [KEY_ENTER, KEY_KP_ENTER], "pause": [KEY_ESCAPE, KEY_P],
		"mute": [KEY_M], "fullscreen": [KEY_F11],
	}
	var buttons := {
		"move_left": [JOY_BUTTON_DPAD_LEFT], "move_right": [JOY_BUTTON_DPAD_RIGHT],
		"move_up": [JOY_BUTTON_DPAD_UP], "move_down": [JOY_BUTTON_DPAD_DOWN],
		"plant": [JOY_BUTTON_A], "start": [JOY_BUTTON_START], "pause": [JOY_BUTTON_BACK, JOY_BUTTON_START],
	}
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue  # already done, the scene has been loaded before
		InputMap.add_action(action, 0.2)
		for key: Key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for button: JoyButton in buttons.get(action, []):
			var event := InputEventJoypadButton.new()
			event.device = ANY_GAMEPAD
			event.button_index = button
			InputMap.action_add_event(action, event)
		if action in axes:
			var event := InputEventJoypadMotion.new()
			event.device = ANY_GAMEPAD
			event.axis = axes[action][0]
			event.axis_value = axes[action][1]
			InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start") and (paused or state != State.PLAYING):
		if paused:
			_set_paused(false)
		elif state == State.WON:
			state = State.PLAYING  # go on for as long as you like
		else:
			start_game()
	elif event.is_action_pressed("pause") and state == State.PLAYING:
		_set_paused(not paused)
	elif event.is_action_pressed("mute"):
		muted = not muted
		AudioServer.set_bus_mute(0, muted)
		_save()
	elif event.is_action_pressed("fullscreen"):
		var window := get_window()
		var is_full := window.mode == Window.MODE_FULLSCREEN
		window.mode = Window.MODE_WINDOWED if is_full else Window.MODE_FULLSCREEN


func _set_paused(value: bool) -> void:
	paused = value
	sfx.set_paused(paused)
	for node: Node in [visitors, mugs, vehicles, bollard, effects, $Lights, $Snow]:
		node.process_mode = PROCESS_MODE_DISABLED if paused else PROCESS_MODE_INHERIT


func start_game() -> void:
	for vehicle in vehicles.get_children():
		vehicle.free()
	vehicles.process_mode = PROCESS_MODE_INHERIT
	for mug in mugs.get_children():
		mug.free()
	for visitor in visitors.get_children():
		visitor.free()
	_fill_visitors()
	effects.clear()
	bollard.reset()
	score = 0
	wave = 0
	hurt = 0
	stopped = 0
	streak = 0
	perfects = 0
	is_record = false
	to_spawn = 0
	break_timer = 3.0
	state = State.PLAYING


## Brings the crowd back to full size. Hurt visitors who are still being carried off
## do not count.
func _fill_visitors() -> void:
	var missing := VISITOR_COUNT
	for visitor: Visitor in visitors.get_children():
		if not visitor.is_hurt:
			missing -= 1
	for i in missing:
		var visitor := Visitor.new()
		visitor.game = self
		visitors.add_child(visitor)


func _process(delta: float) -> void:
	if paused:
		return
	shake = move_toward(shake, 0.0, 30.0 * delta)
	position = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	if state == State.PLAYING:
		_run_wave(delta)


func _run_wave(delta: float) -> void:
	if break_timer > 0.0:
		break_timer -= delta
		if break_timer <= 0.0:
			wave += 1
			hurt_in_wave = 0
			to_spawn = wave_size()
			spawn_timer = 0.0
		return
	if to_spawn > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			if _spawn_vehicle():
				to_spawn -= 1
				if wave >= 2 and to_spawn == level() + 1:  # half way through
					_place_mug()
				if hurt > 0 and to_spawn == ceili(level() / 2.0):
					_place_mug(true)
				spawn_timer = (3.2 - level() * 0.15) * randf_range(0.8, 1.2)
			else:
				spawn_timer = 0.1
	elif vehicles.get_child_count() == 0:
		_finish_wave()


## How hard the current wave is.
func level() -> int:
	return mini(wave, LAST_WAVE)


func wave_size() -> int:
	return 2 + level() * 2


func _finish_wave() -> void:
	flawless = hurt_in_wave == 0
	score += WAVE_BONUS + (FLAWLESS_BONUS if flawless else 0)
	recovered = mini(hurt, RECOVERED_PER_WAVE)
	hurt -= recovered
	bollard.repair(30.0)
	_fill_visitors()
	break_timer = BREAK_TIME
	sfx.play("cleared")
	if wave == LAST_WAVE:
		score += WIN_BONUS
		state = State.WON
		is_record = score > best
		_save_best()


## Leaves a mug or a heart somewhere in the lanes, but not right next to the bollard.
func _place_mug(is_heart := false) -> void:
	var mug := Mug.new()
	mug.is_heart = is_heart
	mug.game = self
	mug.position = bollard.position
	var taken := mugs.get_children().map(func(other: Mug) -> Vector2: return other.position)
	while mug.position.distance_to(bollard.position) < 200.0 or mug.position in taken:
		mug.position = Market.node_position(Market.random_cell())
	mugs.add_child(mug)


## Sends in a vehicle from a random side. Returns false if every route is taken at
## the moment.
func _spawn_vehicle() -> bool:
	var kind := _pick_kind()
	var vehicle := Vehicle.new()
	var order := range(approaches.size())
	order.shuffle()
	for index: int in order:
		if index == last_approach:
			continue
		vehicle.setup(self, approaches[index][0], approaches[index][1], kind, level())
		if _route_is_clear(vehicle):
			last_approach = index
			vehicles.add_child(vehicle)
			sfx.shout(vehicle.slogan)
			sfx.play("warning_truck" if kind == Vehicle.Kind.TRUCK else "warning")
			return true
	vehicle.free()
	return false


func _pick_kind() -> Vehicle.Kind:
	var kinds: Array[Vehicle.Kind] = [Vehicle.Kind.CAR]  # twice as common as the others
	for kind: Vehicle.Kind in FIRST_WAVES:
		if wave == FIRST_WAVES[kind] and to_spawn == wave_size():
			return kind  # a new kind leads the way, so that there is time to look at it
		if wave >= FIRST_WAVES[kind]:
			kinds.append(kind)
	return kinds.pick_random()


## Looks ahead along the whole route, so that vehicles do not drive through each other
## on screen.
func _route_is_clear(vehicle: Vehicle) -> bool:
	var gone := vehicle.warning + (Vehicle.RUN_UP + vehicle.exit_distance) / vehicle.speed
	for other: Vehicle in vehicles.get_children():
		var in_parallel_lane := vehicle.heading.dot(other.heading) != 0.0 \
				and vehicle.entry.dot(vehicle.heading.orthogonal()) != other.entry.dot(vehicle.heading.orthogonal())
		if other.wrecked or in_parallel_lane:
			continue
		var seconds := vehicle.warning
		while seconds < gone:
			seconds += 0.05
			var contact := vehicle.bounds_at(seconds).grow(24.0).intersection(other.bounds_at(seconds))
			if contact.intersects(Market.SCREEN):
				return false
	return true


func on_vehicle_stopped(points: int, planted: bool, at: Vector2, perfect := false) -> void:
	if state != State.PLAYING:
		return
	stopped += 1
	if planted:
		points += PLANT_BONUS
	var praise := ""
	if perfect:
		streak = mini(streak + 1, LONGEST_STREAK)
		points += PERFECT_BONUS * streak
		praise = "Perfect! " if streak == 1 else "Perfect x%d! " % streak
		_count_perfect(at)
	score += points
	effects.float_text(at, "%s+%d" % [praise, points], Color("ffd75e") if planted else Color.WHITE)
	shake = 9.0
	sfx.play("crash")


func _count_perfect(at: Vector2) -> void:
	perfects += 1
	if perfects % PERFECTS_PER_VISITOR == 0 and hurt > 0:
		hurt -= 1
		effects.float_text(at + Vector2(0, 100), "A visitor is back!", Color("7be495"))


func on_visitor_hurt() -> void:
	if state != State.PLAYING:
		return
	hurt += 1
	hurt_in_wave += 1
	sfx.play("hurt")
	if hurt >= MAX_HURT:
		game_over("Too many visitors were hurt.",
			"Be at the arrows before the last one lights up, and look out for gingerbread hearts.")


func game_over(reason: String, tip := "") -> void:
	if state != State.PLAYING:
		return
	state = State.OVER
	vehicles.process_mode = PROCESS_MODE_DISABLED  # nobody else gets hurt
	end_reason = reason
	end_tip = tip
	is_record = score > best or (is_record and score == best)
	sfx.play("over")
	_save_best()


func _save_best() -> void:
	if score > best:
		best = score
		_save()


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("score", "best", best)
	config.set_value("sound", "muted", muted)
	config.save(save_path)
