class_name PresentationAudio
extends RefCounted

# Authoritative audio manager with synthesized procedural sound effects, voice limiting,
# pitch/variant diversity, and dual-deck crossfading music.
# Audio is non-blocking and safe: headless or missing audio drivers fail silently.

const PresentationMusicPlayer = preload("res://presentation/music_player.gd")

const MIX_RATE := 22050
const POOL_SIZE := 16
const MAX_CONCURRENT_VOICES := 10

var players: Array[AudioStreamPlayer] = []
var player_priorities: Array[int] = []
var player_index := 0
var streams: Dictionary = {}
var variant_groups: Dictionary = {}
var last_played: Dictionary = {}
var min_intervals: Dictionary = {
	"pip_click": 0.04, "nibs_swipe": 0.05, "pudding_pulse": 0.12, "biscuit_thump": 0.08,
	"sable_crack": 0.08, "nim_zap": 0.06, "goldie_net": 0.10, "miso_chime": 0.12,
	"bub_clink": 0.08, "bub_hiss": 0.10, "honey_splat": 0.09, "marlow_arc": 0.08,
	"mittens_whistle": 0.10, "duchess_fan": 0.08, "baron_anchor": 0.12, "pebble_bell": 0.14,
	"rust_pop": 0.035, "grain_pop": 0.035, "iron_clang": 0.06, "porcelain_pop": 0.05,
	"slate_pop": 0.04, "moss_pop": 0.04, "sugar_pop": 0.04, "soot_pop": 0.05,
	"frost_shiver": 0.05, "ink_swallow": 0.08, "marble_crash": 0.08, "prism_shimmer": 0.06,
	"burrow_break": 0.20, "bristle_rattle": 0.20, "monarch_fanfare": 0.25,
	"dusk_vanish": 0.18, "matriarch_roar": 0.35, "matriarch_sting": 0.35, "rat_entrance": 0.25,
	"boss_phase": 0.30, "achievement_unlock": 0.25, "daily_reward": 0.25,
	"ui_click": 0.04, "ui_confirm": 0.06, "ui_cancel": 0.06,
	"victory_fanfare": 0.40, "defeat_sting": 0.40, "synergy_chime": 0.18,
	"skin_flourish": 0.08, "pop": 0.03, "leak": 0.15
}

var is_ready := false
var master_volume: float = 0.8
var music_volume: float = 0.65
var sfx_volume: float = 0.85
var master_muted: bool = false
var music_muted: bool = false
var sfx_muted: bool = false

var music_player: PresentationMusicPlayer = null
var _variant_cursor: int = 0
var _voice_limit_drops: int = 0

func _init() -> void:
	music_player = PresentationMusicPlayer.new()
	_synthesize_all_sounds()

func setup(parent_node: Node) -> void:
	if parent_node == null:
		return
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "ClowderSfx_%d" % i
		parent_node.add_child(p)
		players.append(p)
		player_priorities.append(0)
	music_player.setup(parent_node)
	music_player.set_volumes(master_volume, music_volume, master_muted, music_muted)
	is_ready = true

func apply_settings(s: Dictionary) -> void:
	master_volume = clampf(float(s.get("audio_master_volume", s.get("audio_volume", 0.8))), 0.0, 1.0)
	music_volume = clampf(float(s.get("audio_music_volume", 0.65)), 0.0, 1.0)
	sfx_volume = clampf(float(s.get("audio_sfx_volume", 0.85)), 0.0, 1.0)
	master_muted = bool(s.get("audio_master_muted", false))
	music_muted = bool(s.get("audio_music_muted", false))
	sfx_muted = bool(s.get("audio_sfx_muted", false))
	if music_player != null:
		music_player.set_volumes(master_volume, music_volume, master_muted, music_muted)

func effective_sfx_gain() -> float:
	if master_muted or sfx_muted:
		return 0.0
	return clampf(master_volume, 0.0, 1.0) * clampf(sfx_volume, 0.0, 1.0)

func set_music_state(state: String, force: bool = false) -> void:
	if music_player != null:
		music_player.play_state(state, force)

