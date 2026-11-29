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
| `scripts/` | Game code (`bike_player.gd`, `road_grid.gd`, `terrain.gd`). |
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
3. Godot opens the new level. It already has grass you can shape into
   hills, sky, sunshine and the bike, so you can press **F6** (play this
   scene) at any time to ride it.

New levels are saved in `scenes/levels/`. You can also build in the
existing `scenes/test_street.tscn`.

### The tools

| Tool | What it does |
| --- | --- |
| **Select** | Normal Godot. The builder stays out of the way. |
| **Place** | Click in the 3D view to put down one piece. |
| **Paint** | Hold the left mouse button and drag to put down lots of pieces. |
| **Erase** | Point at a piece (it turns red) and click, or drag over many. |
| **Raise** | Drag over the ground to build hills. |
| **Lower** | Drag over the ground to dig dips and valleys. |
| **Smooth** | Drag over bumpy ground to smooth it out. |
| **Flatten** | Drag to make the ground level with the spot where you started. |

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

### Hills

The hill tools (**Raise**, **Lower**, **Smooth**, **Flatten**) show a yellow
circle on the ground. **Brush size** sets how big the circle is, and
**Strength** sets how fast Raise and Lower work. Drag back and forth to
build a hill up bit by bit. One drag is one Ctrl+Z.

When the ground changes, everything on it is put back on the ground:

* **Straight roads tilt** to go up and down slopes (up to 20°), and the
  ground under every road is flattened to match it. Corners and junctions
  stay level, so put them on flat spots.
* **Houses get a flat yard** so they never hang off a hill.
* Trees, plants and props just move up or down with the ground.

Steep slopes turn from grass to dirt by themselves.

Levels made before hills existed have flat ground. Click **Make this
level's ground hilly** in the Builder panel to swap it for ground you can
shape (Ctrl+Z puts the flat ground back).

### Roads

* Roads always snap to the 12 m road grid, so they line up.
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

### How big things are

The world is "storybook big", so a kid on a bike feels small:

* **Road tiles are 12 × 12 m**, with about 8 m of road and a sidewalk on
  each side, like a real street. (The models in `assets/` are 4 m tiles;
  the scenes in `props/` stretch them 3x but keep the curbs low.)
* **Houses, trees and the car are 1.3x bigger than real life.** The prop
  scenes scale the model, so the `.glb` files stay at real size.
* Mailboxes, bins, hydrants, fences, bushes and the rider stay real size.
* The camera rides low, about where a kid's eyes would be (set on the
  BikePlayer in each level: `camera_height` 1.45 m, `camera_distance`
  3.4 m).

To change how big houses or trees are, open the prop in `props/`, select
the **Model** node, and change its **Scale** in the Inspector.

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
branches). Houses, trees and vehicles (names with `car`, `wagon`, `truck`,
`van` or `bus`) are made 1.3x bigger to match the rest. Road tiles are
stretched to fill 12 m squares. The model shows up in the palette right away. It never changes
props that already exist.

To put a prop in a different group than its name suggests, open its scene
in `props/`, select the top node, and in the Inspector add **Metadata**
named `builder_category` with the text `Roads`, `Houses`, `Trees`,
`Plants` or `Props`.

### Building by hand

You can still build without the panel: drag scenes from `props/` into the
level. Anything you put inside the **RoadGrid** node snaps to the 12 m grid
and snaps to quarter turns. On flat ground it also stays at height 0.

### Road tile directions

* `road_straight` runs north–south (along Z). Rotate 90° for east–west.
* `road_corner` opens toward +X and +Z with no rotation.
* `road_t_junction` opens toward +X, +Z and −Z with no rotation.
* `road_cross` fills one 12 m square, but its road is a bit wider (about
  10 m) than the other tiles (about 8 m), so it doesn't join neatly with
  them yet. Remaking it in Blender to match the others would fix it.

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
