[![Flashlight - GameSpice addon](https://raw.githubusercontent.com/gamespice-platform/flashlight/main/docs/banner.png)](https://moddingcommunity.com/a/114-gs-flashlight)

A flashlight the player carries, for Godot 4.7+. It gives you a spot light on the player's eye, a toggle key, an optional battery, state the server owns, and cheap beams for every other player. Part of the [GameSpice](https://github.com/gamespice-platform) family. It needs only [GameSpice Core](https://github.com/gamespice-platform/core).

A GameSpice addon, MIT licensed, built with Claude Code and tested headless by `res://examples/flashlight_selftest.tscn`. The games in [Zee's Games](https://zeesgames.com) are built on the GameSpice addons and run on live servers, so players carry this flashlight in real matches.

GameSpice Lighting describes a world's lighting as a document. A flashlight is carried, switched and replicated, so it is a small addon of its own.

## In game

![A player's flashlight and two other players' flashlights lighting a dark test room, with shadows](https://raw.githubusercontent.com/gamespice-platform/flashlight/main/docs/flashlight-demo.jpg)

The addon's test scene (`examples/flashlight_demo.tscn`): your own beam plus other players' beams, with shadows. Render it with `tools/screenshot.sh out.png`.

## Install / Getting started

1. Copy `addons/gs_flashlight/` and `addons/gs_core/` into your project.
2. Enable gs-flashlight in *Project > Project Settings > Plugins*.

```bash
git clone https://github.com/gamespice-platform/flashlight
cp -r flashlight/addons/gs_flashlight your-project/addons/   # then enable the plugin
```

## What it does

| Class | What it does |
| --- | --- |
| `GSFlashlight` | One player's flashlight: the on/off state, the battery and the local beam. |
| `GSFlashlightBeam` | Builds and styles the SpotLight3D every flashlight draws: one place, so a local and a remote beam match. |
| `GSFlashlightClick` | The switch click, shared by the local light and the crowd: one place decides the id, the level and the jitter. |
| `GSFlashlightConfig` | e any config: a game binds it with GSGameConfigBinder (kind `flashlight`) for cvars and the workbench; `cfg/addon/gs_flashlight/*.yml`, `GS_FLASHLIGHT_*` and `--flashlight-*` layer over these defaults. |
| `GSFlashlightCrowd` | The beams of everyone else, cheap for a crowd. With GameSpice Sim loaded, `GSSimFlashCrowd` places and ranks them. |
| `GSFlashlightRules` | Pure decisions, so a server and a client agree and a suite can ask them without a scene. |

## Quick start

```gdscript
var fl := GSFlashlight.new()
fl.config = cfg                                  # a GSFlashlightConfig
fl.host = GSNodeRef.of_path(^"Camera")          # the eye; empty means the parent
fl.authoritative = is_server_or_offline
add_child(fl)
fl.begin_map(map_id, ambient_energy, mood)       # allowed here? starts on a dark map?
fl.switch_requested.connect(send_to_server)      # a client only
fl.apply_state(server_state)                     # from the server; fl.state() is what to replicate

var crowd := GSFlashlightCrowd.new()            # everyone else
crowd.config = cfg
add_child(crowd)
crowd.set_viewer(camera.global_position)
crowd.set_lit(key, player.flashlight)
crowd.place(key, player.eye_position(), player.look_direction())
```

## Settings

Every number is a field on `GSFlashlightConfig`. The values below are defaults, and the ranges are inspector slider limits, not enforced caps. Set the property from code or a config file to go beyond them.

| Setting | Default | What it does |
| --- | --- | --- |
| `enabled` | true | Turns the flashlight on or off for the game. |
| `range_m` | 20.0 | Beam range in metres. |
| `angle` | 36.0 | Beam angle in degrees. |
| `energy` | 3.2 | Brightness. |
| `colour` | `#ffedcc` | Beam colour. |
| `shadows` | true | The local beam casts shadows. |
| `shadows_on_web` | false | Allow shadows in a browser or on a phone. |
| `shadow_beams` | 2 | How many of the nearest other beams cast shadows. |
| `remote_beams` | 24 | How many of the nearest other beams are drawn. |
| `remote_range` | 45.0 | How far away another player's beam is still drawn. |
| `remote_energy_scale` | 0.7 | Brightness of other players' beams. |
| `battery` | false | Turns the battery on. |
| `battery_seconds` | 120.0 | How long a full battery lasts. |
| `recharge_seconds` | 60.0 | How long a recharge takes. |
| `key` | `F` | The default key. The input action is `flashlight`. |
| `allowed_maps` | empty | Maps where the flashlight is allowed. |

The config has more fields for the flicker, the restart charge, the dark-map rules and the click sounds. They are in `addons/gs_flashlight/core/gs_flashlight_config.gd`.

Layers, weakest first: the defaults, `cfg/addon/gs_flashlight/*.yml`, the game's files, the operator's files, `GS_FLASHLIGHT_*` environment variables, then `--flashlight-*` flags. A game that wants cvars binds the config with GameSpice Game's `GSGameConfigBinder` (`profile_kind = "flashlight"`), which exposes every field as a cvar and a profile set.

## Switch sounds

Set `audio` (a `GSNodeRef` to a GameSpice Audio `GSAudioManager`) on both `GSFlashlight` and `GSFlashlightCrowd`. The light then clicks in 3D where it is, and other players' lights click where they stand. The catalogue needs `flashlight_on` and `flashlight_off`. `GSAudioStock.add_to(catalogue)` adds the stock ones, which are synthesised and CC0.

To replace them, add your own defs with those ids before the stock is added (`add_to` skips ids already present), or point `click_on` and `click_off` at other catalogue ids. `click_volume` (0 is silent) and `click_pitch_jitter` tune them. The `clicked(on)` signal is there for a game that plays its own sound. Without `audio`, or with an id the catalogue lacks, the light is silent.

## Cost

Only the local beam and the nearest `shadow_beams` others cast shadows. Only the nearest `remote_beams` inside `remote_range` are drawn. The ranking runs four times a second (`rank_interval` on the crowd). To place many beams in one call, keep `beam_ids(keys)` and pass it to `place_beams`; it is empty without GameSpice Sim, and then call `place` for each.

`GSFlashlightCrowd` places and ranks its beams in Rust and needs GameSpice Sim: without it no other player's beam is drawn and one error says so. A subclass that overrides `place` is called for each player; an overridden `rank` runs on every ranking.

## Test

```bash
godot --headless --path . --import
godot --headless --path . res://examples/flashlight_selftest.tscn
tools/screenshot.sh out.png      # renders examples/flashlight_demo.tscn
```

The self-test is offline and exits non-zero on any failure.

## Used by

### Zee's Games

Zee's Games is a collection of games I made on GameSpice, for demonstration and for fun. They show what the platform can do, and they run on live servers you can join. Anybody can create games on GameSpice, and each addon is its own repository and can be used separately from the games and from the rest of GameSpice.

These games vendor it:

- [Fatal Contact](https://zeesgames.com/fatal-contact)
- [Playlot](https://zeesgames.com/playlot)
- [Buses From Hell](https://zeesgames.com/buses-from-hell)
- [Smash Copter](https://zeesgames.com/smash-copter)
- [Zombie Zone](https://zeesgames.com/zombie-zone)
- [Hide n Seek](https://zeesgames.com/hide-n-seek)
- [Prop Hunt](https://zeesgames.com/prop-hunt)
- [Murder Mystery](https://zeesgames.com/murder-mystery)
- [Deathrun](https://zeesgames.com/deathrun)
- [Wipeout](https://zeesgames.com/wipeout)
- [Dangerous Delivery](https://zeesgames.com/dangerous-delivery)
- [Look At Me](https://zeesgames.com/look-at-me)

The whole collection is at [zeesgames.com](https://zeesgames.com).

## Status

GameSpice is still a big work in progress and in active development. A lot of it works, but it is not ready yet.

GameSpice and the games built on it are now over 1.5 million lines of code as a whole. There is a lot to it, and that is a big part of why things take time. It is developed by one person right now, [gamemann](https://github.com/gamemann).

Expect rough edges and breaking changes. No dates are promised. Report problems on the [issue tracker](https://github.com/gamespice-platform/flashlight/issues).

## Licence

MIT. See [LICENSE](LICENSE). Only the TMC back-end web infrastructure is not open source.
