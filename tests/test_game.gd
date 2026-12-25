extends SceneTree
## Automated checks of the game rules. Run from the project folder with
##     godot --headless --fixed-fps 60 --script tests/test_game.gd
## The exit code is 1 if anything fails. Uses its own save file, never the player's.
## Runs are repeatable. Add "-- 7" to the command to try other random numbers.

const SAVE := "user://test_best.cfg"
const CAR := Vehicle.Kind.CAR
const VAN := Vehicle.Kind.VAN
const TRUCK := Vehicle.Kind.TRUCK
const BIKE := Vehicle.Kind.BIKE

var game: Game
var passed := 0
var failed := 0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	seed(int(arguments[0]) if arguments else 1)
	await _run()


func _run() -> void:
	var tests: Array[Callable] = [
		_test_keyboard, _test_gamepad_on_any_port, _test_movement, _test_planting,
		_test_vehicle_against_bollard, _test_feedback, _test_truck_can_be_caught_again,
		_test_every_entrance_can_be_held, _test_visitors_get_hurt_without_help,
		_test_nobody_ends_up_in_a_wall, _test_visitors_never_get_stuck, _test_visitors_walk_around_the_bollard,
		_test_arrows_count_down, _test_traffic_never_overlaps, _test_driving_into_a_wreck,
		_test_waves, _test_new_kinds_are_announced, _test_wave_with_hurt_visitors,
		_test_healing_does_not_change_the_bonus, _test_mulled_wine, _test_gingerbread_heart,
		_test_planting_too_late, _test_letting_go_too_early, _test_perfect_block,
		_test_planting_too_early_is_not_perfect, _test_tapping_blindly_is_not_perfect,
		_test_perfect_streak, _test_what_ends_a_streak, _test_perfect_blocks_help_visitors,
		_test_late_truck_is_not_perfect, _test_attackers_shout, _test_winning, _test_losing_and_best_score,
		_test_damaged_save_file, _test_pause, _test_sound, _test_restart,
	]
	for test in tests:
		print(test.get_method().trim_prefix("_test_").replace("_", " "))
		await test.call()
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]:
		_key(key, false)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	OS.delay_msec(300)  # lets the sound system finish, which does not run faster than real time
	await _frames(30)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# --- Helpers -----------------------------------------------------------------

