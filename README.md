# Bike the Hood

A neighborhood biking game for kids, built with **Godot 4** (4.4 or newer).

## Getting started

1. Install Godot 4 (standard version, not .NET) from https://godotengine.org/download.
2. In Godot's Project Manager, click **Import** and pick this folder's `project.godot`.
3. The first time it opens, Godot imports all the models (takes a few seconds).
4. Press **F5** (or the ▶ Play button). The start screen comes up; pick
   **Ride!** to ride around the test street. **F6** on `test_street.tscn`
   skips the start screen.

### Controls

| Action | Keyboard | Gamepad / Steam Deck |
| --- | --- | --- |
| Pedal | W or ↑ | Right trigger |
| Brake / reverse | S or ↓ | Left trigger |
| Steer | A D or ← → | Left stick |
| Bunny hop (hold for a higher hop) | Space | A (bottom button) |
| Wheelie (hold) | Shift | X (left button) or right bumper |
| Look around | Mouse (click the game window first) | Right stick (click it to snap back) |
| Pause menu | Esc | Start / Menu (☰) |

Let go of the pedals to coast: the pedals stop and the kid stands up. Hills
slow the bike down going up (never below a slow, steady climb) and speed it up
going down, up to about 12.5 m/s. Rolling off the top of a ramp keeps the
upward speed, so the bike flies a little. The bunny hop is forgiving: it still
works just after rolling off an edge, and a press just before landing hops as
soon as the wheels touch. Wheelies balance themselves. All of this is tunable
in the **Hills** and **Tricks** groups on the BikePlayer node, and the pause
menu has a **How to Ride** card with every control.

The camera swings back behind the bike by itself a moment after you stop
moving it, once you're riding. Sensitivity, invert Y and the recenter timing are
in the **Camera** group on the BikePlayer node.

## Start screen

![Start screen](docs/images/title_menu.jpg)

`scenes/title_screen.tscn` is the game's first scene. The real test street
plays behind the menu, with the player's bike parked in the road.

* **Ride!** swoops the camera down behind the bike and hands you the controls.
* **My Bike** picks the bike color, helmet color and mohawk. The parked bike
  changes as you move over the colors.
* **Settings**: graphics quality (same as F7), windy trees, season, sound
  volume and full screen (full screen is hidden on a Steam Deck).
* **Quit** (hidden on a Steam Deck, which has its own quit).

Menus work with a mouse, the keyboard (arrows, Enter, Esc) and a gamepad
(D-pad or left stick, A to choose, B to go back). In a level, Esc or Start
opens the pause menu (Keep Riding, Settings, Start Screen).

All choices are saved in `user://settings.cfg` by the **Game** autoload
(`scripts/game.gd`), so they're the same next time. On Windows that's
`%APPDATA%\Godot\app_userdata\Bike the Hood\settings.cfg`. Delete it to go
back to the defaults. The colors to pick from are the `BIKE_COLORS` and
`HELMET_COLORS` lists in `game.gd`; the menu look (font, colors, button shapes)
is in `ui/kid_theme.gd`. The font is Fredoka (SIL Open Font License,
`ui/fonts/OFL.txt`).

A BikePlayer with **Use Saved Look** off keeps its own colors, for bikes that
aren't the player's. **Controls Enabled** off parks the bike (the start screen
uses this).

## Folder layout

| Folder | What's in it |
| --- | --- |
| `assets/` | The original `.glb` models exported from Blender. |
| `props/` | One ready-to-use scene per model. **Build levels from these, not from `assets/`.** |
| `scenes/` | Levels and the player. `test_street.tscn` is the sample neighborhood, `levels/` holds the ones you make. |
| `scripts/` | Game code (`bike_player.gd`, `bike_animator.gd`, `rider_rig.gd`, `road_grid.gd`). |
| `addons/neighborhood_builder/` | The Builder panel (an editor plugin). |
| `looks/` | Sky and light settings: `autumn_overcast.tres` and `summer_sunny.tres`. |
| `docs/` | `style_guide.md`: the game's look (colors, light, shapes). |

## The look: autumn street

The game's look comes from a photo of kids biking on a tree-lined street in
the fall, made low-poly and storybook. Read `docs/style_guide.md` for the
colors, light and shapes.

Every level has a **Season** node. Click it and pick **Autumn** or
**Summer** in the Inspector. The sky, sun, grass and tree leaves change to
match, in the editor and in the game.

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

* Roads always snap to the 16 m road grid, so they line up.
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
**Trees**, **Plants**, **Props** and **People** (neighbors, kids, pets and
squirrels). Erase only works on pieces in those
nodes, so the ground, sun and bike are safe.

### How big things are

The world is "storybook big", so a kid on a bike feels small:

* **Road tiles are 16 × 16 m**: a 10 m road, a curb, a 1.3 m grass strip
  (the "devil strip", where the street trees, mailboxes, lamps and poles
  go) and a 1.55 m sidewalk on each side, like the street in the photo.
  The road has room for two cars to pass each other with a third one
  parked at the curb (a 2.6 m parking lane and two 3.7 m lanes). Park cars
  about 3.5 m from the middle of the road. The tiles are made at full size
  by the Blender generator (`tools/blender/bth_models/roads.py`).
* **Houses, trees and the car are 1.3x bigger than real life.** The prop
  scenes scale the model, so the `.glb` files stay at real size.
