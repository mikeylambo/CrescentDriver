extends Node

## Procedural PCM Audio & Haptics Manager (GDD Section 26).
## Synthesizes distinct kinetic timbres at startup with zero external audio asset dependencies,
## supports Music ducking (-4 dB for 350ms on Parry / Boss Phase Break), and gates controller haptics.

const SAMPLE_RATE := 22050
const DUCK_DB := -4.0
const DUCK_DURATION := 0.35

const PITCH_DRIFT := {"victory": 0.0, "dawn": 0.0, "boss_phase": 0.0, "ui_confirm": 0.01, "ui_back": 0.01, "parry": 0.015,
	"rule_standard": 0.0, "rule_ricochet": 0.0, "rule_afterimage": 0.0, "rule_split": 0.0,
	"mode_hybrid": 0.0, "mode_raw": 0.0, "focus_open": 0.0, "focus_equip": 0.0}
## Second note of each rule's switch sound (Hz), rising through a pentatonic scale.
const RULE_NOTES := {"standard": 783.99, "ricochet": 880.0, "afterimage": 1046.5, "split": 1174.66}

var _streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _music_player: AudioStreamPlayer = null

var duck_timer: float = 0.0
var last_sfx_played: String = ""
var sfx_play_count: int = 0

func _ready() -> void:
	_build_sfx_bank()
	for i in range(10):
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
	# Small per-play pitch drift so rapid repeats (combo hits, UI scrolling) never sound machine-gunned.
	var drift: float = PITCH_DRIFT.get(cue_name, 0.04)
	player.pitch_scale = 1.0 + randf_range(-drift, drift)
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

func play_ko() -> void:
	play_sfx("ko", false)
	trigger_haptic(0.45, 0.40, 0.12)

func play_hurt() -> void:
	play_sfx("hurt", true)
	trigger_haptic(0.40, 0.55, 0.14)

func play_shield_clank() -> void:
	play_sfx("shield_clank", false)
	trigger_haptic(0.20, 0.10, 0.06)

func play_cast_reject() -> void:
	play_sfx("cast_reject", false)

func play_rule_switch(rule: String) -> void:
	play_sfx("rule_" + rule)

func play_mode_switch(mode: String) -> void:
	play_sfx("mode_" + mode)

func play_focus_open() -> void:
	play_sfx("focus_open")

func play_focus_equip() -> void:
	play_sfx("focus_equip")
	trigger_haptic(0.14, 0.0, 0.05)

