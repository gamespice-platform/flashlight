class_name GSFlashlightCrowd
extends Node3D

## The beams of everyone else, cheap for a crowd.
##
## One SpotLight3D per lit player, placed by the game each frame from that player's eye and look direction. Only the nearest `shadow_beams` to the viewer cast shadows, only the nearest `remote_beams` are drawn, and the ranking runs a few times a second, not per frame.

## GameSpice Sim's class that places and ranks the beams. Without it no other player's beam is drawn, and one error says so.
const NATIVE_CLASS := &"GSSimFlashCrowd"
## A subclass overriding one of these gets [method place] called for each player: [method beam_ids] is then empty.
const HOOKS: PackedStringArray = ["place"]

@export var config: GSFlashlightConfig
## How often the nearest beams are ranked, in seconds.
@export var rank_interval: float = 0.25
## Optional GameSpice Audio manager: another player's switch is heard in 3D where they stand.
@export var audio: GSNodeRef

var _beams: Dictionary = {}
var _lit: Dictionary = {}
var _origins: Dictionary = {}
var _viewer := Vector3.ZERO
var _left := 0.0
var _audio: Object = null
var _shadow_count := 0
var _drawn_count := 0
## The native crowd, made with the first beam, and each beam's id in it by key.
var _native: RefCounted = null
var _asked := false
var _places_itself := false
var _ids: Dictionary[Variant, int] = {}


func _ready() -> void:
	if config == null:
		config = GSFlashlightConfig.new()
	if audio != null:
		_audio = audio.resolve_or_null(self, "flashlight")


## Who is lit. A player never seen is created on first call. A change in a player already known clicks at their last placed origin; the first sighting is silent, so joining a server does not click for everyone.
func set_lit(key: Variant, lit: bool) -> void:
	if _lit.has(key) and bool(_lit[key]) != lit:
		GSFlashlightClick.play(_audio, config, lit, _origin_of(key))
	_lit[key] = lit
	if _ids.has(key):
		_native.call(&"set_lit", _ids[key], lit)  # perf-lint: allow dynamic_call optional native class
	if lit and not _beams.has(key):
		var beam := GSFlashlightBeam.make(config, false, config.remote_energy_scale)
		beam.visible = false
		add_child(beam)
		_ask_native()
		_beams[key] = beam
		if _native != null:
			_ids[key] = _native.call(&"add", beam, true, _origins.has(key), _origins.get(key, Vector3.ZERO))  # perf-lint: allow dynamic_call optional native class
		_left = 0.0


func _ask_native() -> void:
	if _asked:
		return
	_asked = true
	_places_itself = GSNativeHooks.overridden(self, GSFlashlightCrowd, HOOKS, "flashlight crowd")
	if ClassDB.class_exists(NATIVE_CLASS):
		_native = ClassDB.instantiate(NATIVE_CLASS)
	else:
		push_error("GameSpice Flashlight needs GameSpice Sim (%s): other players' beams are not drawn." % NATIVE_CLASS)


# Where a player was last placed, by either way of placing them.
func _origin_of(key: Variant) -> Vector3:
	var origin: Vector3 = _origins.get(key, Vector3.ZERO)
	if _ids.has(key):
		origin = _native.call(&"origin_of", _ids[key], origin)  # perf-lint: allow dynamic_call optional native class
	return origin


## Places [param key]'s beam at [param origin] pointing along [param direction].
## A still beam (same origin and direction as the last call) costs no transform write. For many players use [method place_beams].
func place(key: Variant, origin: Vector3, direction: Vector3) -> void:
	_origins[key] = origin
	if _ids.has(key):
		_native.call(&"place", _ids[key], origin, direction)  # perf-lint: allow dynamic_call optional native class


## The native id of each of [param keys]' beams, for [method place_beams]; empty when a subclass overrides [method place], which is then called per player.
## An id stays good until its player is removed. Every key must have been lit once.
func beam_ids(keys: Array) -> PackedInt64Array:  # perf-lint: allow untyped_array keys are the game's own type
	var ids := PackedInt64Array()
	if _native != null and not _places_itself:
		for key: Variant in keys:
			ids.append(int(_ids.get(key, 0)))
	return ids


## [method place] for many beams in one call, by [method beam_ids].
func place_beams(ids: PackedInt64Array, origins: PackedVector3Array, directions: PackedVector3Array) -> void:
	if _native != null:
		_native.call(&"place_many", ids, origins, directions)  # perf-lint: allow dynamic_call optional native class


## Forgets a player who left.
func remove(key: Variant) -> void:
	var beam: SpotLight3D = _beams.get(key, null)
	if beam != null:
		beam.queue_free()
	if _ids.has(key):
		_native.call(&"remove", _ids[key])  # perf-lint: allow dynamic_call optional native class
		_ids.erase(key)
	_beams.erase(key)
	_lit.erase(key)
	_origins.erase(key)


## Forgets every player not in [param keys].
func retain(keys: Array) -> void:
	for key: Variant in _beams.keys():
		if not keys.has(key):
			remove(key)


## Re-applies the config to every beam.
func refresh() -> void:
	for beam: SpotLight3D in _beams.values():
		GSFlashlightBeam.style(beam, config, false, config.remote_energy_scale)


## Where the viewer is (their camera), for the ranking.
func set_viewer(at: Vector3) -> void:
	_viewer = at


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = rank_interval
		rank()


## Ranks the lit beams by distance now: shows the nearest `remote_beams` inside `remote_range`, gives shadows to the nearest `shadow_beams`.
func rank() -> void:
	if _native != null:
		var counts: Vector2i = _native.call(&"rank", _viewer, config.remote_range, config.remote_beams, config.shadow_beams if config.local_shadows() else 0)  # perf-lint: allow dynamic_call optional native class
		_drawn_count = counts.x
		_shadow_count = counts.y


func describe() -> Dictionary:
	return {"tracked": _beams.size(), "drawn": _drawn_count, "shadowed": _shadow_count}
