# Model generator (Blender)

These scripts build Bike the Hood models from simple shapes in Blender and
save them as `.glb` files in `assets/`. Change a number in a script, run it
again, and the model is remade.

Works with Blender 4.2 or newer (free from https://www.blender.org/download/).

## Make the models

**Easiest (Windows):** double-click `tools/blender/make_models.bat`. It finds
Blender, makes every model and saves them in `assets/`.

**Inside Blender:** open the **Scripting** tab, click **Open**, pick
`tools/blender/generate_models.py`, then press **Run Script** (▶). Your open
Blender file isn't changed. To make only some models, edit the `ONLY = []`
line near the top, for example `ONLY = ["lemonade_stand"]`.

**Command line:**

```
blender --background --python tools/blender/generate_models.py                 # everything
blender --background --python tools/blender/generate_models.py -- street       # one group
blender --background --python tools/blender/generate_models.py -- bench garage # some models
blender --background --python tools/blender/generate_models.py -- --list       # what it can make
```

Then open Godot. It imports the new files by itself. In the **Builder**
panel, click **Add new models from assets/** and they show up in the palette.

If you change a model and remake it, Godot updates the `.glb`, but the prop
scene in `props/` was made from the old size. Delete that model's
`props/<name>.tscn` and click **Add new models from assets/** again so its
collision box fits.

## Street details

| Model | Size (m) | Builder group | Notes |
| --- | --- | --- | --- |
| `lamp_post` | 5.2 tall | Props | Arm reaches toward the front (Godot +Z). Lamp glows. |
| `stop_sign` | 2.5 tall | Props | Faces the front. |
| `sidewalk_tile` | 2 × 2 | Props | Concrete path piece. Flat: no collision. Use the 2 m snap. |
| `driveway` | 4 × 8 | Props | Flat: no collision. Use the 4 m snap. |
| `garage` | 3.4 × 6 → 4.4 × 7.8 | Houses | Made 1.3× bigger, like the houses. Door at the front. |
| `basketball_hoop` | rim at 3.05 | Props | Backboard faces the front. |
| `sprinkler` | 0.5 long | Props | The `SprayBar` part can be rocked by the game. Flat: no collision. |
| `fence_picket` | 2 long | Props | Posts at both ends; snaps end to end on the 2 m snap. |
| `fence_picket_gate` | 2 long | Props | The `Gate` part swings on its hinge. |
| `hedge_trimmed` | 2 long, 1 tall | Plants | Snaps end to end on the 2 m snap. |
| `flower_bed` | 2 × 1 | Plants | Brick edge, mulch, mixed flowers. |
| `bench` | 1.8 long | Props | Seat faces the front. |
| `picnic_table` | 1.8 long | Props | |
| `lemonade_stand` | 1.6 wide, 2 tall | Props | Counter faces the front. |
| `leaf_pile` | 1.6 across | Props | Place `props/leaf_pile.tscn` (made by hand, not by the button): the leaves fly up when the bike rides through, then the pile grows back. |

"The front" is Godot's +Z, the same way the houses face. Press **R** in the
Builder to turn a piece.

## Places to discover

These have ready-made scenes in `props/` and show up in the Builder under a
new **Places** group. The store, school and treehouse are made 1.3× bigger,
like the houses. Each one has its own collision shapes (see below), so you can
ride up ramps, jumps, the slide and the bridge, and walls, posts and water
stop the bike.

| Model | Size (m) | Notes |
| --- | --- | --- |
| `playground_ground` | 10 × 8 | Wood-chip area with a border; ride in over the little ramps front and back. |
| `swing_set` | 3.6 wide | `Swing1` and `Swing2` hang from the top bar, ready to swing. |
| `slide` | 4.6 long, 1.5 deck | You can try to ride up the slide. |
| `sandbox` | 3 × 3 | Sandcastle, bucket and shovel. |
| `corner_store` | 7.6 × 6 → 10 × 8 | Awning, sign, bike rack and a soda cooler out front. |
| `school` | 16 × 9 → 21 × 12 | Steps, bell tower, clock and a flagpole; the `Flag` part can wave. Spans about two road squares. |
| `pond` | 10 × 7 | Arched bridge across the middle (Godot Z). Ride over the bridge; the water stops the bike. |
| `skate_park` | 16 × 12 | Quarter pipe, funbox, kicker, rail and ledge. |
| `bmx_dirt_jumps` | 3 × 18 | Three tabletop jumps that get bigger; start at the BMX gate. |
| `treehouse` | 6.5 across → 8.4 | Ladder, porch, little house and a `RopeSwing` part. You can ride under the porch. |
| `backyard_fort` | 2.6 × 2.2 | Old boards, blanket roof, KEEP OUT sign, crates and a flag. Real size. |

## Autumn street

Pieces that make a street look like the autumn reference photo (see
`docs/style_guide.md`). They have ready-made scenes in `props/`.

| Model | Size (m) | Builder group | Notes |
| --- | --- | --- | --- |
| `tree_street_oak` | 10.6 tall → 13.8 | Trees | Tall straight trunk with the canopy high up, so you can ride under it. Plant one or two per house along the street. Autumn colors; the Season node turns it green in summer. |
| `stone_wall` | 4 long, 0.65 tall | Props | Stacked stones with a cap. Snaps end to end on the 4 m snap. |
| `stone_planter` | 4 × 1.6 | Plants | Raised bed: stone front wall, mulch, a shrub, silvery plants and grass clumps. |
| `leaf_litter` | 3 × 2 | Plants | Leaves lying flat. No collision. Paint lots of them in the gutters, on lawns and under trees. |

## Photo street details

![The new details on the test street](../../docs/images/photo_details_before_after.jpg)

The smaller things from the reference photo that make the street feel lived
in (`bth_models/photo_street.py`). All have ready-made scenes in `props/`.

| Model | Size (m) | Builder group | Notes |
| --- | --- | --- | --- |
| `mailbox_black` | 1.4 tall | Props | Black metal box on a post with a curly bracket. Door faces the front. |
| `car_sedan_white` | 4.7 long → 6.1 | Props | Parked car. Made 1.3× bigger, like the station wagon. |
| `car_pickup_black`, `car_pickup_red` | 5.8 long → 7.5 | Props | Parked pickups with an open bed. |
| `utility_pole` | 9 tall → 11.8 | Props | Wooden pole, crossarm, transformer. Crossarm runs left-right, so the wires go along the street when it faces the road. |
| `storm_drain` | 1.5 wide | Props | Grate in the gutter plus a slot in the curb. The origin is the curb face; the front (Godot +Z) points at the road. No collision. |
| `leaf_drift` | 4 long | Plants | Leaves blown into a low drift. Lay it in the gutter with its back against the curb. No collision. |
| `river_rock_strip` | 4 × 0.7 | Plants | River rocks and two slate stepping stones. No collision. |
| `shrub_cone_evergreen` | 1.3 tall | Plants | Little dark conifer, like the ones by the porch stairs. |
| `shrub_juniper_groundcover` | 3 × 1.8 | Plants | Low spreading juniper. Flat enough to ride over. |
| `flower_bed_dusty_miller` | 3 × 1.4 | Plants | Mulch bed with silvery dusty miller, liriope and a small evergreen. |
| `tree_street_oak_bare` | 11 tall → 14.3 | Trees | Taller, thinner street tree that has dropped half its leaves. |

The flat ones (leaves, rocks, drains, juniper, beds) use
`scripts/no_shadow.gd`, so they don't cast shadows. Nobody can see those
shadows, and skipping them keeps the game smooth on a Steam Deck.

## Things to carry

The things for delivery and pickup jobs (`bth_models/quests.py`, group
`quests`): `quest_parcel`, `quest_cookies`, `quest_pie`, `quest_newspapers`
(and one `quest_newspaper`), `quest_flowers`, `quest_books`,
`quest_groceries`, `quest_toolbox` and `quest_teddy`, and the `quest_crate` on
the back of the bike. Keep new ones under about 0.36 m wide so they fit in the
crate, then pick the model in a job file in `quests/`.

## Road tiles

All five road tiles are made by `bth_models/roads.py`, at full size (16 ×
16 m, no stretching). Across the road, from the middle out: 10 m of
asphalt (room for two cars to pass and one parked), a curb, a 1.3 m grass
strip (the "devil strip") and a 1.55 m sidewalk with a seam every 1.6 m. The strip and sidewalk wrap around the
corners. The grass strip's color follows the Season node, so it always
matches the terrain. Change `ROAD`, `CURB`, `STRIP` at the top of the file
to change the layout (then move the trees and mailboxes on the test street
to match).

| Model | Builder group | Opens to |
| --- | --- | --- |
| `road_straight` | Roads | front and back (Godot ±Z) |
| `road_crosswalk` | Roads | front and back, with a zebra crossing |
| `road_corner` | Roads | front (+Z) and right (+X) |
| `road_t_junction` | Roads | front, back and right |
| `road_cross` | Roads | all four sides, with zebra crossings |

## Craftsman houses

![Craftsman house on the test street](../../docs/images/craftsman_house.jpg)

Two-story craftsman houses like the ones in the reference photo. Each one
comes with its own front yard: a stacked-stone wall along the sidewalk, steps
through the wall, a walk up a sloping lawn, then stairs with white railings
up to a deep porch. The porch has white tapered columns on stone piers and
its own little gable. There's a stone chimney on the right side.

| Model | Size (m) | Builder group | Notes |
| --- | --- | --- | --- |
| `house_craftsman_blue` | 11 × 14.7, 11 tall → 14.3 × 19 | Houses | Slate blue siding, darker blue shingles in the gables. About 8,100 triangles. |
| `house_craftsman_sage` | same | Houses | Sage green version. |

The yard is part of the model, so the front stone wall is about 9.2 m in
front of the house's middle (after the 1.3× scale). On the test street they
sit at x = -20 so the wall lines up behind the stone planters. The colors are
in the `PALETTE.update(...)` at the top of `bth_models/craftsman.py`; add a
new `@model` at the bottom for another color.

## Everyday houses

![The ranch, bungalow and three-story house before and after](../../docs/images/houses_before_after.jpg)

The other five houses, remade with the craftsman houses' detail so the whole
street matches: windows with white trim, sills and bars in the top sash,
corner and belt boards, deep roof overhangs with white bargeboards, knee
braces and rafter tails, shingled gables with vents, porches with white
tapered columns on brick or stone piers, carriage garage doors, chimneys,
porch lights (they glow at night) and bushes. Each keeps its own shape and
colors so the street still has variety. They sit on flat ground (no raised
yard), inside the old models' footprints, so the houses already placed in
the levels just update.

| Model | Size (m) | Notes |
| --- | --- | --- |
| `house_2story_garage_left` | 13.5 × 10.4, 9.3 tall | Sage, long porch on brick piers, front gable over the middle, gabled garage on the left. About 5,000 triangles. |
| `house_2story_garage_right` | 13.6 × 10.4, 9.3 tall | Brick downstairs, slate blue shingles upstairs, gabled entry portico, flower box, wood carriage doors on the right. |
| `house_3story_garage_right` | 14.1 × 10.6, 10.3 tall | Mustard and cream, tall shingled front gable for the third floor, stone porch with a pediment over the steps. |
| `house_ranch` | 14.3 × 10.7, 6.9 tall | One story, low hip roof, brick base, picture window, gabled entry porch, garage under the same roof. |
| `house_suburban` | 7.8 × 8.5, 6.8 tall | Small bungalow: front gable with rust shingles, gabled porch on stone piers to one side, stone chimney. |

They're in `bth_models/houses.py`. Material names matter to the game:
"Roof" in a name gets Christmas lights along its front edges, "Door" (but
not "Garage") is the front door that gets a wreath, "PorchCeiling" gets
swags and "Boxwood" bushes get net lights. Don't use those words for
anything else (a stripe colored "...Roof" would get lights on it). Siding
lines (`courses()`) skip the windows and doors already on the wall, so add
lines after the windows.

### Collision shapes

`kit.Model.collider()` makes a part named `Collision-colonly`. Godot turns
any part whose name ends in `-colonly` into a solid StaticBody3D with exactly
that shape and no visible mesh. Keep the shapes simple (boxes, wedges, side
outlines). Start ramp tips a few centimeters under the ground, so the bike
rolls onto them instead of catching on the edge.

Models with collision shapes need their own scene in `props/` (copy
`props/pond.tscn`). Otherwise **Add new models from assets/** puts a plain box
around the whole thing.

## How it's organized

```
tools/blender/
  make_models.bat        double-click on Windows
  generate_models.py     runs the generators and exports .glb files
  bth_models/
    kit.py               shapes (box, cylinder, ball, wedge, text) and the color palette
    street_details.py    one function per street detail model
    places.py            playground, store, school, pond, skate park, ...
    autumn_street.py     street tree, stone wall, stone planter, leaf litter
    craftsman.py         craftsman houses with their front yards
    houses.py            the other five houses, in the same craftsman detail
    photo_street.py      mailbox, cars, drains, leaf drifts, rocks, shrubs, more street trees
    roads.py             the road tiles, with grass strips and sidewalks
```

Every model follows the same rules as the rest of `assets/`: low poly, flat
colors (no textures), sizes in meters, origin at the bottom center (or at a
pole's base), so it sits on the ground when placed at height 0. Colors are
shared by name in `kit.PALETTE`, and the existing names (Asphalt, Concrete,
FenceWhite, ...) use the same colors as the models already in `assets/`.

**Name models carefully.** The Builder sorts models into groups by file
name: `road_...` is a road tile, names with `house` or `garage` are houses
(1.3× bigger), tree words go to Trees, and `hedge`, `flower`, `lawn` and so on
go to Plants. Watch for hidden words: "streetlight" contains "tree", which is
why the lamp is called `lamp_post`.

### Adding a new group of models

1. Make a new file in `bth_models/`, for example `people.py`.
2. Write one function per model, marked with `@model("name", "people", "notes")`.
   Copy one from `street_details.py` to start.
3. Add `"people"` to `GROUP_FILES` in `bth_models/__init__.py`.
4. Run `make_models.bat people`.

## Cars (`cars.py`)

Rounded cars for parking along the curbs and for driving around (the
Traffic node). Each body is a smooth "loft" of slices from nose to tail, with
a cabin whose windows, roof and pillars are painted by where they are, so
nothing is a plain box. The wheels are separate parts (`WheelFL`, `WheelFR`,
`WheelBL`, `WheelBR`, origin on the axle) so driving cars can spin and steer
them. Keep those names if you change a car. Sizes are real; `props/` and the
driving cars make them 1.3× bigger like the houses.

| Model | Size (m) | Notes |
| --- | --- | --- |
| `car_sedan_white` | 4.8 long | Remade, rounder. |
| `station_wagon` | 5.1 long | Remade. Wood panels on the sides, roof rails. |
| `car_pickup_red` | 6.0 long | Remade. Open bed with a tailgate. |
| `car_pickup_black` | 6.0 long | Same truck in black. |
| `car_minivan_blue` | 5.2 long | New. Sliding door. |
| `car_hatchback_yellow` | 4.1 long | New. Small and round. |
| `car_suv_green` | 5.1 long | New. Roof rack and a spare tire on the back. |

If you remake a car, its `props/<name>.tscn` collision box may need the
same delete-and-re-add as other models (see above).

## Seasonal decorations (`seasonal.py`)

Decorations the yard dresser (`scripts/yard_life/season_decor.gd`) puts out
for each season. Sizes are real; the dresser places them a little bigger
(1.1 to 1.3×) to match the storybook houses. Parts whose material name has
`Glow` in it (`PumpkinGlow`) light up at night when placed in a batch.

| Model | Size (m) | Season | Notes |
| --- | --- | --- | --- |
| `pumpkin_big` | 0.5 | Autumn | One big ribbed pumpkin. |
| `pumpkin_small` | 0.45 wide | Autumn | A pie pumpkin and a little white one, for step ends. |
| `pumpkin_trio` | 0.9 wide | Autumn | Orange, white and green-striped pumpkins and a gourd. |
| `pumpkin_stack` | 0.9 tall | Autumn | Three stacked pumpkins. |
| `jack_o_lantern` | 0.45 | Autumn | Happy carved face (front is -Y); the face glows at night. |
| `hay_bale_pumpkins` | 1.0 long | Autumn | Hay bale with pumpkins and gourds. |
| `corn_stalks` | 2.0 tall | Autumn | Tied bundle of dried corn stalks. |
| `scarecrow` | 1.7 tall | Autumn | Straw hat, plaid shirt, overalls. |
| `wreath_fall` | 0.6 | Autumn | Leaf wreath for a front door (front is -Y). |
| `inflatable_santa` | 2.4 tall | Winter | Waving, with tethers and a fan. |
| `inflatable_snowman` | 2.2 tall | Winter | Top hat, scarf, carrot nose. |
| `inflatable_gingerbread` | 2.0 tall | Winter | Icing trim and gumdrop buttons. |
| `tulip_row` | 2.1 long | Spring | Clumps of tulips in a soil strip. |
| `daffodil_clump` | 0.5 | Spring | Yellow daffodils. |
| `spring_flower_bed` | 3.0 x 1.0 | Spring | Tulips, daffodils, hyacinths and pansies. Back edge is +Y. |
| `spring_pots` | 0.9 wide | Spring | Clay and blue pots of pansies and tulips. |