func play_music_for_map(map_id: String) -> void:
	if music_player != null:
		music_player.play_for_map(map_id)

func return_music_from_boss() -> void:
	if music_player != null:
		music_player.return_from_boss()

func tick(delta: float) -> void:
	if music_player != null:
		music_player.tick(delta)

func play_ui(kind: String = "click") -> void:
	match kind:
		"confirm": play("ui_confirm", -2.0, 2)
		"cancel": play("ui_cancel", -2.5, 2)
		_: play("ui_click", -4.0, 2)

func play_achievement() -> void:
	play("achievement_unlock", 0.5, 2)

func play_daily_reward() -> void:
	play("daily_reward", 0.5, 2)

func play_victory() -> void:
	play("victory_fanfare", 1.0, 2)

func play_defeat() -> void:
	play("defeat_sting", 0.5, 2)

func note(event: Dictionary) -> void:
	var kind := str(event.get("type", ""))
	match kind:
		"fire":
			var cat := str(event.get("cat", "")).to_lower()
			match cat:
				"pip": play("pip_click", -3.0, 0)
				"nibs": play("nibs_swipe", -2.0, 0)
				"pudding": play("pudding_pulse", -1.0, 0)
				"biscuit": play("biscuit_thump", 0.0, 0)
				"sable": play("sable_crack", 1.0, 0)
				"nim": play("nim_zap", -1.0, 0)
				"goldie": play("goldie_net", -1.0, 0)
				"miso": play("miso_chime", -1.0, 0)
				"bub": play("bub_clink", -1.0, 0)
				"honey": play("honey_splat", -1.5, 0)
				"marlow": play("marlow_arc", -1.0, 0)
				"mittens": play("mittens_whistle", 0.0, 1)
				"duchess": play("duchess_fan", -2.0, 1)
				"baron": play("baron_anchor", 1.0, 1)
				"pebble": play("pebble_bell", 0.0, 1)
		"frost_pulse":
			play("pudding_pulse", -1.0, 0)
		"slash":
			play("nibs_swipe", -2.0, 0)
		"explosion":
			play("biscuit_thump", 1.0, 1)
		"acid_splash", "acid_pool":
			play("bub_hiss", -1.0, 0)
		"honey_puddle", "honey_slow":
			play("honey_splat", -1.5, 0)
		"synergy":
			play("synergy_chime", -1.0, 1)
		"boss_phase":
			play("boss_phase", 2.5, 2)
		"rat_enter":
			var rat := str(event.get("rat", "")).to_lower()
			if rat == "matriarch":
				play("matriarch_sting", 3.0, 2)
			elif rat == "monarch":
				play("monarch_fanfare", 2.0, 2)
			else:
				play("rat_entrance", 1.5, 2)
			if rat in ["matriarch", "monarch", "dusk", "burrow", "bristle", "ironback_captain"]:
				set_music_state("boss")
		"skin_flourish":
			play("skin_flourish", -9.0, 0)
		"blocked":
			var blk := str(event.get("blocked_by", "")).to_lower()
			match blk:
				"iron": play("iron_clang", 1.0, 1)
				"ink": play("ink_swallow", 0.0, 1)
				"soot": play("soot_pop", 0.0, 1)
				"frost": play("frost_shiver", -1.0, 1)
				"matriarch": play("burrow_break", 1.0, 1)
		"pop":
			var coat := str(event.get("coat", "")).to_lower()
			var unit_type := str(event.get("unit_type", "")).to_lower()
			var is_rat := bool(event.get("is_rat", false)) or unit_type in ["burrow", "bristle", "monarch", "dusk", "matriarch"]
			if is_rat:
				match unit_type:
					"matriarch": play("matriarch_roar", 4.0, 2)
					"monarch": play("monarch_fanfare", 2.0, 2)
					"bristle": play("bristle_rattle", 2.0, 2)
					"dusk": play("dusk_vanish", 1.5, 2)
					_: play("burrow_break", 2.0, 2)
			else:
				match coat:
					"rust": play("rust_pop", -4.0, 0)
					"grain": play("grain_pop", -4.0, 0)
					"iron": play("iron_clang", 0.0, 1)
					"porcelain": play("porcelain_pop", -2.0, 0)
					"slate": play("slate_pop", -4.0, 0)
					"moss": play("moss_pop", -4.0, 0)
					"sugar": play("sugar_pop", -4.0, 0)
					"soot": play("soot_pop", -3.0, 0)
					"frost": play("frost_shiver", -3.0, 0)
					"ink": play("ink_swallow", -2.0, 0)
					"marble": play("marble_crash", -1.0, 1)
					"prism": play("prism_shimmer", -2.0, 0)
					_: play("pop", -4.0, 0)
		"leak":
			play("leak", 2.0, 2)

