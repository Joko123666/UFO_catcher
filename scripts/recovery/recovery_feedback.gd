extends Node2D

# Short mono samples are synthesized once. No streaming, RNG or physics timers.
const RATE := 22050
const PITCH := [1.25, 1.0, 1.5, 1.68, 0.84, 0.94]
const MINT := Color("70ffe2")
static var sounds := {}
var hum := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var contact := -1
var contact_cooldown := 0.0
var impact_cooldown := 0.0
var lost_contact := 0.0
var progress := 0.0
var center := Vector2.ZERO
var burst := 0.0
var pristine := false
var audio_enabled := DisplayServer.get_name() != "headless"
var pending_playbacks: Array[WeakRef] = []

func _ready() -> void:
	z_index = 36
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if sounds.is_empty():
		sounds = {
			"hum": _sample([132.0], 0.5, 0.0, true),
			"hit": _sample([494.0], 0.085, -160.0),
			"slow": _sample([440.0,330.0], 0.28, -60.0),
			"float": _sample([330.0,494.0], 0.31, 100.0),
			"cargo": _sample([523.25,659.25,784.0], 0.44),
			"perfect": _sample([523.25,659.25,784.0,1046.5], 0.64),
			"upgrade": _sample([392.0,587.33,784.0], 0.32),
			"impact": _sample([112.0], 0.19, -65.0)
		}
	add_child(hum)
	hum.stream = sounds.hum
	for i in 4:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func _exit_tree() -> void:
	reset()


func _play(player: AudioStreamPlayer) -> void:
	player.play()
	# The mixer can retain a stopped voice until its next audio buffer.
	# Weak handles let shutdown observe that buffer without keeping it alive.
	pending_playbacks = pending_playbacks.filter(func(handle): return handle.get_ref() != null)
	if player.has_stream_playback():
		pending_playbacks.append(weakref(player.get_stream_playback()))


func shutdown() -> bool:
	audio_enabled = false
	reset()
	hum.stream = null
	for player in voices: player.stream = null
	var deadline := Time.get_ticks_msec() + 250
	while pending_playbacks.any(func(handle): return handle.get_ref() != null):
		if Time.get_ticks_msec() >= deadline: return false
		await get_tree().process_frame
	pending_playbacks.clear()
	return true

static func _sample(notes: Array, seconds: float, sweep := 0.0, loop := false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	var size := roundi(seconds * RATE)
	var data := PackedByteArray()
	data.resize(size * 2)
	var span := seconds / notes.size()
	for i in size:
		var t := float(i) / RATE
		var n := mini(int(t / span), notes.size()-1)
		var age := t - span * n
		var phase := TAU * age * (float(notes[n]) + 0.5 * sweep * age)
		var envelope := 0.9 + 0.1 * sin(TAU * 4.0 * age) if loop else smoothstep(0.0, 0.014, age) * pow(maxf(0, 1.0 - age / span), 1.55)
		var tone := sin(phase) + 0.20 * sin(phase * 2.0) + 0.07 * sin(phase * 3.0)
		data.encode_s16(i * 2, roundi(tone * envelope * 21000.0))
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = size
	return wav

func cue(key: String, pitch := 1.0) -> void:
	if not audio_enabled: return
	if key == "impact":
		if impact_cooldown > 0: return
		impact_cooldown = 0.14
	var player := voices[voice]
	voice = (voice + 1) % voices.size()
	player.stream = sounds[key]
	match key:
		"hit": player.volume_db = -20.0
		"perfect", "upgrade": player.volume_db = -16.0
		"cargo": player.volume_db = -14.0
		_: player.volume_db = -17.0
	player.pitch_scale = pitch
	_play(player)

func stop_beam() -> void:
	hum.stop()
	contact = -1
	lost_contact = 0.0
	if progress > 0:
		progress = 0.0
		queue_redraw()

func reset() -> void:
	stop_beam()
	for player in voices:
		player.stop()
	burst = 0.0
	contact_cooldown = 0.0
	impact_cooldown = 0.0
	queue_redraw()

func update_beam(delta: float, beam: int, hit: int, mass: float, stable: float, intake: Vector2) -> void:
	contact_cooldown = maxf(0, contact_cooldown - delta)
	# Brief edge misses during a continuous sweep are one audible contact.
	if hit < 0:
		lost_contact += delta
		if beam < 0 or lost_contact >= 0.15: contact = -1
	else:
		if hit != contact and contact_cooldown <= 0.0:
			cue("hit", clampf(1.16 - mass * 0.06, 0.75, 1.1))
			contact_cooldown = 0.25
		lost_contact = 0.0
		contact = hit
	if progress != stable:
		progress = stable
		center = intake
		queue_redraw()
	if not audio_enabled: return
	if stable <= 0 and (beam < 0 or beam >= PITCH.size()):
		if hum.playing:
			hum.volume_db = move_toward(hum.volume_db, -60.0, delta * 480)
			if hum.volume_db <= -59: hum.stop()
		return
	var pitch := 1.55 + stable * 1.35 if stable > 0 else float(PITCH[beam]) * clampf(1.0 - mass * 0.05, 0.7, 1)
	if not hum.playing:
		hum.volume_db = -42
		hum.pitch_scale = pitch
		_play(hum)
	hum.pitch_scale = move_toward(hum.pitch_scale, pitch, delta * 5)
	var level := -21.0 if stable > 0 else (-23.0 if hit >= 0 else -29.0)
	hum.volume_db = move_toward(hum.volume_db, level, delta * 165)

func capture(at: Vector2, intact: bool) -> void:
	stop_beam()
	center = at
	pristine = intact
	burst = 1.0
	cue("cargo", 1.12 if intact else 0.92)
	queue_redraw()

func _process(delta: float) -> void:
	impact_cooldown = maxf(0.0, impact_cooldown - delta)
	if burst > 0:
		burst = maxf(0, burst - delta * 2.1)
		queue_redraw()

func _draw() -> void:
	if progress > 0:
		for i in 10:
			var ray := Vector2.RIGHT.rotated(i * TAU / 10.0 + progress * 1.5)
			var radius := 104.0 - fposmod(progress * 2.0 + i * 0.41, 1.0) * 75.0
			draw_line(center + ray * radius, center + ray * (radius - 12), Color(MINT, progress * 0.8), 3, true)
	if burst <= 0: return
	var color := MINT if pristine else Color.SKY_BLUE
	draw_arc(center, 22 + (1.0 - burst) * 87, 0, TAU, 56, Color(color, burst), 4, true)
	for i in 12:
		var ray := Vector2.RIGHT.rotated(i * TAU / 12.0)
		var p := center + ray * (112 - 70 * burst * burst)
		draw_line(p, p + ray * burst * 18, Color(color, burst), 3, true)
