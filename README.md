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
| `scenes/` | Levels and the player. `test_street.tscn` is the sample neighborhood, `levels/` holds the ones you make. |
| `scripts/` | Game code (`bike_player.gd`, `road_grid.gd`). |
| `addons/neighborhood_builder/` | The Builder panel (an editor plugin). |

## Building a neighborhood

The project comes with a **Neighborhood Builder** panel for making levels.
It's turned on already. If you don't see it, go to **Project → Project
Settings → Plugins** and tick **Neighborhood Builder**.

### Find the panel

The panel is called **Builder**. It's a tab next to **Inspector** on the
right side of the editor. Click the tab to open it. You'll see a list of
pictures: every road, house, tree, plant and prop you can use.

### Start a new neighborhood

1. In the Builder panel, click **New neighborhood...**
2. Type a name, like `maple_street`, and click **Make it**.
3. Godot opens the new level. It already has grass, sky, sunshine and the
   bike, so you can press **F6** (play this scene) at any time to ride it.

New levels are saved in `scenes/levels/`. You can also build in the
existing `scenes/test_street.tscn`.

### The four tools

| Tool | What it does |
| --- | --- |
| **Select** | Normal Godot. The builder stays out of the way. |
| **Place** | Click in the 3D view to put down one piece. |
| **Paint** | Hold the left mouse button and drag to put down lots of pieces. |
| **Erase** | Point at a piece (it turns red) and click, or drag over many. |

To build:

1. Click a picture in the list. (Use the **Everything** menu above the list
   to show only Roads, Houses, Trees, Plants or Props.)
2. Move the mouse over the 3D view. A see-through copy follows the mouse
   and shows where the piece will go.
3. Click to place it, or switch to **Paint** and drag.
4. Made a mistake? **Ctrl+Z** undoes a whole click or a whole drag.

You can still move the camera like normal: hold the **right** mouse button
and use **W A S D**, or use the middle mouse button and scroll wheel.

### Turning pieces

Press **R** in the 3D view (or click **Turn left** / **Turn right**) to
turn the next piece. **Shift+R** turns the other way. Roads and houses turn
a quarter turn at a time; everything else turns an eighth.

### Roads

* Roads always snap to the 4 m road grid, so they line up.
* **Paint** with `road_straight` to draw a road: drag along where it should
  go and the pieces turn to follow your mouse.
* **Place** a corner, T or straight on top of an existing road to swap it.
* Painting never stacks roads on top of each other.

### Options

* **Snap**: grid size for everything that isn't a road (Off, 0.5 m, 1 m,
  2 m or 4 m).
* **Spacing**: how far apart painted pieces are. 4 m is good for
  trees, 1 to 2 m for bushes and grass.
* **Mix it up**: painted trees, plants and props get a random turn and a
  slightly different size, so a forest looks natural.
* **Random from group**: each painted tree (or plant, or
  prop) is a random one from that group.

### Where things go in the level

The builder files each piece under a node for its group, and makes the
node the first time it's needed: roads go in **RoadGrid**, then **Houses**,
**Trees**, **Plants** and **Props**. Erase only works on pieces in those
nodes, so the ground, sun and bike are safe.

### Adding your own models

1. Export your model from Blender as `.glb` into the `assets/` folder.
   Name it so the builder can guess its group: names with `road_` are
   roads, `house` are houses, `tree`/`oak`/`pine`/`maple` are trees,
   `bush`/`shrub`/`hedge`/`grass`/`flower` are plants, anything else is a
   prop.
2. Switch back to Godot and wait for it to import the model.
3. Click **Add new models from assets/** in the Builder panel.

It makes a ready-to-use scene in `props/` that sits on the ground and has
simple collision (trees get a trunk-only box so you can ride under the
branches). The model shows up in the palette right away. It never changes
props that already exist.

To put a prop in a different group than its name suggests, open its scene
in `props/`, select the top node, and in the Inspector add **Metadata**
named `builder_category` with the text `Roads`, `Houses`, `Trees`,
`Plants` or `Props`.

### Building by hand

You can still build without the panel: drag scenes from `props/` into the
level. Anything you put inside the **RoadGrid** node snaps to the 4 m grid,
stays at ground level, and snaps to quarter turns.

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
