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
| `scripts/` | Game code (`bike_player.gd`, `bike_animator.gd`, `rider_rig.gd`, `road_grid.gd`). |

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

## Bike and rider animation

All of it is procedural (code, no animation clips), in `scripts/bike_animator.gd`
and `scripts/rider_rig.gd`, on the **Animator** node of `bike_player.tscn`.

* Wheels roll at the bike's real speed.
* Handlebars and front wheel turn together around a tilted steering axis.
* The bike leans into turns (more at speed) and tips its nose up on hops.
* The kid pedals: feet and pedals go around the crank while pedaling and stay
  still while coasting, and the knees bend to follow (two-bone IK).
* The kid's hands stay on the grips, so the arms move when steering.
* The kid bobs and sways a little while pedaling, leans into turns, tucks
  forward at speed, and squashes down on landing.

The kid in `kid_bmx.glb` is made of separate blocks (thighs, shins, sneakers,
arms, hands), so `rider_rig.gd` splits them apart when the game starts and
moves each block. No skeleton is needed for this. The amounts (steer angle,
lean, bob, squash, pedal speed) are in the Inspector when you select the
**Animator** node. In the editor the bike shows its rest pose; the animation
only runs in the game.

If the model changes and the rig can't find the kid's legs or arms, the kid
still rides along, just without pedaling, and a warning shows in the Output panel.

### If you fix kid_bmx.glb in Blender

Optional, since the game already works around it:

1. Select **FrontWheel**, then *Object > Set Origin > Origin to Geometry*.
   Do the same for **RearWheel**.
2. Apply the changes, export to `assets/kid_bmx.glb` again.
3. In `bike_player.tscn`, select **FrontWheel** and **RearWheel** under
   `Lean/Visual/Model/BikeRoot` and click the revert arrow next to their
   Transform, because they won't need moving any more. Then move **Visual** so
   the tires touch the ground.

Keep the kid's material names starting with `Kid_` and the limbs as separate
blocks, so the rider rig still finds them.

### Bigger rider moves (waving, tricks)

Moves where the kid's body bends, like waving or standing up on the pedals,
need a skeleton: separate the kid into its own object in Blender, add an
armature, make the animations (for example "wave"), and export it as its own
`.glb`. Godot then plays those clips with an AnimationPlayer.

## Known model issues to fix in Blender

* **kid_bmx.glb**: the wheel and handlebar parts were exported with their
  origins in the wrong place, and the whole bike floats below its origin.
  `scenes/bike_player.tscn` moves the wheels back under the frame, and
  `bike_animator.gd` builds new pivots at the axles and fork at runtime, so
  everything animates correctly anyway. Fixing it in Blender is still tidier
  (see "If you fix kid_bmx.glb in Blender" below).
* **mailbox.glb**: the flag has the same offset problem.
* Origins below the ground on many models (handled by `props/`, but worth
  fixing at the source: set each origin at the bottom center).