func active_voice_count() -> int:
	var count := 0
	for p in players:
		if p != null and p.playing:
			count += 1
	return count

func _select_stream(sound_name: String) -> AudioStreamWAV:
	if variant_groups.has(sound_name):
		var arr: Array = variant_groups[sound_name]
		if not arr.is_empty():
			_variant_cursor = (_variant_cursor + 1) % arr.size()
			return arr[_variant_cursor]
	return streams.get(sound_name)

func _pick_player_slot(priority: int) -> int:
	var active := 0
	var free_idx := -1
	var lowest_prio := 999
	var lowest_idx := -1

	for i in range(POOL_SIZE):
		var idx := (player_index + i) % POOL_SIZE
		var p: AudioStreamPlayer = players[idx]
		if p != null and p.playing:
			active += 1
			if player_priorities[idx] < lowest_prio:
				lowest_prio = player_priorities[idx]
				lowest_idx = idx
		elif free_idx == -1:
			free_idx = idx

	if active < MAX_CONCURRENT_VOICES and free_idx != -1:
		player_index = (free_idx + 1) % POOL_SIZE
		return free_idx

	# Voice limit reached: only allow higher-priority cues to steal a lower-priority voice
	if lowest_idx != -1 and priority > lowest_prio:
		player_index = (lowest_idx + 1) % POOL_SIZE
		return lowest_idx

	_voice_limit_drops += 1
	return -1

func play(sound_name: String, volume_db: float = 0.0, priority: int = 0) -> void:
	if not is_ready or players.is_empty():
		return
	var gain := effective_sfx_gain()
	if gain <= 0.0005:
		return
	var stream: AudioStreamWAV = _select_stream(sound_name)
	if stream == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var min_gap: float = min_intervals.get(sound_name, 0.04)
	if now - float(last_played.get(sound_name, -999.0)) < min_gap:
		return

	var slot := _pick_player_slot(priority)
	if slot < 0:
		return
	last_played[sound_name] = now

	var player: AudioStreamPlayer = players[slot]
	if not player.is_inside_tree():
		return
	player_priorities[slot] = priority
	player.stream = stream
	# Slight dynamic attenuation when many voices are active to prevent bus clipping
	var active := active_voice_count()
	var crowd_trim_db := -0.45 * float(maxi(0, active - 3))
	player.volume_db = volume_db + crowd_trim_db + linear_to_db(gain)
	var pitch_jitter := 0.07 if priority == 0 else 0.03
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()

