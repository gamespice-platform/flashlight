class_name GSFlashlightRules
extends RefCounted

## Pure decisions, so a server and a client agree and a suite can ask them without a scene.


## Whether the light works on [param map_id] at all.
static func allowed_on(cfg: GSFlashlightConfig, map_id: String) -> bool:
	if not cfg.enabled:
		return false
	return cfg.allowed_maps.is_empty() or cfg.allowed_maps.has(map_id)


## Whether a map reads as dark: a dark mood, or an ambient energy under the floor.
static func is_dark(cfg: GSFlashlightConfig, ambient: float, mood: String = "") -> bool:
	return (mood != "" and cfg.dark_moods.has(mood)) or ambient < cfg.dark_ambient_floor


## The state a light starts a map in: on only if allowed, and by `default_state` (dark maps only, for the default).
static func start_on(cfg: GSFlashlightConfig, map_id: String, ambient: float, mood: String = "") -> bool:
	if not allowed_on(cfg, map_id):
		return false
	match cfg.default_state:
		GSFlashlightConfig.START_ON:
			return true
		GSFlashlightConfig.START_DARK:
			return is_dark(cfg, ambient, mood)
	return false