func _check(ok: bool, what: String, detail: Variant = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("    FAILED: %s  [%s]" % [what, detail])


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


## Waits until the condition holds. Returns false after the given number of seconds.
func _until(condition: Callable, seconds := 10.0) -> bool:
	for i in int(seconds * 60):
		if condition.call():
			return true
		await physics_frame
	return false


func _load_title(keep_save := false) -> void:
	if game:
		game.free()
	if not keep_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	game = load("res://main.tscn").instantiate()
	game.save_path = SAVE
	root.add_child(game)
	await _frames(3)


## A running game in which no vehicles appear on their own.
func _load_quiet_game(keep_save := false) -> void:
	await _load_title(keep_save)
	game.start_game()
	game.wave = 1
	game.break_timer = 0.0
	game.to_spawn = 1
	game.spawn_timer = INF


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames(2)
	_key(code, false)
	await _frames(2)


func _put_bollard(at: Vector2) -> void:
	game.bollard.position = at
	game.bollard.velocity = Vector2.ZERO


func _send(kind: Vehicle.Kind, approach: int) -> Vehicle:
	var vehicle := Vehicle.new()
	vehicle.setup(game, game.approaches[approach][0], game.approaches[approach][1], kind, 1)
	vehicle.warning = 0.05
	game.vehicles.add_child(vehicle)
	return vehicle


func _seconds_to_impact(vehicle: Vehicle) -> float:
	var gap := (game.bollard.position - vehicle.position).dot(vehicle.heading) - vehicle.size.x / 2 - Bollard.RADIUS
	return gap / vehicle.speed


func _shown_texts() -> Array:
	return game.effects.texts.map(func(text: Dictionary) -> String: return text.text)


func _entrance(approach: int) -> Vector2:
	return game.approaches[approach][0] + game.approaches[approach][1] * 24


func _heard(sound: String) -> bool:
	return sound in game.sfx.last_tick


func _is_walkable(at: Vector2, radius: float) -> bool:
	for block in Market.BLOCKS:
		if at.distance_to(at.clamp(block.position, block.end)) < radius - 0.05:
			return false
	return Market.PLAZA.grow(0.05 - radius).has_point(at)


# --- Controls ----------------------------------------------------------------

func _test_keyboard() -> void:
	for start: Key in [KEY_ENTER, KEY_KP_ENTER]:
		await _load_title()
		_check(game.state == Game.State.TITLE, "opens on the title screen")
		await _tap(start)
		_check(game.state == Game.State.PLAYING, "%s starts the game" % OS.get_keycode_string(start))
	var directions := {
		KEY_W: Vector2.UP, KEY_A: Vector2.LEFT, KEY_S: Vector2.DOWN, KEY_D: Vector2.RIGHT,
		KEY_UP: Vector2.UP, KEY_LEFT: Vector2.LEFT, KEY_DOWN: Vector2.DOWN, KEY_RIGHT: Vector2.RIGHT,
	}
	await _load_quiet_game()
	for key: Key in directions:
		_put_bollard(Vector2(460, 260))
		_key(key, true)
		await _frames(10)
		_key(key, false)
		var moved := game.bollard.position - Vector2(460, 260)
		_check(moved.dot(directions[key]) > 15 and absf(moved.cross(directions[key])) < 0.01,
			"%s moves the bollard" % OS.get_keycode_string(key), moved)
		await _frames(20)


func _test_gamepad_on_any_port() -> void:
	for port: int in [0, 3]:
		await _load_title()
		await _press_button(JOY_BUTTON_START, port)
		_check(game.state == Game.State.PLAYING, "Start starts the game on port %d" % port)
		_put_bollard(Vector2(460, 260))
		var stick := InputEventJoypadMotion.new()
		stick.device = port
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 1.0
		Input.parse_input_event(stick)
		await _frames(10)
		_check(game.bollard.position.x > 475, "stick moves the bollard on port %d" % port)
		stick = stick.duplicate()
		stick.axis_value = 0.0
		Input.parse_input_event(stick)
		for button: JoyButton in [JOY_BUTTON_BACK, JOY_BUTTON_START]:
			await _press_button(button, port)
			_check(game.paused, "button %d pauses on port %d" % [button, port])
			await _press_button(button, port)
			_check(not game.paused, "button %d continues on port %d" % [button, port])
	var directions := {
		JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT,
		JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
	}
	for button: JoyButton in directions:
		_put_bollard(Vector2(460, 260))
		await _press_button(button, 0, 10)
		var moved := game.bollard.position - Vector2(460, 260)
		_check(moved.normalized().is_equal_approx(directions[button]), "D-pad button %d moves the bollard" % button, moved)
		await _frames(20)


func _press_button(button: JoyButton, port: int, duration := 2) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = port
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(duration)


# --- Bollard -----------------------------------------------------------------

func _test_movement() -> void:
	await _load_quiet_game()
	_put_bollard(Vector2(290, 260))
	_key(KEY_D, true)
	await _frames(30)
	_check(is_equal_approx(game.bollard.velocity.length(), Bollard.MAX_SPEED), "reaches top speed")
	_key(KEY_D, false)
	var from := game.bollard.position
	await _frames(20)
	_check(game.bollard.velocity.is_zero_approx() and game.bollard.position.distance_to(from) < 28.0,
		"stops within the free space of a lane", game.bollard.position.distance_to(from))
	_put_bollard(Vector2(515, 230))
	_key(KEY_W, true)
	_key(KEY_D, true)
	await _frames(40)
	_check(game.bollard.velocity.x > 280, "slides along a wall at nearly full diagonal speed", game.bollard.velocity)
	_key(KEY_W, false)
	_key(KEY_D, false)
	var stayed_inside := true
	for i in 200:
		_key([KEY_W, KEY_A, KEY_S, KEY_D].pick_random(), randf() < 0.6)
		if i % 20 == 0:
			game.bollard.velocity = Vector2.from_angle(randf() * TAU) * 800
		for frame in 6:
			await physics_frame
			stayed_inside = stayed_inside and _is_walkable(game.bollard.position, Bollard.RADIUS)
	_check(stayed_inside, "never ends up inside a stall or off the plaza")
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(key, false)


func _test_planting() -> void:
	await _load_quiet_game()
	_key(KEY_SPACE, true)
	await _frames(4)
	_check(not game.bollard.planted, "planting takes a moment")
	await _frames(10)
	_check(game.bollard.planted and _heard("plant"), "holding Space plants")
	var before := game.bollard.position
	_key(KEY_D, true)
	await _frames(20)
	_check(game.bollard.position == before, "a planted bollard does not move")
	_key(KEY_D, false)
	_key(KEY_SPACE, false)
	await _frames(12)
	_check(not game.bollard.planted, "letting go unplants")


func _test_vehicle_against_bollard() -> void:
	# kind, planted, gets stopped, integrity left, points
	var cases := [
		[CAR, true, true, 100.0, 150], [CAR, false, true, 85.0, 100],
		[VAN, true, true, 97.0, 200], [VAN, false, true, 75.0, 150],
		[TRUCK, true, true, 94.0, 300], [TRUCK, false, false, 60.0, 0],
		[BIKE, true, true, 100.0, 200], [BIKE, false, true, 90.0, 150],
	]
	for case: Array in cases:
		await _load_quiet_game()
		_put_bollard(_entrance(2))
		_key(KEY_SPACE, case[1])
		await _frames(12)
		var vehicle := _send(case[0], 2)
		await _until(func() -> bool: return vehicle.wrecked or vehicle.smashed_through)
		var name := "%s %s bollard" % [Vehicle.Kind.keys()[case[0]], "against planted" if case[1] else "against loose"]
		_check(vehicle.wrecked == case[2], name + ": stopped or not", vehicle.wrecked)
		_check(is_equal_approx(game.bollard.integrity, case[3]), name + ": damage", game.bollard.integrity)
		_check(game.score == case[4], name + ": points", game.score)
		_key(KEY_SPACE, false)


func _test_feedback() -> void:
	# kind, planted, texts that have to appear
	var cases := [
		[CAR, true, ["+150"]], [CAR, false, ["+100", "Not planted! -15"]],
		[TRUCK, true, ["+300", "-6"]], [TRUCK, false, ["Not planted! -40"]],
	]
	for case: Array in cases:
		await _load_quiet_game()
		_put_bollard(_entrance(2))
		_key(KEY_SPACE, case[1])
		await _frames(12)
		var vehicle := _send(case[0], 2)
		await _until(func() -> bool: return vehicle.wrecked or vehicle.smashed_through)
		_check(_shown_texts() == case[2], "%s, planted %s, shows %s" % [Vehicle.Kind.keys()[case[0]], case[1], case[2]],
			_shown_texts())
		_check(game.effects.get_child_count() == 1 and _heard("crash"), "debris flies and a crash is heard")
		_key(KEY_SPACE, false)
		await _frames(120)
		_check(game.effects.texts.is_empty() and game.effects.get_child_count() == 0, "and all of it goes away again")


func _test_truck_can_be_caught_again() -> void:
	await _load_quiet_game()
	_put_bollard(_entrance(2))
	var truck := _send(TRUCK, 2)
	await _until(func() -> bool: return truck.smashed_through)
	await _frames(40)
	_check(is_equal_approx(game.bollard.integrity, 60.0), "a loose bollard is only run over once", game.bollard.integrity)
	_check(is_equal_approx(truck.speed, 150.0), "but slows the truck down", truck.speed)
	_put_bollard(Vector2(820, 500))
	_key(KEY_SPACE, true)
	_check(await _until(func() -> bool: return truck.wrecked, 5.0), "planting further down the lane still stops it")
	_key(KEY_SPACE, false)


func _test_every_entrance_can_be_held() -> void:
	_key(KEY_SPACE, true)
	for approach in 8:
		await _load_quiet_game()
		await _frames(300)  # let the visitors spread out
		_put_bollard(_entrance(approach))
		var vehicle := _send(TRUCK, approach)
		await _until(func() -> bool: return vehicle.wrecked)
		_check(vehicle.wrecked and game.hurt == 0, "holding entrance %d protects everybody" % approach, game.hurt)
	_key(KEY_SPACE, false)


# --- Visitors and traffic ----------------------------------------------------

func _test_visitors_get_hurt_without_help() -> void:
	await _load_quiet_game()
	_put_bollard(Vector2(300, 500))
	for visitor: Visitor in game.visitors.get_children():
		visitor.alertness = 0.0
		visitor.position = Vector2(820, 380)
		visitor.pause = INF
	_send(CAR, 2)
	await _until(func() -> bool: return game.state == Game.State.OVER)
	_check(game.hurt == Game.MAX_HURT and _heard("hurt"), "a vehicle in an open lane hurts visitors", game.hurt)
	_check(_heard("over"), "and the end of the game is heard")


func _test_nobody_ends_up_in_a_wall() -> void:
	var inside := 0
	for radius: float in [Visitor.RADIUS, Bollard.RADIUS]:
		for i in 20000:
			var shoved := Market.node_position(Market.random_cell()) + Vector2(randf_range(-110, 110), randf_range(-110, 110))
			inside += int(not _is_walkable(Market.resolve_circle(shoved, radius), radius))
	_check(inside == 0, "not even after a hard shove", inside)


func _test_visitors_never_get_stuck() -> void:
	await _load_title()
	var last := {}
	var still := {}
	var longest := 0
	var outside := 0
	for frame in 3600:
		await physics_frame
		for visitor: Visitor in game.visitors.get_children():
			still[visitor] = still.get(visitor, 0) + 1 if last.get(visitor) == visitor.position else 0
			last[visitor] = visitor.position
			longest = maxi(longest, still[visitor])
			if not _is_walkable(visitor.position, Visitor.RADIUS):
				outside += 1
	# Visitors take breaks of up to 3 seconds.
	_check(longest < 200, "everybody keeps strolling", "%.1f s without a step" % (longest / 60.0))
	_check(outside == 0, "nobody walks through stalls", outside)


func _test_visitors_walk_around_the_bollard() -> void:
	await _load_title()
	game.bollard.position = Vector2(460, 380)
	var start := game.visitors.get_children()
	for i in start.size():
		var visitor: Visitor = start[i]
		visitor.position = Vector2(460 + i % 5 - 2, 330)
		visitor.cell = Vector2i(1, 2)
		visitor.target = Vector2(460, 430)
		visitor.pause = 0.0
	var inside := 0
	var passed_by := {}
	for frame in 600:
		await physics_frame
		for visitor: Visitor in start:
			if visitor.position.distance_to(game.bollard.position) < Visitor.RADIUS + Bollard.RADIUS - 0.05:
				inside += 1
			if visitor.position.y > 415:
				passed_by[visitor] = true
	_check(inside == 0, "nobody walks through the bollard", inside)
	_check(passed_by.size() == start.size(), "but everybody gets past it", passed_by.size())


func _test_arrows_count_down() -> void:
	for kind: Vehicle.Kind in [CAR, VAN, TRUCK]:
		await _load_quiet_game()
		_put_bollard(Vector2(820, 500))
		var vehicle := Vehicle.new()
		vehicle.setup(game, game.approaches[0][0], game.approaches[0][1], kind, 5)
		game.vehicles.add_child(vehicle)
		await _until(func() -> bool: return vehicle.position.y + vehicle.size.x / 2 >= vehicle.entry.y)
		_check(absf(vehicle.age - vehicle.total_time) < 0.06, "%s arrives when all arrows are lit" % Vehicle.Kind.keys()[kind],
			[vehicle.age, vehicle.total_time])


func _test_traffic_never_overlaps() -> void:
	await _load_title()
	game.start_game()
	game.wave = 7
	game.break_timer = 0.01
	game.bollard.process_mode = Node.PROCESS_MODE_DISABLED
	game.bollard.position = Vector2(-5000, 0)
	var overlaps := 0
	var approaches := {}
	while game.wave < 12:
		await physics_frame
		if game.state == Game.State.WON:
			game.state = Game.State.PLAYING
		game.hurt = 0
		var vehicles := game.vehicles.get_children()
		for i in vehicles.size():
			approaches[vehicles[i].entry] = true
			for j in i:
				var shared: Rect2 = vehicles[i].bounds_at(0.0).intersection(vehicles[j].bounds_at(0.0))
				if shared.intersects(Market.SCREEN):
					overlaps += 1
	_check(overlaps == 0, "vehicles never drive through each other", overlaps)
	_check(game.stopped == 0, "vehicles do not crash on their own", game.stopped)
	_check(approaches.size() == 8, "vehicles use every entrance", approaches.size())


func _test_driving_into_a_wreck() -> void:
	await _load_quiet_game()
	_put_bollard(Vector2(300, 500))
	var front := _send(TRUCK, 2)
	await _until(func() -> bool: return front.position.y > 200)
	front._wreck(false, front.position)
	front.wreck_timer = 10.0
	game.streak = 3
	var back := _send(CAR, 2)
	_check(await _until(func() -> bool: return back.wrecked, 5.0), "a car crashes into a wreck in its way")
	_check(back.position.y < front.position.y - 80, "and ends up behind it", back.position)
	_check(game.stopped == 2, "both count as stopped", game.stopped)
	_check(game.streak == 3 and game.score == 350 and _shown_texts()[-1] == "+100", "which has nothing to do with a streak",
		[game.streak, game.score, _shown_texts()])


# --- Course of the game ------------------------------------------------------

func _test_waves() -> void:
	await _load_title()
	game.start_game()
	game.bollard.process_mode = Node.PROCESS_MODE_DISABLED
	game.bollard.position = Vector2(-5000, 0)
	for wave: int in [1, 2, 3]:
		await _until(func() -> bool: return game.wave == wave)
		var seen := {}
		var kinds := {}
		game.bollard.integrity = 50.0
		var score := game.score
		while game.break_timer <= 0.0:
			for vehicle: Vehicle in game.vehicles.get_children():
				seen[vehicle.get_instance_id()] = true
				kinds[vehicle.kind] = true
			game.hurt = 0
			game.hurt_in_wave = 0
			await physics_frame
		_check(seen.size() == 2 + wave * 2, "wave %d sends %d vehicles" % [wave, 2 + wave * 2], seen.size())
		_check((wave >= 2 or not VAN in kinds) and (wave >= 3 or not TRUCK in kinds), "no heavy vehicles too early", kinds)
		_check(game.flawless and game.score == score + 500, "clearing a wave with nobody hurt gives both bonuses",
			game.score - score)
		_check(is_equal_approx(game.bollard.integrity, 80.0), "clearing a wave repairs the bollard", game.bollard.integrity)
		var healthy := game.visitors.get_children().filter(func(visitor: Visitor) -> bool: return not visitor.is_hurt)
		_check(healthy.size() == Game.VISITOR_COUNT, "clearing a wave fills up the crowd", healthy.size())


func _test_new_kinds_are_announced() -> void:
	await _load_quiet_game()
	var hud := game.get_node("UI/Hud")
	for wave in range(1, 13):
		game.wave = wave - 1
		_check((hud.news() != "") == (wave in [1, 2, 3, 5, 10]), "news before wave %d, if there are any" % wave, hud.news())
		game.wave = wave
		game.to_spawn = game.wave_size()
		var leader := game._pick_kind()
		if wave in Game.FIRST_WAVES.values():
			_check(Game.FIRST_WAVES[leader] == wave, "the new kind leads wave %d" % wave, leader)
		game.to_spawn -= 1
		var kinds := {}
		for i in 200:
			kinds[game._pick_kind()] = true
		var expected := [CAR, VAN, TRUCK, BIKE].filter(func(kind: Vehicle.Kind) -> bool: return Game.FIRST_WAVES[kind] <= wave)
		_check(kinds.size() == expected.size() and kinds.has_all(expected), "the rest of wave %d is mixed" % wave, kinds)


func _test_wave_with_hurt_visitors() -> void:
	for case: Array in [[1, 1, 0], [8, 2, 6]]:  # hurt before the end, recovered, still hurt
		await _load_quiet_game()
		for i: int in case[0]:
			game.on_visitor_hurt()
		game.to_spawn = 0
		await _frames(3)
		_check(not game.flawless and game.score == 200 and _heard("cleared"),
			"only the wave bonus with %d hurt" % case[0], game.score)
		_check(game.recovered == case[1] and game.hurt == case[2], "%d of them recover" % case[1],
			[game.recovered, game.hurt])


func _test_healing_does_not_change_the_bonus() -> void:
	for case: Array in [[3, 0, true], [0, 2, false]]:  # hurt before the wave, hurt in it, bonus
		await _load_quiet_game()
		game.hurt = case[0]
		for i: int in case[1]:
			game.on_visitor_hurt()
		game._place_mug(true)
		_put_bollard((game.mugs.get_child(0) as Mug).position)
		await _frames(3)
		game.to_spawn = 0
		await _frames(3)
		_check(game.break_timer > 0.0 and game.flawless == case[2],
			"%d hurt in the wave and some healed: bonus %s" % [case[1], case[2]], game.flawless)
		await _until(func() -> bool: return game.wave == 2)
		_check(game.wave == 2 and game.hurt_in_wave == 0, "and the next wave starts from zero", game.hurt_in_wave)


func _test_mulled_wine() -> void:
	await _load_quiet_game()
	game._place_mug()
	var mug: Mug = game.mugs.get_child(0)
	var is_far := mug.position.distance_to(game.bollard.position) >= 200
	_check(is_far and _is_walkable(mug.position, Bollard.RADIUS), "is within reach, but not too close", mug.position)
	game.bollard.integrity = 50.0
	game.hurt = 5
	_put_bollard(mug.position)
	await _frames(3)
	_check(is_equal_approx(game.bollard.integrity, 75.0) and game.score == 0, "repairs the bollard",
		game.bollard.integrity)
	_check(game.hurt == 5, "but does not heal anybody", game.hurt)
	_check(game.mugs.get_child_count() == 0 and _heard("drink"), "and is empty afterwards")
	game.bollard.integrity = 100.0
	_put_bollard(Bollard.START)
	game._place_mug()
	_put_bollard((game.mugs.get_child(0) as Mug).position)
	await _frames(3)
	_check(game.score == 100, "gives points if there is nothing to repair", game.score)
	_put_bollard(Bollard.START)
	game._place_mug()
	await _frames(60 * 10)
	_check(game.mugs.get_child_count() == 0, "is gone after a while")
	await _load_title()
	game.start_game()
	game.bollard.process_mode = Node.PROCESS_MODE_DISABLED
	game.bollard.position = Vector2(-5000, 0)
	var seen := {1: {}, 2: {}, 3: {}}
	while game.wave < 3 or game.break_timer <= 0.0:
		await physics_frame
		game.hurt = 0
		for each: Mug in game.mugs.get_children():
			if not each.is_heart:
				seen[game.wave][each.get_instance_id()] = true
	_check(seen[1].size() == 0 and seen[2].size() == 1 and seen[3].size() == 1,
		"appears once per wave from wave 2 on", seen)


func _test_gingerbread_heart() -> void:
	await _load_quiet_game()
	var stacked := 0
	for i in 200:
		game._place_mug()
		game._place_mug(true)
		var places := game.mugs.get_children().map(func(mug: Mug) -> Vector2: return mug.position)
		stacked += int(places[0] == places[1])
		for mug in game.mugs.get_children():
			mug.free()
	_check(stacked == 0, "never lies on top of a mug", stacked)
	for case: Array in [[5, 3, 0], [1, 0, 0], [0, 0, 100]]:  # hurt before, hurt after, points
		await _load_quiet_game()
		game.hurt = case[0]
		game.bollard.integrity = 50.0
		game._place_mug(true)
		_put_bollard((game.mugs.get_child(0) as Mug).position)
		await _frames(3)
		_check(game.hurt == case[1] and game.score == case[2], "a heart with %d hurt" % case[0], [game.hurt, game.score])
		_check(is_equal_approx(game.bollard.integrity, 50.0), "does not repair the bollard", game.bollard.integrity)
	for hurt: int in [0, 5]:
		await _load_title()
		game.start_game()
		for visitor in game.visitors.get_children():
			visitor.free()  # so that nobody else gets hurt
		game.bollard.process_mode = Node.PROCESS_MODE_DISABLED
		game.bollard.position = Vector2(-5000, 0)
		game.hurt = hurt
		var hearts := {}
		while game.wave < 2:
			await physics_frame
			for mug: Mug in game.mugs.get_children():
				if mug.is_heart:
					hearts[mug.get_instance_id()] = true
		_check(hearts.size() == mini(hurt, 1), "hearts that appear in a wave with %d hurt" % hurt, hearts.size())


func _test_planting_too_late() -> void:
	for kind: Vehicle.Kind in [CAR, VAN, TRUCK]:
		await _load_quiet_game()
		_put_bollard(_entrance(2))
		_key(KEY_SPACE, true)
		await _until(func() -> bool: return game.bollard.plant_progress > 0.4)
		game.bollard.set_physics_process(false)  # stays half planted
		var vehicle := _send(kind, 2)
		await _until(func() -> bool: return vehicle.wrecked or vehicle.smashed_through)
		var stats: Array = Vehicle.STATS[kind]
		var lost := 100.0 - game.bollard.integrity
		_check(lost > stats[3] and lost < stats[2] * 0.75, "a late block softens the hit, %s" % Vehicle.Kind.keys()[kind], lost)
		_check(vehicle.wrecked == (kind != TRUCK), "but does not stop a truck")
		_check(_shown_texts()[-1] == "Too late! -%d" % roundi(lost), "and says so", _shown_texts())
		_key(KEY_SPACE, false)


func _test_letting_go_too_early() -> void:
	for kind: Vehicle.Kind in [CAR, TRUCK]:
		await _load_quiet_game()
		_put_bollard(_entrance(2))
		await _frames(60)
		_key(KEY_SPACE, true)
		await _until(func() -> bool: return game.bollard.planted)
		_key(KEY_SPACE, false)
		await _until(func() -> bool: return game.bollard.plant_progress < 0.6)
		game.bollard.set_physics_process(false)  # stays half planted
		game.streak = 3
		var vehicle := _send(kind, 2)
		await _until(func() -> bool: return vehicle.wrecked or vehicle.smashed_through)
		_check(game.streak == 0 and (_shown_texts()[-1] as String).begins_with("Not planted!"),
			"letting go too early is neither perfect nor late, %s" % Vehicle.Kind.keys()[kind], [game.streak, _shown_texts()])


func _test_perfect_block() -> void:
	for kind: Vehicle.Kind in [CAR, VAN, TRUCK, BIKE]:
		await _load_quiet_game()
		_put_bollard(_entrance(2))
		game.bollard.integrity = 50.0
		var vehicle := _send(kind, 2)
		await _until(func() -> bool: return _seconds_to_impact(vehicle) < 0.3)
		_key(KEY_SPACE, true)
		await _until(func() -> bool: return vehicle.wrecked)
		var points: int = Vehicle.STATS[kind][4] + 150
		_check(is_equal_approx(game.bollard.integrity, 60.0) and game.score == points,
			"planting in the last moment repairs, %s" % Vehicle.Kind.keys()[kind], [game.bollard.integrity, game.score])
		_key(KEY_SPACE, false)


func _test_planting_too_early_is_not_perfect() -> void:
	await _load_quiet_game()
	_put_bollard(_entrance(2))
	await _frames(60)
	var car := _send(CAR, 2)
	await _until(func() -> bool: return _seconds_to_impact(car) < 0.65)
	_key(KEY_SPACE, true)
	await _until(func() -> bool: return car.wrecked)
	_check(game.streak == 0 and game.score == 150, "planting a little too early is an ordinary block", game.score)
	_key(KEY_SPACE, false)


func _test_tapping_blindly_is_not_perfect() -> void:
	for hold: int in [12, 24, 30]:
		await _load_quiet_game()
		_put_bollard(_entrance(2))
		var vehicle := _send(CAR, 2)
		var frame := 0
		var was_perfect := false
		while not vehicle.wrecked:
			_key(KEY_SPACE, frame % (hold + 3) < hold)
			await _frames(1)
			frame += 1
			was_perfect = was_perfect or (frame > 40 and game.bollard.is_perfect)
		_key(KEY_SPACE, false)
		_check(not was_perfect, "tapping Space over and over, held for %d frames" % hold)


func _test_perfect_streak() -> void:
	await _load_quiet_game()
	var before := 0
	for streak: int in [1, 2, 3, 4, 5, 5]:
		var bonus := 100 * streak
		game.on_vehicle_stopped(100, true, Vector2.ZERO, true)
		_check(game.score - before == 150 + bonus, "perfect in a row is worth +%d" % bonus, game.score - before)
		var praise := "Perfect! +%d" % (150 + bonus) if streak == 1 else "Perfect x%d! +%d" % [streak, 150 + bonus]
		_check(game.effects.texts[-1].text == praise, "which is shown as \"%s\"" % praise, game.effects.texts[-1].text)
		before = game.score


func _test_what_ends_a_streak() -> void:
	for kind: Vehicle.Kind in [CAR, TRUCK]:
		for planted: bool in [false, true]:
			await _load_quiet_game()
			_put_bollard(_entrance(2))
			_key(KEY_SPACE, planted)
			await _frames(60)  # planted for too long to be perfect
			game.streak = 3
			var vehicle := _send(kind, 2)
			await _until(func() -> bool: return vehicle.wrecked or vehicle.smashed_through)
			_check(game.streak == 0, "%s against a bollard that is planted early: %s" % [Vehicle.Kind.keys()[kind], planted],
				game.streak)
			_key(KEY_SPACE, false)


func _test_perfect_blocks_help_visitors() -> void:
	await _load_quiet_game()
	game.hurt = 2
	for expected: int in [2, 2, 1, 1, 1, 0, 0, 0, 0]:
		var before := game.hurt
		game.effects.clear()
		game.on_vehicle_stopped(100, true, Vector2.ZERO, true)
		game.on_vehicle_stopped(100, true, Vector2.ZERO)
		_check(game.hurt == expected, "every third perfect block brings one visitor back", [game.hurt, expected])
		var is_told := game.effects.texts.any(func(text: Dictionary) -> bool: return text.text == "A visitor is back!")
		_check(is_told == (game.hurt < before), "and says so", [is_told, before, game.hurt])


func _test_late_truck_is_not_perfect() -> void:
	await _load_quiet_game()
	_put_bollard(_entrance(2))
	await _frames(60)
	var truck := _send(TRUCK, 2)
	await _until(func() -> bool: return truck.smashed_through)
	_key(KEY_SPACE, true)
	_check(await _until(func() -> bool: return truck.wrecked, 1.0), "planting right after being hit stops the truck")
	_check(game.streak == 0 and game.score == 300, "but is not perfect", game.score)
	_key(KEY_SPACE, false)


func _test_attackers_shout() -> void:
	_check(Sfx.SOUNDS.keys().filter(func(sound: String) -> bool: return "shout" in sound).size() == Vehicle.SLOGANS.size(),
		"every slogan has a voice")
	await _load_quiet_game()
	var heard := {}
	for i in 40:
		for player: AudioStreamPlayer in game.sfx.players.values():
			player.stop()
		for vehicle in game.vehicles.get_children():
			vehicle.free()
		game.sfx.last_tick.clear()
		game._spawn_vehicle()
		var slogan: int = (game.vehicles.get_child(0) as Vehicle).slogan
		heard[slogan] = heard.get(slogan, true) and _heard("shout_%d" % (slogan + 1))
	_check(heard.size() == 4 and not false in heard.values(), "an attacker is heard shouting what the bubble says", heard)
	game.sfx.last_tick.clear()
	game._spawn_vehicle()
	_check(not game.sfx.last_tick.keys().any(func(sound: String) -> bool: return "shout" in sound), "but only one at a time")


func _test_winning() -> void:
	await _load_quiet_game()
	game.wave = Game.LAST_WAVE
	game.to_spawn = 0
	await _frames(3)
	_check(game.state == Game.State.WON and game.score == 1500 and game.best == 1500, "the last wave wins the game", game.score)
	await _frames(300)
	_check(game.state == Game.State.WON and game.wave == Game.LAST_WAVE, "and the market stays safe")
	await _tap(KEY_ENTER)
	_check(game.state == Game.State.PLAYING and game.score == 1500, "Enter goes on with the same score", game.score)
	_check(await _until(func() -> bool: return game.wave == Game.LAST_WAVE + 1 and game.vehicles.get_child_count() > 0),
		"with another wave")
	_check(game.level() == Game.LAST_WAVE, "that is no harder", game.level())
	game.score = game.best
	game.game_over("")
	_check(game.is_record, "a record from winning is still one after losing")
	await _tap(KEY_ENTER)
	game.score = game.best
	game.game_over("")
	_check(not game.is_record, "but not in the next game")


func _test_losing_and_best_score() -> void:
	await _load_quiet_game()
	game.score = 500
	game.bollard.integrity = 10.0
	_put_bollard(_entrance(2))
	_send(CAR, 2)
	_check(await _until(func() -> bool: return game.state == Game.State.OVER), "running out of integrity ends the game")
	_check("Space" in game.end_tip, "with a tip that fits", game.end_tip)
	_check(game.score == 600 and game.best == 600, "points of the last vehicle count", [game.score, game.best])
	await _frames(10)
	_check(game.score == game.best, "nothing is added after the end")
	var straggler := _send(CAR, 4)
	await _frames(60)
	_check(straggler.position.x < 0, "no vehicle drives on after the end", straggler.position)
	_check(game.is_record, "it is announced as a record")
	await _load_quiet_game(true)
	_check(game.best == 600, "the best score survives a restart", game.best)
	game.score = 300
	game.hurt = Game.MAX_HURT - 1
	game.on_visitor_hurt()
	_check(game.state == Game.State.OVER, "too many hurt visitors end the game")
	_check("arrows" in game.end_tip, "with another tip", game.end_tip)
	_check(game.best == 600 and not game.is_record, "a lower score does not replace the best one", game.best)
	await _load_quiet_game(true)
	game.score = 700
	await _load_title(true)
	_check(game.best == 700, "a record is kept when the game is closed half way", game.best)


func _test_damaged_save_file() -> void:
	var contents := [
		"", "[score]\nbest=\"many\"\n", "[score]\nbest=Vector2(1, 2)\n[sound]\nmuted=7\n", "[other]\nx=1\n",
	]
	for content: String in contents:
		var file := FileAccess.open(SAVE, FileAccess.WRITE)
		file.store_string(content)
		file.close()
		await _load_title(true)
		_check(game.best == 0 and not game.muted and game.visitors.get_child_count() == Game.VISITOR_COUNT,
			"starts normally with save file %s" % content.c_escape())
	var half_damaged := FileAccess.open(SAVE, FileAccess.WRITE)
	half_damaged.store_string("[score]\nbest=\"many\"\n[sound]\nmuted=true\n")
	half_damaged.close()
	await _load_title(true)
	_check(game.best == 0 and game.muted, "keeps what is still readable in a damaged save file")


func _test_pause() -> void:
	for key: Key in [KEY_ESCAPE, KEY_P]:
		await _load_quiet_game()
		var car := _send(CAR, 4)
		_key(KEY_D, true)
		await _frames(40)
		await _tap(key)
		var before := _snapshot(car)
		await _frames(60)
		_check(game.paused and _snapshot(car) == before, "%s freezes everything" % OS.get_keycode_string(key))
		await _tap(key)
		await _frames(5)
		_check(not game.paused and _snapshot(car) != before, "%s continues" % OS.get_keycode_string(key))
		_key(KEY_D, false)
	await _tap(KEY_P)
	game.score = 70
	await _tap(KEY_ENTER)
	_check(not game.paused and game.score == 70, "Enter continues as well, without starting over", game.score)

	await _load_quiet_game()
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(game.paused, "switching to another window pauses")
	await _load_title()
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not game.paused, "but not on the title screen")