func _synthesize_all_sounds() -> void:
	# Group 1 Cats (with variant pools for high-frequency attacks)
	streams["pip_click"] = _build_sound(0.025, func(t: float, _d: float) -> float:
		var env: float = exp(-t * 220.0)
		return (sin(TAU * 3400.0 * t) * 0.7 + sin(TAU * 1900.0 * t) * 0.3) * env
	)
	var pip_v2 := _build_sound(0.024, func(t: float, _d: float) -> float:
		var env: float = exp(-t * 235.0)
		return (sin(TAU * 3650.0 * t) * 0.65 + sin(TAU * 2050.0 * t) * 0.35) * env
	)
	var pip_v3 := _build_sound(0.026, func(t: float, _d: float) -> float:
		var env: float = exp(-t * 210.0)
		return (sin(TAU * 3150.0 * t) * 0.75 + sin(TAU * 1750.0 * t) * 0.25) * env
	)
	variant_groups["pip_click"] = [streams["pip_click"], pip_v2, pip_v3]

	streams["nibs_swipe"] = _build_sound(0.075, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		var freq: float = lerpf(1800.0, 500.0, t / d)
		return (randf_range(-1.0, 1.0) * 0.65 + sin(TAU * freq * t) * 0.35) * env
	)
	var nibs_v2 := _build_sound(0.07, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		var freq: float = lerpf(2100.0, 620.0, t / d)
		return (randf_range(-1.0, 1.0) * 0.60 + sin(TAU * freq * t) * 0.40) * env
	)
	variant_groups["nibs_swipe"] = [streams["nibs_swipe"], nibs_v2]

	streams["pudding_pulse"] = _build_sound(0.18, func(t: float, d: float) -> float:
		var env: float = exp(-t * 18.0) * (1.0 - t / d)
		return (sin(TAU * 880.0 * t) * 0.45 + sin(TAU * 1320.0 * t) * 0.35 + randf_range(-1.0, 1.0) * 0.20 * exp(-t * 30.0)) * env
	)
	streams["biscuit_thump"] = _build_sound(0.15, func(t: float, d: float) -> float:
		var punch: float = sin(TAU * 85.0 * t) * exp(-t * 32.0)
		var rumble: float = randf_range(-1.0, 1.0) * (1.0 - t / d) * exp(-t * 16.0) * 0.4
		return punch * 0.7 + rumble * 0.3
	)

	# Group 2 Cats
	streams["sable_crack"] = _build_sound(0.12, func(t: float, d: float) -> float:
		var impulse: float = sin(TAU * 1400.0 * t) * exp(-t * 45.0)
		var snap: float = randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.5
		var tail: float = sin(TAU * 180.0 * t) * (1.0 - t / d) * exp(-t * 18.0) * 0.3
		return impulse * 0.6 + snap + tail
	)
	streams["nim_zap"] = _build_sound(0.09, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d)
		var buzz: float = sin(TAU * 720.0 * t) * 0.5 + sin(TAU * 1440.0 * t) * 0.3
		var crackle: float = (1.0 if randf() > 0.6 else -1.0) * 0.4
		return (buzz + crackle) * env
	)
	streams["goldie_net"] = _build_sound(0.10, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		var woosh: float = randf_range(-1.0, 1.0) * env * 0.6
		var clink: float = sin(TAU * 2200.0 * t) * exp(-t * 30.0) * 0.4
		return woosh + clink
	)
	streams["miso_chime"] = _build_sound(0.16, func(t: float, d: float) -> float:
		var env: float = exp(-t * 12.0) * (1.0 - t / d)
		var chime: float = sin(TAU * 1046.5 * t) * 0.5 + sin(TAU * 1568.0 * t) * 0.35 + sin(TAU * 2093.0 * t) * 0.15
		return chime * env
	)
	streams["bub_clink"] = _build_sound(0.10, func(t: float, d: float) -> float:
		var env: float = exp(-t * 28.0) * (1.0 - t / d)
		return (sin(TAU * 1900.0 * t) * 0.55 + sin(TAU * 2850.0 * t) * 0.30 + randf_range(-1.0, 1.0) * 0.15) * env
	)
	streams["bub_hiss"] = _build_sound(0.20, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d)) * exp(-t * 5.0)
		var fizz: float = randf_range(-1.0, 1.0) * 0.65
		var bubble: float = sin(TAU * (180.0 + 120.0 * t / d) * t) * 0.35
		return (fizz + bubble) * env
	)
	streams["honey_splat"] = _build_sound(0.14, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d)) * exp(-t * 9.0)
		var gloop: float = sin(TAU * lerpf(320.0, 140.0, t / d) * t) * 0.65
		var pop_tail: float = sin(TAU * 520.0 * t) * exp(-t * 28.0) * 0.35
		return (gloop + pop_tail) * env
	)
	streams["marlow_arc"] = _build_sound(0.11, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d)) * (1.0 - t / d)
		var whoosh: float = sin(TAU * lerpf(620.0, 380.0, t / d) * t) * 0.55
		var air: float = randf_range(-1.0, 1.0) * 0.35
		return (whoosh + air) * env
	)

	# Group 4 Heroes
	streams["mittens_whistle"] = _build_sound(0.08, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		return sin(TAU * 2800.0 * t) * env * 0.8
	)
	streams["duchess_fan"] = _build_sound(0.06, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		return randf_range(-1.0, 1.0) * env * 0.5 + sin(TAU * 1600.0 * t) * exp(-t * 50.0) * 0.5
	)
	streams["baron_anchor"] = _build_sound(0.18, func(t: float, d: float) -> float:
		var sub: float = sin(TAU * 55.0 * t) * (1.0 - t / d)
		var rattle: float = randf_range(-1.0, 1.0) * exp(-t * 20.0) * 0.4
		return sub * 0.7 + rattle * 0.3
	)
	streams["pebble_bell"] = _build_sound(0.24, func(t: float, d: float) -> float:
		var env: float = exp(-t * 8.0) * (1.0 - t / d)
		var bell: float = sin(TAU * 659.25 * t) * 0.6 + sin(TAU * 1318.5 * t) * 0.3 + sin(TAU * 1977.7 * t) * 0.1
		return bell * env
	)

	# Group 1 Mice (with pop variants)
	streams["rust_pop"] = _build_sound(0.045, func(t: float, d: float) -> float:
		return sin(TAU * lerpf(220.0, 80.0, t / d) * t) * (1.0 - t / d)
	)
	var rust_v2 := _build_sound(0.042, func(t: float, d: float) -> float:
		return sin(TAU * lerpf(260.0, 95.0, t / d) * t) * (1.0 - t / d)
	)
	var rust_v3 := _build_sound(0.048, func(t: float, d: float) -> float:
		return sin(TAU * lerpf(195.0, 72.0, t / d) * t) * (1.0 - t / d)
	)
	variant_groups["rust_pop"] = [streams["rust_pop"], rust_v2, rust_v3]
	streams["grain_pop"] = _build_sound(0.045, func(t: float, d: float) -> float:
		return sin(TAU * lerpf(340.0, 140.0, t / d) * t) * (1.0 - t / d)
	)
	streams["iron_clang"] = _build_sound(0.18, func(t: float, _d: float) -> float:
		var env: float = exp(-t * 22.0)
		return (sin(TAU * 1180.0 * t) * 0.5 + sin(TAU * 2420.0 * t) * 0.35 + sin(TAU * 3860.0 * t) * 0.15) * env
	)
	streams["porcelain_pop"] = _build_sound(0.07, func(t: float, d: float) -> float:
		var env: float = exp(-t * 40.0) * (1.0 - t / d)
		return (sin(TAU * lerpf(2600.0, 1200.0, t / d) * t) * 0.7 + randf_range(-1.0, 1.0) * 0.3 * exp(-t * 70.0)) * env
	)

	# Group 2 Mice
	streams["slate_pop"] = _build_sound(0.045, func(t: float, d: float) -> float:
		return sin(TAU * lerpf(200.0, 75.0, t / d) * t) * (1.0 - t / d)
	)
	streams["moss_pop"] = _build_sound(0.045, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d)
		return (sin(TAU * lerpf(280.0, 110.0, t / d) * t) * 0.6 + randf_range(-1.0, 1.0) * 0.4) * env
	)
	streams["sugar_pop"] = _build_sound(0.045, func(t: float, d: float) -> float:
		return (sin(TAU * lerpf(440.0, 220.0, t / d) * t) * 0.7 + sin(TAU * 880.0 * t) * 0.3) * (1.0 - t / d)
	)
	streams["soot_pop"] = _build_sound(0.05, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d)
		return (sin(TAU * 120.0 * t) * 0.4 + randf_range(-1.0, 1.0) * 0.6) * env
	)

	# Group 3 Mice
	streams["frost_shiver"] = _build_sound(0.05, func(t: float, d: float) -> float:
		return (sin(TAU * lerpf(1600.0, 600.0, t / d) * t) * 0.6 + randf_range(-1.0, 1.0) * 0.4) * (1.0 - t / d)
	)
	streams["ink_swallow"] = _build_sound(0.12, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		var gulp: float = sin(TAU * lerpf(180.0, 320.0, t / d) * t)
		return gulp * env
	)
	streams["marble_crash"] = _build_sound(0.18, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d) * exp(-t * 14.0)
		var thud: float = sin(TAU * 90.0 * t) * 0.7
		var grit: float = randf_range(-1.0, 1.0) * 0.3
		return (thud + grit) * env
	)
	streams["prism_shimmer"] = _build_sound(0.14, func(t: float, d: float) -> float:
		var env: float = exp(-t * 16.0) * (1.0 - t / d)
		var chime: float = sin(TAU * 1760.0 * t) * 0.4 + sin(TAU * 2637.0 * t) * 0.35 + sin(TAU * 3520.0 * t) * 0.25
		return chime * env
	)

	# Rats & Bosses
	streams["burrow_break"] = _build_sound(0.22, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d) * exp(-t * 12.0)
		return (sin(TAU * lerpf(65.0, 40.0, t / d) * t) * 0.65 + randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.35) * env
	)
	streams["bristle_rattle"] = _build_sound(0.20, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d) * exp(-t * 10.0)
		var clatter: float = sin(TAU * 340.0 * t) * (1.0 if int(t * 80.0) % 2 == 0 else -1.0) * 0.6
		return clatter * env
	)
	streams["monarch_fanfare"] = _build_sound(0.25, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d)
		var brass: float = sin(TAU * 440.0 * t) * 0.5 + sin(TAU * 660.0 * t) * 0.3 + sin(TAU * 880.0 * t) * 0.2
		return brass * env
	)
	streams["dusk_vanish"] = _build_sound(0.15, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d))
		return randf_range(-1.0, 1.0) * env * 0.7
	)
	streams["matriarch_roar"] = _build_sound(0.35, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d) * exp(-t * 6.0)
		var sub: float = sin(TAU * lerpf(50.0, 28.0, t / d) * t) * 0.7
		var rumble: float = randf_range(-1.0, 1.0) * 0.3
		return (sub + rumble) * env
	)
	streams["rat_entrance"] = _build_sound(0.28, func(t: float, d: float) -> float:
		var env: float = sin(PI * (t / d)) * exp(-t * 4.0)
		var horn: float = sin(TAU * lerpf(110.0, 82.0, t / d) * t) * 0.6 + sin(TAU * 165.0 * t) * 0.25
		var scrape: float = randf_range(-1.0, 1.0) * 0.15
		return (horn + scrape) * env
	)
	streams["matriarch_sting"] = _build_sound(0.42, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d) * exp(-t * 4.5)
		var chord: float = sin(TAU * 73.4 * t) * 0.45 + sin(TAU * 103.8 * t) * 0.35 + sin(TAU * 110.0 * t) * 0.20
		var rumble: float = randf_range(-1.0, 1.0) * exp(-t * 10.0) * 0.25
		return (chord + rumble) * env
	)
	streams["boss_phase"] = _build_sound(0.36, func(t: float, d: float) -> float:
		var env: float = (1.0 - t / d) * exp(-t * 5.0)
		var sweep: float = sin(TAU * lerpf(146.8, 293.7, t / d) * t) * 0.55
		var fifth: float = sin(TAU * 440.0 * t) * 0.30
		var hit: float = randf_range(-1.0, 1.0) * exp(-t * 25.0) * 0.25
		return (sweep + fifth + hit) * env
	)

	# Meta, Rewards & UI Cues
	streams["achievement_unlock"] = _build_sound(0.38, func(t: float, d: float) -> float:
		var step := int(t / (d / 3.0))
		var freqs := [523.25, 659.25, 1046.5]
		var f: float = freqs[mini(step, 2)]
		var local_t := fmod(t, d / 3.0)
		var env: float = exp(-local_t * 12.0) * (1.0 - t / d)
		return (sin(TAU * f * t) * 0.65 + sin(TAU * f * 2.0 * t) * 0.35) * env
	)
	streams["daily_reward"] = _build_sound(0.34, func(t: float, d: float) -> float:
		var step := int(t / (d / 4.0))
		var freqs := [587.33, 739.99, 880.0, 1174.66]
		var f: float = freqs[mini(step, 3)]
		var local_t := fmod(t, d / 4.0)
		var env: float = exp(-local_t * 14.0) * (1.0 - t / d)
		return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 1.5 * t) * 0.25 + sin(TAU * f * 2.0 * t) * 0.15) * env
	)
	streams["synergy_chime"] = _build_sound(0.22, func(t: float, d: float) -> float:
		var env: float = exp(-t * 11.0) * (1.0 - t / d)
		return (sin(TAU * 880.0 * t) * 0.45 + sin(TAU * 1318.5 * t) * 0.35 + sin(TAU * 1760.0 * t) * 0.20) * env
	)
	streams["ui_click"] = _build_sound(0.032, func(t: float, _d: float) -> float:
		var env: float = exp(-t * 160.0)
		return (sin(TAU * 1400.0 * t) * 0.6 + sin(TAU * 2800.0 * t) * 0.4) * env
	)
	streams["ui_confirm"] = _build_sound(0.09, func(t: float, d: float) -> float:
		var f: float = 784.0 if t < d * 0.45 else 1046.5
		var env: float = exp(-t * 28.0) * (1.0 - t / d)
		return sin(TAU * f * t) * env * 0.75
	)
	streams["ui_cancel"] = _build_sound(0.08, func(t: float, d: float) -> float:
		var f: float = 523.25 if t < d * 0.45 else 392.0
		var env: float = exp(-t * 30.0) * (1.0 - t / d)
		return sin(TAU * f * t) * env * 0.7
	)
	streams["victory_fanfare"] = _build_sound(0.55, func(t: float, d: float) -> float:
		var step := int(t / (d / 4.0))
		var freqs := [523.25, 659.25, 783.99, 1046.5]
		var f: float = freqs[mini(step, 3)]
		var env: float = (1.0 - t / d) * exp(-fmod(t, d / 4.0) * 6.0)
		return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.25 + sin(TAU * f * 1.5 * t) * 0.15) * env
	)
	streams["defeat_sting"] = _build_sound(0.48, func(t: float, d: float) -> float:
		var f: float = lerpf(329.63, 196.0, t / d)
		var env: float = (1.0 - t / d) * exp(-t * 4.0)
		return (sin(TAU * f * t) * 0.7 + sin(TAU * f * 0.5 * t) * 0.3) * env
	)
	streams["skin_flourish"] = _build_sound(0.11, func(t: float, d: float) -> float:
		var env: float = exp(-t * 24.0) * (1.0 - t / d)
		return (sin(TAU * 1568.0 * t) * 0.5 + sin(TAU * 2349.0 * t) * 0.5) * env
	)

	# Fallbacks
	streams["pop"] = streams["rust_pop"]
	streams["leak"] = _build_sound(0.20, func(t: float, d: float) -> float:
		return sin(TAU * 60.0 * t) * (1.0 - t / d) * exp(-t * 10.0)
	)

func _build_sound(duration: float, formula: Callable) -> AudioStreamWAV:
	var total_samples := int(duration * MIX_RATE)
	var raw := PackedByteArray()
	raw.resize(total_samples * 2)
	for i in range(total_samples):
		var t := float(i) / float(MIX_RATE)
		var s: float = formula.call(t, duration)
		var val := int(clampf(s, -1.0, 1.0) * 32767.0)
		raw.encode_s16(i * 2, val)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = raw
	return wav

func cleanup() -> void:
	for p in players:
		if p != null:
			p.stop()
			p.stream = null
	players.clear()
	player_priorities.clear()
	streams.clear()
	variant_groups.clear()
	if music_player != null:
		music_player.cleanup()
	is_ready = false
