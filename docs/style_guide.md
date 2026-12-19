# Bike the Hood style guide: "Autumn street"

The look we're going for comes from a real photo: kids biking down a
sidewalk on a tree-lined street in the fall. The game keeps that feel but
stays **low-poly and storybook**: flat colors, chunky shapes, no textures,
nothing realistic.

![The test street before and after the autumn look](images/autumn_before_after.jpg)

## What makes the photo feel the way it does

| In the photo | In the game |
| --- | --- |
| Tall street trees with straight trunks and the canopy high up, so the street feels like a tunnel of leaves | `tree_street_oak`, planted in the grass strip, one or two per house, along both sides of the street |
| Gold, orange, rust and olive leaves, never one flat color | Each tree mixes 4 leaf colors. The Season node turns the other trees autumn colors |
| Soft, grey-white overcast sky, light without hard sun | `looks/autumn_overcast.tres` with a dimmer, warm sun and soft, see-through shadows |
| A little haze that makes far-away houses paler | Light fog with aerial perspective |
| Dry, tan-olive grass | Terrain grass `Color(0.56, 0.55, 0.32)` and autumn lawn patches |
| Warm grey concrete sidewalk slabs | Sidewalk and curb concrete darkened from near-white to warm grey |
| Craftsman houses in slate blue, sage and cream with crisp white trim | `house_craftsman_blue` and `house_craftsman_sage`: big front gable, white tapered columns on stone piers, porch railings, and stairs up a raised front yard. Other house sidings made deeper so the white trim pops |
| Stacked stone walls and raised garden beds along the yards | `stone_wall` and `stone_planter` |
| Leaves scattered in the gutter, on the lawns and on the sidewalk | `leaf_litter` patches, plus the leaf piles you can ride through |
| Leaves blown into drifts against the curb | `leaf_drift` along the gutters |
| A grass strip between the curb and the sidewalk, with the street trees growing in it | Every road tile has a 1.2 m grass strip. The street trees, mailboxes, lamp posts and poles stand in it |
| Square sidewalk slabs with dark seams, some lighter than others | Seams every 1.5 m on the road tiles' sidewalks |
| Black metal mailbox on a post with a curly bracket | `mailbox_black` (half the mailboxes on the test street) |
| Storm drain in the curb, river rocks and slate stepping stones | `storm_drain`, `river_rock_strip` |
| Low junipers, little dark evergreen cones, dusty miller beds | `shrub_juniper_groundcover`, `shrub_cone_evergreen`, `flower_bed_dusty_miller` |
| String lights wrapped around the street tree trunks, and trees that aren't all the same | `tree_street_oak_lights` (winter only; every tree wrapped a little differently, see `scripts/tree_lights.gd`) and the half-bare `tree_street_oak_bare`, mixed in with the street oaks |
| Pickups and a white car parked along the curb, a utility pole down the street | `car_pickup_black`, `car_pickup_red`, `car_sedan_white`, `utility_pole` |
| A breezy day: branches moving, a few leaves coming down | Leaf clumps sway (Season node, **Wind**), and a `FallingLeaves` node drops leaves around the camera |

## Palette

Colors are sRGB, the numbers you type into Godot's color picker. (The Blender
generator in `tools/blender/bth_models/kit.py` uses linear numbers, which are
roughly these values squared.)

**Leaves**

| Name | Color | Used for |
| --- | --- | --- |
| Gold | `0.87, 0.66, 0.24` | Most of the canopy |
| Amber | `0.88, 0.52, 0.18` | Canopy |
| Orange | `0.84, 0.45, 0.18` | Canopy, crepe myrtles |
| Rust | `0.68, 0.30, 0.16` | Darker clumps, dogwoods |
| Red | `0.62, 0.24, 0.16` | A few accents. Keep red rare |
| Olive | `0.62, 0.58, 0.28` | Leaves that haven't turned yet |

**Ground and street**

| Name | Color | Used for |
| --- | --- | --- |
| Dry grass | `0.56, 0.55, 0.32` | Terrain grass |
| Straw | `0.66, 0.60, 0.38` | Worn lawn and grass tips |
| Concrete | `0.64, 0.62, 0.59` | Sidewalks, curbs |
| Asphalt | `0.41, 0.42, 0.45` | Road (unchanged) |
| Stone | tan `0.57, 0.50, 0.42`, grey `0.50, 0.49, 0.48`, brown `0.45, 0.37, 0.29` | Walls and planters |
| Mulch | `0.51, 0.40, 0.29` | Garden beds |

**Houses.** Mid-tone siding (slate blue, sage, mustard, cream) with white trim
and dark roofs. Avoid pale pastels: under the overcast light they wash out to
white. Evergreens and shrubs stay green. They're what makes the autumn colors
stand out.

## Light and sky (`looks/autumn_overcast.tres`)

![Before and after the new lighting](images/lighting_before_after.jpg)

- **Sky:** procedural, cool grey-blue at the top fading to a warm off-white
  horizon.
- **Ambient light:** from the sky, energy 0.75, a little warm.
- **Sun:** warm white `1, 0.93, 0.82`, energy 0.9. Shadows are 70% dark and blurred,
  so they read as soft overcast shadows, not hard noon ones.