func _test_sound() -> void:
	await _load_title()
	for sound: String in Sfx.SOUNDS:
		game.sfx.play(sound)
		_check(game.sfx.players[sound].playing, "%s can be heard" % sound)
	await _load_quiet_game()
	game.wave = 3
	var fitting := 0
	for i in 40:
		game.sfx.last_tick.clear()
		game._spawn_vehicle()
		var vehicle: Vehicle = game.vehicles.get_child(0)
		if _heard("warning_truck") == (vehicle.kind == TRUCK) and _heard("warning") == (vehicle.kind != TRUCK):
			fitting += 1
		vehicle.free()
	_check(fitting == 40, "trucks have a warning sound of their own", fitting)

	await _load_title()
	var music := game.sfx.music
	_check(music.playing and (music.stream as AudioStreamOggVorbis).loop, "music plays, and will not end")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(music.stream_paused, "music waits while another window is in front")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not music.stream_paused, "and goes on afterwards")
	await _load_quiet_game()
	game.sfx.play("shout_1")
	await _tap(KEY_ESCAPE)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(game.sfx.music.stream_paused, "music pauses together with the game")
	_check(game.sfx.players["shout_1"].stream_paused, "and so does the shouting")
	await _tap(KEY_ESCAPE)
	_check(not game.sfx.music.stream_paused, "and continues with it")
	game.best = 900
	await _tap(KEY_M)
	_check(game.muted and AudioServer.is_bus_mute(0), "M turns the sound off")
	AudioServer.set_bus_mute(0, false)
	await _load_title(true)
	_check(game.muted and AudioServer.is_bus_mute(0) and game.best == 900, "which is remembered, next to the best score")
	await _tap(KEY_M)
	_check(not game.muted and not AudioServer.is_bus_mute(0), "M turns the sound back on")