func play_draw_start() -> void:
	play_sfx("draw_start", false)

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
	# Layered recipes: a noise click for the transient, a pitched body that drops, and soft saturation
	# so impacts have weight instead of reading as test tones.
	_streams["boost"] = _layered({"body": [300.0, 900.0], "dur": 0.16, "amp": 0.30, "noise": 0.30, "noise_hp": true, "click": 0.0})
	_streams["cast_fresh"] = _bell([587.33, 880.0, 1318.5, 1760.0], 0.42, 0.46, 0.6)
	_streams["cast_quick"] = _layered({"body": [700.0, 460.0], "dur": 0.10, "amp": 0.26, "noise": 0.10, "click": 0.4})
	_streams["cast_raw"] = _bell([440.0, 659.25, 987.77, 1318.5], 0.50, 0.46, 1.2)
	_streams["parry"] = _bell([1046.5, 1568.0, 2093.0, 2637.0], 0.55, 0.62, 0.3, 0.6)
	_streams["guard_block"] = _layered({"body": [190.0, 80.0], "dur": 0.14, "amp": 0.42, "noise": 0.25, "click": 0.6, "drive": 2.0})
	_streams["shield_clank"] = _bell([740.0, 1110.0, 1663.0], 0.16, 0.30, 0.0, 0.8)
	_streams["radial_burst"] = _layered({"body": [140.0, 45.0], "dur": 0.42, "amp": 0.46, "noise": 0.35, "click": 0.5, "drive": 2.2, "tone": [659.25, 1046.5]})
	_streams["hit_light"] = _layered({"body": [320.0, 120.0], "dur": 0.09, "amp": 0.40, "noise": 0.35, "click": 0.8, "drive": 1.8})
	_streams["hit_heavy"] = _layered({"body": [210.0, 50.0], "dur": 0.20, "amp": 0.50, "noise": 0.40, "click": 1.0, "drive": 2.6})
	_streams["ko"] = _layered({"body": [180.0, 38.0], "dur": 0.38, "amp": 0.52, "noise": 0.45, "click": 1.0, "drive": 3.0, "tone": [880.0, 1318.5]})
	_streams["hurt"] = _layered({"body": [420.0, 140.0], "dur": 0.22, "amp": 0.44, "noise": 0.30, "click": 0.7, "drive": 2.4, "detune": 0.06})
	_streams["cast_reject"] = _layered({"body": [240.0, 200.0], "dur": 0.12, "amp": 0.22, "noise": 0.05, "click": 0.0, "detune": 0.05})
	_streams["draw_start"] = _layered({"body": [900.0, 1400.0], "dur": 0.07, "amp": 0.12, "noise": 0.15, "noise_hp": true, "click": 0.0})
	_streams["boss_phase"] = _layered({"body": [110.0, 36.0], "dur": 0.9, "amp": 0.50, "noise": 0.30, "click": 1.0, "drive": 2.4, "tone": [220.0, 293.66, 440.0]})
	_streams["victory"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.10, 0.38)
	_streams["dawn"] = _synth_arpeggio([440.0, 554.37, 659.25, 880.0, 1108.73], 0.12, 0.42)
	_streams["ambient_loop"] = _synth_ambient_loop()
	# UI cues: tiny, soft, high, so menus feel responsive without fatigue.
	_streams["ui_move"] = _bell([1760.0], 0.045, 0.12, 0.0)
	_streams["ui_confirm"] = _synth_arpeggio([1046.5, 1568.0], 0.05, 0.22)
	_streams["ui_back"] = _synth_sweep(700.0, 420.0, 0.07, 0.20, 0.0)
	# Rule switch: one shared tick, then a note of its own, so the active rule can be heard.
	for rule in RULE_NOTES:
		_streams["rule_" + rule] = _synth_arpeggio([587.33, RULE_NOTES[rule]], 0.045, 0.20)
	# Hybrid / Raw: same voice, lower than the rules. Up for Hybrid, down for Raw.
	_streams["mode_hybrid"] = _synth_arpeggio([392.0, 587.33], 0.055, 0.22)
	_streams["mode_raw"] = _synth_arpeggio([392.0, 293.66], 0.055, 0.26)
	# Focus drawing: a soft fall as time slows, a bright click-in when the shape is ready.
	_streams["focus_open"] = _synth_sweep(620.0, 230.0, 0.20, 0.20, 0.06)
	_streams["focus_equip"] = _bell([1174.66, 1760.0], 0.22, 0.30, 0.3, 0.5)
	_streams["ui_deny"] = _layered({"body": [200.0, 170.0], "dur": 0.10, "amp": 0.22, "noise": 0.05, "click": 0.0, "detune": 0.05})

