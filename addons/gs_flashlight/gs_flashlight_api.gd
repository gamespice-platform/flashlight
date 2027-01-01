extends RefCounted

## GameSpice Flashlight's API level. The rule for bumping it is on [GSAddonApi].

# 1: GSFlashlight, GSFlashlightConfig, GSFlashlightBeam, GSFlashlightCrowd, GSFlashlightRules.
# 2: GSFlashlightCrowd.beam_ids and place_beams, and its loops in GameSpice Sim's GSSimFlashCrowd when that is loaded.
# 3: GSFlashlightCrowd.HOOKS: a subclass overriding one of them runs the script loops. Needs GameSpice Core 68.
# 4: the crowd runs in GameSpice Sim only: native_crowd, the script loops and GSFlashlightRules.nearest are gone.
# 5: Gone with the move into GameSpice Sim (needs 1129): GSFlashlightRules.step_charge and can_light.
const LEVEL := 5
const OLDEST := 5
