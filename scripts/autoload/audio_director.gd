extends Node
## Sintetiza todos os sons em tempo de execução, sem assets externos.
## O protótipo é procedural também no áudio: passos, impactos, coleta,
## interface, vitória/morte e um drone ambiente contínuo.

const RATE := 22050
const POOL_SIZE := 10

var enabled := true

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _ambient: AudioStreamPlayer
var _ambient_stream: AudioStreamWAV
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 90210


func _ensure_pool() -> void:
	if not _pool.is_empty():
		return
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_pool.append(player)
	_ambient = AudioStreamPlayer.new()
	_ambient.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ambient)


# --- API -------------------------------------------------------------------

func play(id: String, volume_db: float = -10.0, pitch: float = 1.0) -> void:
	if not enabled:
		return
	var stream := _get_stream(id)
	if stream == null:
		return
	_ensure_pool()
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func play_step(in_water: bool) -> void:
	if in_water:
		play("step_water", -19.0, _rng.randf_range(0.88, 1.10))
	else:
		play("step_%d" % _rng.randi_range(0, 2), -15.0, _rng.randf_range(0.90, 1.12))


func start_ambient() -> void:
	_ensure_pool()
	if _ambient_stream == null:
		_ambient_stream = _build_ambient()
	_ambient.stream = _ambient_stream
	_ambient.volume_db = -23.0
	if enabled and not _ambient.playing:
		_ambient.play()


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		if _ambient != null:
			_ambient.stop()
		for player in _pool:
			player.stop()
	else:
		start_ambient()


func has_stream(id: String) -> bool:
	return _get_stream(id) != null


## Usado por AudioStreamPlayer3D (por exemplo, o ronco do Seeker).
func stream_for(id: String) -> AudioStreamWAV:
	return _get_stream(id)


func _exit_tree() -> void:
	if _ambient != null:
		_ambient.stop()
		_ambient.stream = null
	for player in _pool:
		player.stop()
		player.stream = null
	_pool.clear()
	_ambient = null
	_streams.clear()
	_ambient_stream = null


# --- síntese ---------------------------------------------------------------

func _get_stream(id: String) -> AudioStreamWAV:
	if _streams.has(id):
		return _streams[id]
	var stream := _build_stream(id)
	if stream == null:
		return null
	_streams[id] = stream
	return stream


func _build_stream(id: String) -> AudioStreamWAV:
	match id:
		"ui_move":
			return _wav(_tone(0.045, 780.0, 720.0, 0.09, 1))
		"ui_select":
			return _wav(_layer(
				_tone(0.08, 520.0, 520.0, 0.13, 1),
				_tone(0.12, 780.0, 780.0, 0.09, 1), 1.0, 0.045))
		"ui_back":
			return _wav(_tone(0.10, 420.0, 250.0, 0.11, 1))
		"ui_deny":
			return _wav(_layer(
				_tone(0.09, 190.0, 180.0, 0.14, 2),
				_tone(0.09, 160.0, 150.0, 0.10, 2), 1.0, 0.10))
		"step_0":
			return _wav(_mix(_noise(0.10, 0.26, 7.0, 0.42, 11),
				_tone(0.07, 118.0, 82.0, 0.10)))
		"step_1":
			return _wav(_mix(_noise(0.09, 0.23, 8.0, 0.50, 23),
				_tone(0.06, 96.0, 70.0, 0.11)))
		"step_2":
			return _wav(_mix(_noise(0.11, 0.24, 6.0, 0.34, 41),
				_tone(0.07, 132.0, 92.0, 0.09)))
		"step_water":
			return _wav(_mix(_noise(0.20, 0.22, 5.0, 0.16, 57),
				_tone(0.16, 380.0, 140.0, 0.07)))
		"jump":
			return _wav(_tone(0.14, 240.0, 430.0, 0.12, 0, 0.008, 0.09))
		"land":
			return _wav(_mix(_tone(0.16, 110.0, 48.0, 0.28, 0, 0.004, 0.12),
				_noise(0.12, 0.16, 8.0, 0.30, 71)))
		"splash":
			return _wav(_mix(_noise(0.55, 0.34, 4.2, 0.13, 83),
				_tone(0.40, 340.0, 85.0, 0.10)))
		"pickup":
			return _wav(_layer(
				_layer(_tone(0.11, 660.0, 660.0, 0.12, 1), _tone(0.11, 880.0, 880.0, 0.09, 1), 1.0, 0.05),
				_tone(0.14, 1320.0, 1320.0, 0.07, 1), 1.0, 0.10))
		"core":
			return _wav(_layer(
				_layer(_layer(
					_tone(0.90, 440.0, 440.0, 0.16, 0, 0.01, 0.55, 0.30),
					_tone(0.90, 660.0, 660.0, 0.11, 0, 0.01, 0.55, 0.18), 1.0, 0.02),
					_tone(0.90, 880.0, 880.0, 0.08, 0, 0.01, 0.55, 0.10), 1.0, 0.04),
				_tone(0.55, 1320.0, 1320.0, 0.05, 0, 0.01, 0.40), 1.0, 0.11))
		"interact":
			return _wav(_mix(_tone(0.05, 980.0, 900.0, 0.10, 1),
				_noise(0.04, 0.08, 20.0, 0.5, 97)))
		"damage":
			return _wav(_mix(_tone(0.34, 220.0, 65.0, 0.24, 2, 0.005, 0.20),
				_noise(0.26, 0.14, 7.0, 0.10, 113)))
		"save":
			return _wav(_layer(_tone(0.10, 620.0, 620.0, 0.10, 1),
				_tone(0.12, 930.0, 930.0, 0.08, 1), 1.0, 0.08))
		"load":
			return _wav(_layer(_tone(0.10, 930.0, 930.0, 0.10, 1),
				_tone(0.12, 620.0, 620.0, 0.08, 1), 1.0, 0.08))
		"victory":
			var chord := _mix(_mix(
				_tone(1.70, 262.0, 262.0, 0.15, 0, 0.02, 1.10, 0.35),
				_tone(1.70, 392.0, 392.0, 0.11, 0, 0.02, 1.10, 0.20), 1.0),
				_tone(1.70, 523.0, 523.0, 0.08, 0, 0.02, 1.10, 0.12), 1.0)
			var arp := _layer(
				_layer(_layer(
					_tone(0.55, 523.0, 523.0, 0.10, 1),
					_tone(0.55, 659.0, 659.0, 0.09, 1), 1.0, 0.14),
					_tone(0.55, 784.0, 784.0, 0.08, 1), 1.0, 0.28),
				_tone(0.70, 1046.0, 1046.0, 0.06, 1), 1.0, 0.42)
			return _wav(_mix(chord, arp, 1.0))
		"death":
			return _wav(_mix(
				_tone(1.25, 190.0, 48.0, 0.22, 2, 0.01, 0.70),
				_noise(1.10, 0.16, 2.2, 0.08, 131)))
		"machine":
			return _wav(_mix(
				_tone(0.70, 82.0, 110.0, 0.20, 0, 0.03, 0.35, 0.4),
				_tone(0.70, 164.0, 220.0, 0.09, 0, 0.03, 0.35)))
		"seeker_rumble":
			# Loop de 2 s com frequências inteiras para emendar sem clique.
			var base := _tone(2.0, 41.0, 41.0, 0.26, 0, 0.02, 0.02, 0.55)
			var sub := _tone(2.0, 27.5, 27.5, 0.20, 0, 0.02, 0.02, 0.30)
			var grind := _tone(2.0, 82.0, 82.0, 0.05, 1, 0.02, 0.02, 0.10)
			return _wav(_mix(_mix(base, sub), grind), true)
		"seeker_alert":
			return _wav(_mix(
				_tone(0.42, 520.0, 150.0, 0.17, 2, 0.01, 0.24),
				_noise(0.36, 0.13, 4.5, 0.24, 173)))
		"seeker_hit":
			return _wav(_mix(
				_tone(0.36, 132.0, 52.0, 0.32, 2, 0.004, 0.24),
				_noise(0.28, 0.19, 6.0, 0.12, 197)))
		"pistol_shot":
			# Estalo seco + corpo grave + cauda curta de ambiente: um tiro de
			# pistola de verdade, não um zumbido de arma de energia.
			var crack := _noise(0.11, 0.42, 30.0, 0.62, 211)
			var body := _tone(0.20, 190.0, 58.0, 0.30, 2, 0.001, 0.14)
			var tail := _noise(0.46, 0.11, 6.5, 0.16, 307)
			return _wav(_mix(_mix(crack, body), tail))
		"pistol_impact":
			# Impacto surdo de projétil com estilhaço curto.
			return _wav(_mix(
				_tone(0.20, 240.0, 70.0, 0.24, 2, 0.002, 0.15),
				_noise(0.15, 0.18, 14.0, 0.34, 223)))
	return null


