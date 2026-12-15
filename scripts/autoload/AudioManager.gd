extends Node

## Procedural PCM Audio & Haptics Manager (GDD Section 26).
## Synthesizes distinct kinetic timbres at startup with zero external audio asset dependencies,
## supports Music ducking (-4 dB for 350ms on Parry / Boss Phase Break), and gates controller haptics.

const SAMPLE_RATE := 22050
const DUCK_DB := -4.0
const DUCK_DURATION := 0.35

var _streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _music_player: AudioStreamPlayer = null

var duck_timer: float = 0.0
var last_sfx_played: String = ""
var sfx_play_count: int = 0

func _ready() -> void:
	_build_sfx_bank()
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SfxVoice%d" % i
		add_child(p)
		_sfx_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "AmbientPulsePlayer"
	_music_player.stream = _streams.get("ambient_loop")
	add_child(_music_player)
	_apply_volumes()

func _process(delta: float) -> void:
	if duck_timer > 0.0:
		duck_timer = maxf(0.0, duck_timer - delta)
		_apply_volumes()

func _apply_volumes() -> void:
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	var sfx_vol: float = float(gs.sfx_volume) if gs != null and "sfx_volume" in gs else 0.8
	var mus_vol: float = float(gs.music_volume) if gs != null and "music_volume" in gs else 0.45
	var sfx_db := -80.0 if sfx_vol <= 0.01 else linear_to_db(clampf(sfx_vol, 0.01, 1.0))
	var mus_db := -80.0 if mus_vol <= 0.01 else linear_to_db(clampf(mus_vol, 0.01, 1.0))
	if duck_timer > 0.0 and mus_vol > 0.01:
		mus_db += DUCK_DB
	for p in _sfx_players:
		p.volume_db = sfx_db
	if _music_player != null:
		_music_player.volume_db = mus_db

func start_ambient_music() -> void:
	_apply_volumes()
	if _music_player != null and _music_player.stream != null and not _music_player.playing:
		_music_player.play()

func stop_ambient_music() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()

func play_sfx(cue_name: String, duck_music: bool = false) -> void:
	last_sfx_played = cue_name
	sfx_play_count += 1
	if duck_music:
		duck_timer = DUCK_DURATION
	_apply_volumes()
	if not _streams.has(cue_name) or _sfx_players.is_empty():
		return
	var player := _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor += 1
	player.stream = _streams[cue_name]
	if player.is_inside_tree():
		player.play()

func play_boost() -> void:
	play_sfx("boost", false)
	trigger_haptic(0.20, 0.08, 0.08)

func play_cast(is_fresh: bool, is_raw: bool = false) -> void:
	if is_raw:
		play_sfx("cast_raw", false)
	elif is_fresh:
		play_sfx("cast_fresh", false)
	else:
		play_sfx("cast_quick", false)
	trigger_haptic(0.18 if is_fresh else 0.10, 0.12 if is_raw else 0.0, 0.07)

func play_parry() -> void:
	play_sfx("parry", true)
	trigger_haptic(0.55, 0.45, 0.14)

func play_guard_block() -> void:
	play_sfx("guard_block", false)
	trigger_haptic(0.25, 0.20, 0.08)

func play_radial_burst() -> void:
	play_sfx("radial_burst", false)
	trigger_haptic(0.45, 0.60, 0.16)

func play_hit(heavy: bool = false) -> void:
	play_sfx("hit_heavy" if heavy else "hit_light", false)
	trigger_haptic(0.35 if heavy else 0.15, 0.30 if heavy else 0.08, 0.09)

func play_boss_phase_break() -> void:
	play_sfx("boss_phase", true)
	trigger_haptic(0.50, 0.70, 0.22)

func play_victory(is_dawn: bool = false) -> void:
	play_sfx("dawn" if is_dawn else "victory", false)
	trigger_haptic(0.35, 0.35, 0.24)

func trigger_haptic(weak: float, strong: float, duration: float, device: int = -1) -> void:
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null:
		if "haptics_enabled" in gs and not bool(gs.haptics_enabled):
			return
		if "reduce_shake" in gs and bool(gs.reduce_shake):
			weak *= 0.35
			strong *= 0.35
	var pads := Input.get_connected_joypads()
	if pads.size() > 0:
		var target_dev: int = device if device >= 0 else int(pads[0])
		Input.start_joy_vibration(target_dev, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)

func has_cue(cue_name: String) -> bool:
	return _streams.has(cue_name)