## One-shot impact voice. Keys: body [f0, f1] pitch drop, dur, amp, noise (mix), noise_hp (hissy
## noise instead of thuddy), click (transient strength), drive (tanh saturation), tone (bright
## partials ringing over the body), detune (second detuned body for a sour/hurt edge).
func _layered(o: Dictionary) -> AudioStreamWAV:
	var dur: float = o.get("dur", 0.15)
	var n := maxi(1, int(SAMPLE_RATE * dur))
	var f0: float = o["body"][0]
	var f1: float = o["body"][1]
	var amp: float = o.get("amp", 0.4)
	var noise_mix: float = o.get("noise", 0.0)
	var hp: bool = o.get("noise_hp", false)
	var click: float = o.get("click", 0.0)
	var drive: float = o.get("drive", 1.0)
	var tones: Array = o.get("tone", [])
	var detune: float = o.get("detune", 0.0)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var ph := 0.0
	var ph2 := 0.0
	var seed_val := 7919
	var lp := 0.0
	var prev_n := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var freq := f1 + (f0 - f1) * exp(-t * 6.0)
		ph += TAU * freq / float(SAMPLE_RATE)
		ph2 += TAU * freq * (1.0 + detune) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var wn := (float(seed_val) / 1073741824.0) - 1.0
		lp += (wn - lp) * 0.18
		var nz := (wn - prev_n) * 0.7 if hp else lp * 2.2
		prev_n = wn
		var env := minf(1.0, t * 60.0) * pow(1.0 - t, 2.2)
		var body := sin(ph)
		if detune > 0.0:
			body = (body + sin(ph2)) * 0.6
		var v := body * (1.0 - noise_mix) + nz * noise_mix * exp(-t * 5.0)
		v += wn * click * exp(-sec * 260.0)
		var tv := 0.0
		for f in tones:
			tv += sin(TAU * float(f) * sec)
		if tones.size() > 0:
			v += tv / float(tones.size()) * 0.35 * exp(-t * 3.0)
		v = tanh(v * drive) / tanh(drive) if drive > 1.0 else v
		_put(pcm, i, v * env * amp)
	return _make_wav(pcm)

## Struck-metal / glass voice: inharmonic partials with staggered decay. shimmer adds slow vibrato.
func _bell(freqs: Array, dur: float, amp: float, shimmer: float = 0.0, click: float = 0.3) -> AudioStreamWAV:
	var n := maxi(1, int(SAMPLE_RATE * dur))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var seed_val := 4241
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var v := 0.0
		for k in range(freqs.size()):
			var f: float = float(freqs[k]) * (1.0 + 0.004 * shimmer * sin(TAU * 6.0 * sec))
			v += sin(TAU * f * sec) * exp(-t * (3.0 + 2.5 * k)) / (1.0 + 0.4 * k)
			v += 0.25 * sin(TAU * f * 2.76 * sec) * exp(-t * (9.0 + 3.0 * k)) / (1.0 + k)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		v += ((float(seed_val) / 1073741824.0) - 1.0) * click * exp(-sec * 400.0)
		_put(pcm, i, v / maxf(1.0, freqs.size() * 0.7) * minf(1.0, t * 200.0) * amp)
	return _make_wav(pcm)

func _put(pcm: PackedByteArray, i: int, sample: float) -> void:
	var s16 := clampi(int(sample * 32767.0), -32768, 32767)
	pcm[i * 2] = s16 & 0xFF
	pcm[i * 2 + 1] = (s16 >> 8) & 0xFF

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

## 8-second loop: four soft pad chords (Dm - Bb - F - C) over a low heartbeat pulse at 90 BPM.
## Calm enough to sit under combat; the pulse keeps it moving.
func _synth_ambient_loop() -> AudioStreamWAV:
	var dur := 8.0
	var n := int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var chords := [[146.83, 220.0, 293.66, 349.23], [116.54, 233.08, 293.66, 349.23], [174.61, 261.63, 349.23, 440.0], [130.81, 261.63, 329.63, 392.0]]
	var beat := 60.0 / 90.0
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var ci := int(sec / 2.0) % 4
		var local := fmod(sec, 2.0)
		var fade := minf(1.0, local * 3.0) * minf(1.0, (2.0 - local) * 3.0)
		var pad := 0.0
		for f in chords[ci]:
			pad += sin(TAU * float(f) * sec) + 0.2 * sin(TAU * float(f) * 1.003 * sec)
		pad *= 0.045 * fade * (0.8 + 0.2 * sin(TAU * 0.25 * sec))
		var bt := fmod(sec, beat)
		var kick := sin(TAU * (45.0 + 60.0 * exp(-bt * 30.0)) * bt) * exp(-bt * 9.0) * 0.16
		var bass := sin(TAU * float(chords[ci][0]) * 0.5 * sec) * 0.06 * fade
		_put(pcm, i, pad + kick + bass)
	return _make_wav(pcm, true)