func _build_ambient() -> AudioStreamWAV:
	var seconds := 8.0
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var base := sin(TAU * 27.5 * t) * 0.50
		base += sin(TAU * 41.25 * t + 0.6) * 0.26
		base += sin(TAU * 55.0 * t) * 0.16
		var lfo := 0.70 + 0.30 * sin(TAU * t / seconds)
		var shimmer := sin(TAU * 110.0 * t + 0.30 * sin(TAU * 0.25 * t)) * 0.05
		out[i] = (base * lfo + shimmer) * 0.22
	return _wav(out, true)


func _tone(seconds: float, f0: float, f1: float, volume: float, wave: int = 0,
		attack: float = 0.005, release: float = 0.06, harmonics: float = 0.0) -> PackedFloat32Array:
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / maxf(seconds, 0.001)
		var freq := lerpf(f0, f1, k)
		phase += TAU * freq / RATE
		var sample := sin(phase)
		if wave == 1:
			sample = signf(sample) * 0.62
		elif wave == 2:
			sample = (2.0 * fposmod(phase / TAU, 1.0) - 1.0) * 0.72
		sample += sin(phase * 2.0) * harmonics
		var env := minf(1.0, t / maxf(attack, 0.001))
		env *= minf(1.0, (seconds - t) / maxf(release, 0.001))
		out[i] = sample * volume * clampf(env, 0.0, 1.0)
	return out


func _noise(seconds: float, volume: float, decay_rate: float, smoothing: float,
		seed_value: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var filtered := 0.0
	var smooth := clampf(smoothing, 0.01, 1.0)
	for i in n:
		var t := float(i) / RATE
		filtered = lerpf(filtered, rng.randf_range(-1.0, 1.0), smooth)
		var env := exp(-t * decay_rate) * minf(1.0, t / 0.004)
		out[i] = filtered * volume * env
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, gain_b: float = 1.0) -> PackedFloat32Array:
	var n := maxi(a.size(), b.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var value := 0.0
		if i < a.size():
			value += a[i]
		if i < b.size():
			value += b[i] * gain_b
		out[i] = value
	return out


func _layer(base: PackedFloat32Array, add: PackedFloat32Array, gain: float = 1.0,
		offset_seconds: float = 0.0) -> PackedFloat32Array:
	var offset := int(offset_seconds * RATE)
	var n := maxi(base.size(), offset + add.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in base.size():
		out[i] = base[i]
	for i in add.size():
		out[offset + i] += add[i] * gain
	return out


func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream
