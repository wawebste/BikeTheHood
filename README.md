# Bike the Hood

A neighborhood biking game for kids, built with **Godot 4** (4.4 or newer).

## Getting started

1. Install Godot 4 (standard version, not .NET) from https://godotengine.org/download.
2. In Godot's Project Manager, click **Import** and pick this folder's `project.godot`.
3. The first time it opens, Godot imports all the models (takes a few seconds).
4. Press **F5** (or the ▶ Play button) to ride around the test street.

### Controls

| Action | Keyboard | Gamepad / Steam Deck |
| --- | --- | --- |
| Pedal | W or ↑ | Right trigger |
| Brake / reverse | S or ↓ | Left trigger |
| Steer | A D or ← → | Left stick |
| Hop | Space | A (bottom button) |

## Folder layout

| Folder | What's in it |
| --- | --- |
| `assets/` | The original `.glb` models exported from Blender. |
| `props/` | One ready-to-use scene per model. **Build levels from these, not from `assets/`.** |
| `scenes/` | Levels and the player. `test_street.tscn` is the sample neighborhood. |
| `scripts/` | Game code (`bike_player.gd`, `road_grid.gd`). |

## Building a neighborhood

The props in `props/` fix two things in the raw models:

* **They sit on the ground.** Several models (most trees, the mailbox, bins,
  fence, car) have their origin partway up. Each prop scene lifts the model so
  that placing it at height 0 puts it on the ground.
* **They have simple collisions.** Houses, trees (trunk only, so you can ride
  under branches), props and the curb ramp are solid. Roads, grass and dirt
  patches are not.

To build:

1. Open `scenes/test_street.tscn`, or make a new 3D scene.
2. Drag road tiles from `props/` onto the **RoadGrid** node. Anything inside
   RoadGrid snaps to a 4 m grid, stays at ground level, and snaps to quarter
   turns, so tiles always line up. (The 8 m crossroad snaps correctly too.)
3. Drag houses, trees and props from `props/` into the **Houses**, **Trees** and
   **Props** nodes and place them freely. Turn on Godot's own snapping (the
   magnet icon in the 3D toolbar) if you want them on a grid as well.

### Road tile directions

* `road_straight` runs north–south (along Z). Rotate 90° for east–west.
* `road_corner` opens toward +X and +Z with no rotation.
* `road_t_junction` opens toward +X, +Z and −Z with no rotation.
* `road_cross` is 8 × 8 m and its road is much wider (about 6.6 m) than the
  other tiles (about 2.6 m), so it doesn't join neatly with them yet.

### House directions

Houses face +Z (front door and driveway) with no rotation. Rotate −90° to face
−X, or +90° to face +X.

## Known model issues to fix in Blender

* **kid_bmx.glb**: the wheel parts were exported offset, so both wheels sit
  at the bike's center and the whole bike floats below its origin.
  `scenes/bike_player.tscn` moves the pieces back into place, but the wheels
  can't spin properly until each wheel's origin is set at its axle in Blender
  and the model is re-exported. The rider is part of the bike mesh with no
  skeleton, so pedaling animation will need a rig.
* **mailbox.glb**: the flag has the same offset problem.
* Origins below the ground on many models (handled by `props/`, but worth
  fixing at the source: set each origin at the bottom center).