func _build_sfx_bank() -> void:
	_streams["boost"] = _synth_sweep(260.0, 780.0, 0.14, 0.35, 0.22)
	_streams["cast_fresh"] = _synth_chord([587.33, 880.0, 1318.5], 0.16, 0.38)
	_streams["cast_quick"] = _synth_sweep(640.0, 420.0, 0.09, 0.28, 0.05)
	_streams["cast_raw"] = _synth_chord([440.0, 659.25, 987.77, 1318.5], 0.22, 0.42)
	_streams["parry"] = _synth_chord([880.0, 1318.5, 1760.0], 0.26, 0.48)
	_streams["guard_block"] = _synth_sweep(180.0, 75.0, 0.12, 0.42, 0.12)
	_streams["radial_burst"] = _synth_chord([110.0, 220.0, 659.25, 1046.5], 0.28, 0.48)
	_streams["hit_light"] = _synth_sweep(340.0, 140.0, 0.08, 0.32, 0.18)
	_streams["hit_heavy"] = _synth_sweep(220.0, 65.0, 0.16, 0.46, 0.25)
	_streams["boss_phase"] = _synth_chord([146.83, 220.0, 293.66, 440.0], 0.42, 0.46)
	_streams["victory"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.10, 0.38)
	_streams["dawn"] = _synth_arpeggio([440.0, 554.37, 659.25, 880.0, 1108.73], 0.12, 0.42)
	_streams["ambient_loop"] = _synth_ambient_loop()
	# Menu UI: short, quiet, pitched so move < confirm and back falls.
	_streams["ui_move"] = _synth_sweep(1250.0, 1500.0, 0.035, 0.16, 0.0)
	_streams["ui_confirm"] = _synth_chord([880.0, 1318.5], 0.10, 0.26)
	_streams["ui_back"] = _synth_sweep(700.0, 420.0, 0.07, 0.20, 0.0)
	_streams["ui_deny"] = _synth_sweep(200.0, 160.0, 0.09, 0.26, 0.10)

func _make_wav(pcm: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = pcm.size() >> 1
	return wav

func _synth_sweep(f0: float, f1: float, dur: float, amp: float, noise_mix: float = 0.0) -> AudioStreamWAV:
	var n := maxi(1, int(SAMPLE_RATE * dur))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var phase := 0.0
	var seed_val := 1337
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var nsample := (float(seed_val) / 1073741824.0) - 1.0
		var sample := (sin(phase) * (1.0 - noise_mix) + nsample * noise_mix) * env * amp
		var s16 := clampi(int(sample * 32767.0), -32768, 32767)
		pcm[i * 2] = s16 & 0xFF
		pcm[i * 2 + 1] = (s16 >> 8) & 0xFF
	return _make_wav(pcm)

func _synth_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := maxi(1, int(SAMPLE_RATE * dur))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var inv_cnt := 1.0 / maxf(1.0, float(freqs.size()))
	for i in range(n):
		var t := float(i) / float(n)
		var env := minf(1.0, t * 25.0) * exp(-t * 4.5)
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * (float(i) / float(SAMPLE_RATE)))
		var s16 := clampi(int(v * inv_cnt * env * amp * 32767.0), -32768, 32767)
		pcm[i * 2] = s16 & 0xFF
		pcm[i * 2 + 1] = (s16 >> 8) & 0xFF
	return _make_wav(pcm)

func _synth_arpeggio(freqs: Array, step_dur: float, amp: float) -> AudioStreamWAV:
	var step_n := maxi(1, int(SAMPLE_RATE * step_dur))
	var total_n := step_n * freqs.size()
	var pcm := PackedByteArray()
	pcm.resize(total_n * 2)
	for s in range(freqs.size()):
		var freq := float(freqs[s])
		for i in range(step_n):
			var idx := s * step_n + i
			var t := float(i) / float(step_n)
			var env := minf(1.0, t * 18.0) * (1.0 - t * 0.65)
			var v := (sin(TAU * freq * (float(i) / float(SAMPLE_RATE))) + 0.35 * sin(TAU * freq * 2.0 * (float(i) / float(SAMPLE_RATE)))) * env * amp
			var s16 := clampi(int(v * 32767.0), -32768, 32767)
			pcm[idx * 2] = s16 & 0xFF
			pcm[idx * 2 + 1] = (s16 >> 8) & 0xFF
	return _make_wav(pcm)

func _synth_ambient_loop() -> AudioStreamWAV:
	var dur := 2.0
	var n := int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var pulse := 0.65 + 0.35 * sin(TAU * 0.5 * sec)
		var v := (0.55 * sin(TAU * 110.0 * sec) + 0.30 * sin(TAU * 165.0 * sec) + 0.15 * sin(TAU * 220.0 * sec)) * pulse * 0.14
		var s16 := clampi(int(v * 32767.0), -32768, 32767)
		pcm[i * 2] = s16 & 0xFF
		pcm[i * 2 + 1] = (s16 >> 8) & 0xFF
	return _make_wav(pcm, true)
