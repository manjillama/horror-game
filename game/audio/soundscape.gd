class_name Soundscape
extends Node
## The "how scared should you be" sound layer. Replaces on-screen warnings:
##   calm   : low drone, no heartbeat
##   uneasy : drone fades, tense layer creeps in (no heartbeat)
##   intense: tense layer loud + the heartbeat = HOLD YOUR BREATH (she is committed to your locker)
## When she stops listening and walks away, the heartbeat stops and the music relaxes.

var player: Player
var ghost: Ghost
var level := 0   # 0 calm, 1 uneasy, 2 intense

var _calm: AudioStreamPlayer
var _tense: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _hb_t := 0.0

const SILENT := -60.0
const CALM_DB := [-12.0, -20.0, -40.0]
const TENSE_DB := [-60.0, -30.0, -14.0]   # kept under the heartbeat so it cuts through
const FADE_DB_PER_SEC := 25.0


func _ready() -> void:
	_calm = _loop_player("res://audio/music_calm.wav")
	_tense = _loop_player("res://audio/music_tense.wav")
	_heart = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://audio/heartbeat.wav"):
		var st: AudioStreamWAV = load("res://audio/heartbeat.wav")
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = st.data.size() / 2
		_heart.stream = st
		_heart.volume_db = SILENT
	add_child(_heart)


func _loop_player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = SILENT
	add_child(p)
	if ResourceLoader.exists(path):
		var st: AudioStreamWAV = load(path)
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = st.data.size() / 2  # 16-bit mono
		p.stream = st
		p.play()
	return p


func _process(delta: float) -> void:
	level = _compute_level()
	_calm.volume_db = move_toward(_calm.volume_db, CALM_DB[level], FADE_DB_PER_SEC * delta)
	_tense.volume_db = move_toward(_tense.volume_db, TENSE_DB[level], FADE_DB_PER_SEC * delta)
	# Heartbeat: one loop, played only while she is committed and listening (the hold-your-breath cue).
	if _heart.stream != null:
		var want_db := 0.0 if level >= 2 else SILENT   # ONLY the hold-your-breath moment
		_heart.volume_db = move_toward(_heart.volume_db, want_db, 40.0 * delta)
		_heart.pitch_scale = 1.15
		if _heart.volume_db > SILENT + 1.0 and not _heart.playing:
			_heart.play()
		elif _heart.volume_db <= SILENT + 1.0 and _heart.playing:
			_heart.stop()


func _compute_level() -> int:
	if ghost == null or not ghost.active:
		return 0
	if player.is_hidden:
		return mini(ghost.locker_threat(player.current_locker()), 2)  # "she saw you" is just intense
	if ghost.state == Ghost.State.HUNT:
		return 2
	var d := ghost.global_position.distance_to(player.global_position)
	if d < 10.0 and ghost.state != Ghost.State.RETREAT:
		return 1
	return 0
