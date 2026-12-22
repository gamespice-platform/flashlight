class_name GSFlashlightCrowd
extends Node3D

## The beams of everyone else, cheap for a crowd.
##
## One SpotLight3D per lit player, placed by the game each frame from that player's eye and look direction. Only the nearest `shadow_beams` to the viewer cast shadows, only the nearest `remote_beams` are drawn, and the ranking runs a few times a second, not per frame.

## GameSpice Sim's class for [method place] and [method rank]; without it the script loops run.
const NATIVE_CLASS := &"GSSimFlashCrowd"
## What the native class does itself: a subclass overriding one keeps the script loops.
const HOOKS: PackedStringArray = ["place", "rank"]

## Off: every crowd made from here on runs the script loops.
static var native_crowd := true

@export var config: GSFlashlightConfig
## How often the nearest beams are ranked, in seconds.
@export var rank_interval: float = 0.25
## Optional GameSpice Audio manager: another player's switch is heard in 3D where they stand.
@export var audio: GSNodeRef

var _beams: Dictionary = {}
var _lit: Dictionary = {}
var _origins: Dictionary = {}
var _aims: Dictionary[Variant, Vector3] = {}
var _viewer := Vector3.ZERO
var _left := 0.0
var _audio: Object = null
var _shadow_count := 0
var _drawn_count := 0
## The native crowd, chosen when the first beam is made, and each beam's id in it by key.
var _native: RefCounted = null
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
		if _native == null and _beams.is_empty() and native_crowd and ClassDB.class_exists(NATIVE_CLASS) \
				and not GSNativeHooks.overridden(self, GSFlashlightCrowd, HOOKS, "flashlight crowd"):
			_native = ClassDB.instantiate(NATIVE_CLASS)
		_beams[key] = beam
		if _native != null:
			_ids[key] = _native.call(&"add", beam, true, _origins.has(key), _origins.get(key, Vector3.ZERO))  # perf-lint: allow dynamic_call optional native class
		_left = 0.0


# Where a player was last placed, by either way of placing them.
func _origin_of(key: Variant) -> Vector3:
	var origin: Vector3 = _origins.get(key, Vector3.ZERO)
	if _ids.has(key):
		origin = _native.call(&"origin_of", _ids[key], origin)  # perf-lint: allow dynamic_call optional native class
	return origin


## Places [param key]'s beam at [param origin] pointing along [param direction].
## A still beam (same origin and direction as the last call) costs two lookups, not a transform write.
func place(key: Variant, origin: Vector3, direction: Vector3) -> void:
	if _ids.has(key):
		_origins[key] = origin
		_native.call(&"place", _ids[key], origin, direction)  # perf-lint: allow dynamic_call optional native class
		return
	if _origins.get(key, null) == origin and _aims.get(key, null) == direction:
		return
	_origins[key] = origin
	var beam: SpotLight3D = _beams.get(key, null)
	if beam != null and direction.length_squared() > 0.0001:
		_aims[key] = direction
		beam.global_transform = Transform3D(Basis.looking_at(direction.normalized(), Vector3.UP), origin)


## The native id of each of [param keys]' beams, for [method place_beams]; empty when the script places them.
## An id stays good until its player is removed. Every key must have been lit once.
func beam_ids(keys: Array) -> PackedInt64Array:  # perf-lint: allow untyped_array keys are the game's own type
	var ids := PackedInt64Array()
	if _native != null:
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
	_aims.erase(key)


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


# Reused by rank() so a frame allocates no containers.
var _rank_keys: Array = []
var _rank_dist := PackedFloat32Array()
var _rank_visible := {}


## Ranks the lit beams by distance now: shows the nearest `remote_beams` inside `remote_range`, gives shadows to the nearest `shadow_beams`.
func rank() -> void:
	if _native != null:
		var counts: Vector2i = _native.call(&"rank", _viewer, config.remote_range, config.remote_beams, config.shadow_beams if config.local_shadows() else 0)  # perf-lint: allow dynamic_call optional native class
		_drawn_count = counts.x
		_shadow_count = counts.y
		return
	_rank_keys.clear()
	_rank_dist.clear()
	for key: Variant in _beams:
		if bool(_lit.get(key, false)) and _origins.has(key):
			var d := _viewer.distance_to(_origins[key] as Vector3)
			if d <= config.remote_range:
				_rank_keys.append(key)
				_rank_dist.append(d)
	var shown := GSFlashlightRules.nearest(_rank_dist, config.remote_beams)
	var shadowed := GSFlashlightRules.nearest(_rank_dist, config.shadow_beams) if config.local_shadows() else PackedInt32Array()
	_rank_visible.clear()
	for i in shown:
		var beam: SpotLight3D = _beams[_rank_keys[i]]
		_rank_visible[_rank_keys[i]] = true
		beam.visible = true
		beam.shadow_enabled = shadowed.has(i)
	for key: Variant in _beams:
		if not _rank_visible.has(key):
			(_beams[key] as SpotLight3D).visible = false
			(_beams[key] as SpotLight3D).shadow_enabled = false
	_drawn_count = shown.size()
	_shadow_count = shadowed.size()


func describe() -> Dictionary:
	return {"tracked": _beams.size(), "drawn": _drawn_count, "shadowed": _shadow_count}