* Mailboxes, bins, hydrants, fences, bushes and the rider stay real size.
  Next to 1.3x houses, cars and trees and a wide street, that makes the
  rider feel small, the way a kid does.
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
stretched to fill 16 m squares. The model shows up in the palette right away. It never changes
props that already exist.

To put a prop in a different group than its name suggests, open its scene
in `props/`, select the top node, and in the Inspector add **Metadata**
named `builder_category` with the text `Roads`, `Houses`, `Trees`,
`Plants` or `Props`.

### Building by hand

You can still build without the panel: drag scenes from `props/` into the
level. Anything you put inside the **RoadGrid** node snaps to the 16 m grid
and snaps to quarter turns. On flat ground it also stays at height 0.

### Levels made with the old narrow roads

Before December 2026 the road tiles were 12 m with a 6.2 m road, too
narrow for two cars to pass a parked one. The first time you open a level
made back then, it moves itself onto the wide roads: every road keeps its
grid square (now 16 m), things on the sidewalk, in the grass strip or in
the gutter stay there, parked cars pull over to the curb, the space
between roads spreads out to fill the bigger blocks, and the hills
stretch to match. Save the level to keep it, then look over the props
near the roads: a few may need a nudge. (The code is in
`scripts/road_widener.gd`.)

### Road tile directions

* `road_straight` runs north–south (along Z). Rotate 90° for east–west.
* `road_corner` opens toward +X and +Z with no rotation.
* `road_t_junction` opens toward +X, +Z and −Z with no rotation.
* `road_cross` opens on all four sides and has a zebra crossing on each.
* The grass strip and sidewalk wrap around every corner, so all the tiles
  join up.

### House directions

Houses face +Z (front door and driveway) with no rotation. Rotate −90° to face
−X, or +90° to face +X.

## Neighbors, kids, pets and squirrels

The street has people and animals that move about by themselves. They're in
the Builder under **People & Pets**: click one, then click where it should
go. **Which way you point them matters** (press R to turn before placing):

| Who | What they do | Point them... |
| --- | --- | --- |
| Neighbors (dad, mom, grandma, grandpa, teen) | Stroll back and forth, rake leaves, or stand in the yard. Wave when you ride by. | Along the sidewalk to stroll; at the street to rake or stand. |
| Kids on bikes and scooters (the pink-helmet girl is `kid_scooter_pink`) | Ride back and forth with a U-turn at each end, pedaling or kicking. Stop if you're in the way, and wave as you pass. | Along the sidewalk or street. |
| Dogs | Trot round their yard. When you ride by they run along inside the yard to keep up, bounce and wag. | Any way. |
| Cats | Sit, stroll, watch you, and scamper off if you zoom past. | Any way. |
| Squirrels | Hop about with acorns. Ride close and they run up the nearest tree, then come back down when it's quiet. | Near a tree. |

Click one in the level to change it in the Inspector: what a neighbor is
doing (**Activity**), how far they stroll or ride (**Stroll Distance** /
**Ride Distance**), riding **Speed**, a dog's **Yard Radius**, and so on. To
send a kid on a longer trip, add a **Path3D**, draw the route, and pick it in
the kid's **Route**.

Nobody here can be crashed into: they have no collision, and they step,
steer or scamper out of the bike's way instead. At dusk everyone heads home
and goes inside (squirrels go up a tree), and they're back out in the
morning. Turn that off with **Goes Inside At Night**.

They're built by the Blender generator (`tools/blender/bth_models/people.py`)
from parts the game moves by itself, with no skeleton: `Hips > Torso > Head,
ArmL, ArmR` and `Hips > LegL > ShinL` for people, `Bike > Fork > WheelF`,
`Crank`, or `Scooter > Bar` for rides, and `Body > Head, Tail, LegFL...` for
animals. Keep those part names if you change a model. The code is in
`scripts/people/`.

## Bike and rider animation

All of it is procedural (code, no animation clips), in `scripts/bike_animator.gd`
and `scripts/rider_rig.gd`, on the **Animator** node of `bike_player.tscn`.

* Wheels roll at the bike's real speed.
* Handlebars and front wheel turn together around a tilted steering axis.
* The bike leans into turns (more at speed), tilts with the hill under it and
  tips its nose up on hops.
* Coasting stops the pedals with the feet level, and the kid stands up off the
  seat. Holding the wheelie button lifts the front wheel and the kid leans back.
* Hard landings squash the bike and kid a little, cartoon style, with a puff of
  dust on big jumps.
* The kid pedals: feet and pedals go around the crank while pedaling and stay
  still while coasting, and the knees bend to follow (two-bone IK).
* The kid's hands stay on the grips, so the arms move when steering.
* Braking hard at speed (or turning hard at top speed) skids the back tire:
  it locks, the back end swings out, dust puffs up and dark rubber marks are
  left on the ground. The marks fade after a while.
* Riding into a wall faster than `crash_speed` (on the BikePlayer node) makes
  the kid tumble off and land on their back beside the bike, which tips over.
  After a moment with dizzy stars, the kid hops back on and you can ride again.
  Slower bumps just stop the bike. Ramps, steps and jumps never count.
* The kid wears a red helmet with a black spiky mohawk running front to back.
  The colors, spike count and spike height are in the **Helmet** group on the
  **Animator** node.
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

Moves where the kid's body bends a lot, like waving or a no-hander,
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
