class_name PresentationMusicPlayer
extends RefCounted

# Dual-deck crossfading music player for Clowder: Alley Siege.
# Maps menu, ward/map, and boss states to original loopable Ogg Vorbis tracks.
# Headless-safe: missing audio drivers or unloaded streams fail silently.

const TRACKS: Dictionary = {
	"menu": "res://presentation/audio/music/menu_cozy.ogg",
	"ward_market": "res://presentation/audio/music/ward_market.ogg",
	"ward_rooftops": "res://presentation/audio/music/ward_rooftops.ogg",
	"ward_night": "res://presentation/audio/music/ward_night.ogg",
	"boss": "res://presentation/audio/music/boss_siege.ogg"
}

const CROSSFADE_DURATION: float = 1.2

var player_a: AudioStreamPlayer = null
var player_b: AudioStreamPlayer = null
var active_is_a: bool = true
var current_state: String = ""
var previous_ward_state: String = "ward_market"
var loaded_streams: Dictionary = {}

var master_volume: float = 0.8
var music_volume: float = 0.65
var master_muted: bool = false
var music_muted: bool = false

var fade_elapsed: float = CROSSFADE_DURATION
var fade_active: bool = false
var is_ready: bool = false

func setup(parent_node: Node) -> void:
	if parent_node == null:
		return
	player_a = AudioStreamPlayer.new()
	player_a.name = "ClowderMusicA"
	player_a.volume_db = -80.0
	parent_node.add_child(player_a)

	player_b = AudioStreamPlayer.new()
	player_b.name = "ClowderMusicB"
	player_b.volume_db = -80.0
	parent_node.add_child(player_b)
	is_ready = true

static func state_for_map(map_id: String) -> String:
	var id := map_id.to_lower()
	if id in ["night_onion", "canal_night", "moth_market", "sewer_sluiceways", "the_warren", "cinder_lane"]:
		return "ward_night"
	if id in ["rooftop_crossing", "winter_rooftops", "harbor_docks_tide", "chimney_step", "canopy_cross", "glassfoot_bridge", "salt_steps"]:
		return "ward_rooftops"
	return "ward_market"

func _load_track(state: String) -> AudioStream:
	if loaded_streams.has(state):
		return loaded_streams[state]
	var path: String = str(TRACKS.get(state, ""))
	if path.is_empty():
		return null
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = ResourceLoader.load(path) as AudioStream
	if stream == null and FileAccess.file_exists(path):
		var ogg := AudioStreamOggVorbis.load_from_file(path)
		if ogg != null:
			stream = ogg
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	if stream != null:
		loaded_streams[state] = stream
	return stream

func effective_linear_gain() -> float:
	if master_muted or music_muted:
		return 0.0
	return clampf(master_volume, 0.0, 1.0) * clampf(music_volume, 0.0, 1.0)

func set_volumes(p_master: float, p_music: float, p_master_muted: bool, p_music_muted: bool) -> void:
	master_volume = clampf(p_master, 0.0, 1.0)
	music_volume = clampf(p_music, 0.0, 1.0)
	master_muted = p_master_muted
	music_muted = p_music_muted
	_apply_current_volumes()

func play_state(state: String, force: bool = false) -> void:
	var target_state := state if TRACKS.has(state) else "ward_market"
	if target_state.begins_with("ward_"):
		previous_ward_state = target_state
	if not force and target_state == current_state:
		return
	current_state = target_state
	if not is_ready or player_a == null or player_b == null:
		return
	var stream := _load_track(target_state)
	if stream == null:
		return

	var incoming := player_b if active_is_a else player_a
	active_is_a = not active_is_a

	incoming.stream = stream
	incoming.volume_db = -80.0
	if incoming.is_inside_tree() and DisplayServer.get_name() != "headless":
		incoming.play()

	fade_elapsed = 0.0
	fade_active = true
	_apply_current_volumes()

func play_for_map(map_id: String) -> void:
	play_state(state_for_map(map_id))

func return_from_boss() -> void:
	play_state(previous_ward_state)

func tick(delta: float) -> void:
	if not is_ready or not fade_active:
		return
	fade_elapsed += maxf(delta, 0.0)
	if fade_elapsed >= CROSSFADE_DURATION:
		fade_elapsed = CROSSFADE_DURATION
		fade_active = false
		var outgoing := player_b if active_is_a else player_a
		if outgoing != null and outgoing.playing:
			outgoing.stop()
	_apply_current_volumes()

func _apply_current_volumes() -> void:
	if not is_ready or player_a == null or player_b == null:
		return
	var base_gain := effective_linear_gain() * 0.55 # Music sits warmly under SFX
	var t := clampf(fade_elapsed / CROSSFADE_DURATION, 0.0, 1.0) if fade_active else 1.0
	var incoming := player_a if active_is_a else player_b
	var outgoing := player_b if active_is_a else player_a

	var in_gain := base_gain * t
	var out_gain := base_gain * (1.0 - t)

	incoming.volume_db = linear_to_db(in_gain) if in_gain > 0.0005 else -80.0
	outgoing.volume_db = linear_to_db(out_gain) if (fade_active and out_gain > 0.0005) else -80.0

func cleanup() -> void:
	fade_active = false
	if player_a != null:
		player_a.stop()
		player_a.stream = null
		player_a = null
	if player_b != null:
		player_b.stop()
		player_b.stream = null
		player_b = null
	loaded_streams.clear()
	is_ready = false