- **Bounced light (GI):** SDFGI lets light bounce off the ground and walls,
  so the undersides of the tree canopies, porches and eaves go soft and dark
  the way they do on an overcast day. SSIL adds a little color bleeding
  close up (orange leaves tint the ground under them).
- **SSAO** on, so the stones, trunks and porches get soft contact shadows.
- **Tonemap:** Filmic, exposure 0.92. **Glow:** soft light, 0.3, just enough
  to make bright skies and white trim feel airy.
- **Color grade:** contrast 1.1, saturation 1.12, and a small curve
  (`adjustment_color_correction`) that keeps shadows slightly cool and
  highlights slightly warm, like the photo.
- **Fog:** density 0.0045, aerial perspective 0.4. Distance turns slightly
  hazy without hiding the street.

No volumetric fog, no extra lights and no textures.

### Graphics quality (Steam Deck)

The looks are saved at **High**, which is what the editor shows. The
`Graphics` autoload (`scripts/graphics.gd`) turns things down when the game
runs on a smaller machine. Press **F7** in the game to switch; it's saved.

| Quality | Picked for | Bounced light | Contact shadows | Edges |
| --- | --- | --- | --- | --- |
| High | Any PC that isn't a Steam Deck | SDFGI + SSIL | SSAO high | MSAA 4x |
| Medium | Steam Deck (found automatically) | SSIL only | SSAO medium, half size | MSAA 2x |
| Low | Pick with F7 (battery saver) | none | SSAO low | FXAA |

The fog, glow and color grade stay on at every quality, so the game always
has the same feel. If you add a new look, give it the same settings as
`autumn_overcast.tres` and the Graphics node handles the rest.

## Wind and falling leaves

![Photo details before and after](images/photo_details_before_after.jpg)

- **Swaying trees.** The Season node swaps every tree's leaf materials for
  `shaders/leaf_sway.gdshader` with the same color, so the canopies rock
  slowly and flutter a little. Trunks don't move. Turn it off with **Wind**
  on the Season node, or change **Wind Strength** (meters the top of a tree
  moves). New tree leaf materials go in the `LEAVES` list in
  `scripts/season.gd`.
- **Falling leaves.** A `FallingLeaves` node (`scripts/falling_leaves.gd`)
  follows the camera and drops about 150 leaves at a time in autumn colors.
  In winter it drops snowflakes instead (**Snowflakes**, **Snow Speed**). It
  stops in spring and summer. Change **Leaves**, **Fall Speed** and **Breeze** in the
  Inspector.

Both are cheap enough for the Steam Deck: the leaves are 2 triangles each and
drawn by the GPU, and the sway is a few lines in a shader.

## Day and night

![The test street in the afternoon and at night](images/day_and_night.jpg)

A **DayNight** node (`scripts/day_night.gd`, in the test street and the
new-neighborhood template) runs the clock. The level starts at 2:30 in the
afternoon. A day (6 AM to 8 PM) takes 8 real minutes and a night takes 3,
so kids are soon back in daylight. Press **F8** in the game to jump ahead 3
hours.

- The sun crosses the sky and turns warm and low at sunrise and sunset.
- At night the sky and the fill light dim, and a cool blue moonlight keeps
  the street easy to see.
- At dusk the night lights come on: the string lights on
  `tree_street_oak_lights` (in winter) and the lamp posts glow, and each has a small
  warm light (an OmniLight3D in the `night_lights` group, no shadows).
  Put any light in that group to have it turn on at night.

Change the start time, the day and night lengths, and how bright the night
is on the DayNight node in the Inspector.

## Shapes and materials

- Flat colors only. Each material is one color plus roughness, with no
  textures or normal maps.
- Low-poly, faceted, chunky. Leaf clumps are squashed low-poly balls, stones
  are bevelled boxes and leaves are flat diamonds.
- Big readable shapes first: the tree trunks, canopy and street should read
  from the kid camera. Little things (leaves, stones) add texture in groups.
- Keep models light. A tree is about 1,100 triangles, a 4 m wall about
  2,400 and a leaf patch about 340.

## The Season node

Every level has a **Season** node (the test street and new neighborhoods
have one already). Pick **Spring**, **Summer**, **Autumn** or **Winter** in
the Inspector (players pick one in Settings):

- The sky, sun and grass switch to that season's settings.
- Tree leaves (and lawn patches) change color in the 3D view and in the
  game. The models themselves aren't changed, so you can switch back any time.
- `tree_street_oak` is autumn by default and turns green in summer.
- Spring looks like summer for now. It has its own settings in the Inspector
  (Spring group) for when it gets its own look.
- Winter has a cold gray sky (`looks/winter_overcast.tres`), snow on the
  ground, lawns and leaf piles, bare leafy trees (evergreens keep their
  needles; turn off **Bare Trees In Winter** for brown leaves instead), and
  snow falling instead of leaves.
- The Christmas lights on the houses only show in winter.

To give another model season colors, add its material names to the `AUTUMN`,
`SUMMER` or `WINTER` lists in `scripts/season.gd`. Leaves that drop in winter
go in the `BARE` list.