func _snapshot(car: Vehicle) -> Array:
	var positions := [car.position, game.bollard.position]
	for visitor: Visitor in game.visitors.get_children():
		positions.append(visitor.position)
	return positions


func _test_restart() -> void:
	await _load_quiet_game()
	_send(TRUCK, 2)
	game._place_mug()
	await _frames(60)
	game.score = 100
	game.stopped = 3
	game.hurt = 4
	game.streak = 3
	game.perfects = 2
	game.bollard.plant_progress = 1.0
	game.bollard.take_hit(1000.0, Vector2.ZERO)
	_check(game.state == Game.State.OVER, "the bollard can crumble")
	await _tap(KEY_ENTER)
	_check(game.state == Game.State.PLAYING, "Enter restarts")
	_check([game.score, game.stopped, game.hurt, game.wave, game.streak, game.perfects] == [0, 0, 0, 0, 0, 0], "with a clean slate")
	_check(game.vehicles.get_child_count() == 0 and game.mugs.get_child_count() == 0, "and an empty market")
	_check(game.bollard.integrity == Bollard.MAX_INTEGRITY and game.bollard.position == Bollard.START
		and game.bollard.plant_progress == 0.0, "and a new bollard")
	_check(game.visitors.get_child_count() == Game.VISITOR_COUNT, "and a full crowd")
	var car := _send(CAR, 4)
	await _frames(60)
	_check(car.position.x > 0, "and vehicles that drive again", car.position)
