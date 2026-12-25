class_name Sfx
extends Node
## Plays the sound effects and the music. The files are built by tools/make_audio.py.

const SOUNDS := {
	"warning": preload("res://audio/warning.wav"),
	"warning_truck": preload("res://audio/warning_truck.wav"),
	"plant": preload("res://audio/plant.wav"),
	"crash": preload("res://audio/crash.wav"),
	"hurt": preload("res://audio/hurt.wav"),
	"drink": preload("res://audio/drink.wav"),
	"cleared": preload("res://audio/cleared.wav"),
	"over": preload("res://audio/over.wav"),
	"shout_1": preload("res://audio/shout_1.wav"),
	"shout_2": preload("res://audio/shout_2.wav"),
	"shout_3": preload("res://audio/shout_3.wav"),
	"shout_4": preload("res://audio/shout_4.wav"),
}
const MUSIC := preload("res://audio/music.ogg")
const MUSIC_VOLUME := -14.0

var players := {}
var last_tick := {}
var music: AudioStreamPlayer


func _ready() -> void:
	for sound: String in SOUNDS:
		players[sound] = _add_player(SOUNDS[sound], 0.0)
	music = _add_player(MUSIC, MUSIC_VOLUME)
	(music.stream as AudioStreamOggVorbis).loop = true
	music.play()


func play(sound: String) -> void:
	# The same sound twice in one tick would not be two sounds, just one that is too loud.
	if last_tick.get(sound) == Engine.get_physics_frames():
		return
	last_tick[sound] = Engine.get_physics_frames()
	players[sound].play()


func set_paused(paused: bool) -> void:
	for player: AudioStreamPlayer in get_children():
		player.stream_paused = paused


## Shouts one of the attackers' slogans, unless another one can still be heard.
func shout(index: int) -> void:
	for i in Vehicle.SLOGANS.size():
		if players["shout_%d" % (i + 1)].playing:
			return
	var sound := "shout_%d" % (index + 1)
	players[sound].pitch_scale = randf_range(0.88, 1.08)  # not always the same man
	play(sound)


func _add_player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	player.max_polyphony = 4
	add_child(player)
	return player
