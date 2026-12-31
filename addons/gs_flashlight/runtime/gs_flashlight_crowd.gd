class_name GSFlashlightCrowd
extends GSSimFlashCrowdNode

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
## The native crowd, and each beam's id in it by key.
var _native: RefCounted = GSNativeHooks.make(NATIVE_CLASS, "other players' beams are not drawn")
var _places_itself: bool = GSNativeHooks.overridden(self, GSFlashlightCrowd, HOOKS, "flashlight crowd")
var _ids: Dictionary[Variant, int] = {}


func _ready() -> void:
	if config == null:
		config = GSFlashlightConfig.new()
	if audio != null:
		_audio = audio.resolve_or_null(self, "flashlight")


# Where a player was last placed, by either way of placing them.
## [method place] for many beams in one call, by [method beam_ids].
func place_beams(ids: PackedInt64Array, origins: PackedVector3Array, directions: PackedVector3Array) -> void:
	if _native != null:
		_native.call(&"place_many", ids, origins, directions)  # perf-lint: allow dynamic_call optional native class


## Re-applies the config to every beam.
func refresh() -> void:
	for beam: SpotLight3D in _beams.values():
		GSFlashlightBeam.style(beam, config, false, config.remote_energy_scale)


func describe() -> Dictionary:
	return {"tracked": _beams.size(), "drawn": _drawn_count, "shadowed": _shadow_count}
