# Bike the Hood

A neighborhood biking game for kids, built with **Godot 4** (4.4 or newer).

## Getting started

1. Install Godot 4 (standard version, not .NET) from https://godotengine.org/download.
2. In Godot's Project Manager, click **Import** and pick this folder's `project.godot`.
3. The first time it opens, Godot imports all the models (takes a few seconds).
4. Press **F5** (or the ▶ Play button). The start screen comes up; pick
   **Ride!** to ride around the neighborhood. **F6** on
   `scenes/neighborhood.tscn` skips the start screen.

### Controls

| Action | Keyboard | Gamepad / Steam Deck |
| --- | --- | --- |
| Go (pedal) | W or ↑ | A (bottom button) |
| Stop, single speed | S or ↓ | L2 or R2 |
| Rear brake, 6 speed | S or ↓ | L2 (left trigger) |
| Front brake, 6 speed | F | R2 (right trigger) |
| Gear up / down, 6 speed | R / Q | R1 / L1 (bumpers) |
| Steer | A D or ← → | Left stick |
| Bunny hop (hold for a higher hop) | Space | B (right button) |
| Wheelie (hold) | Shift | X (left button) |
| Ring the bell (say yes to a job, ask a friend to ride) | E | Y |
| Open the map | M | D-pad up, or View |
| Look around | Mouse (click the game window first) | Right stick (click it to snap back) |
| Pause menu | Esc | Start / Menu (☰) |

**Two bikes.** *My Bike* on the start screen, or the *Bike* button in the pause
menu, switches between a single speed (go and stop) and a 6 speed (gears, a
rear brake and a front brake). A badge in the corner shows the 6 speed's gear,
and its arrows light up when another gear would be faster. Low gears start
quickly and climb hills well but top out early; high gears are slow to get going
and bog down on hills but are the fastest on the flat. Each gear's speed,
acceleration and hill slowdown are in the **Gears** group on the BikePlayer node.

**Brakes and skids.** A quick squeeze just slows the bike. Holding the brake
longer locks the tire and the skid grows: the back swings further around when
you steer, and the marks, dust and sound get bigger. Let go, and the bike rides
off the way it points. The front brake stops quicker, dips the nose, and slides
the front tire if it's held, which makes it hard to steer. After a stop, keep
holding the brake (the rear one on the 6 speed) to back up. The timings are in
the **Brakes** group.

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

`scenes/title_screen.tscn` is the game's first scene. The neighborhood
you last rode in plays behind the menu, with the player's bike parked in the road.

* **Ride!** swoops the camera down behind the bike and hands you the controls.
* **Neighborhoods** opens "Where to ride?" (see Neighborhoods, below).
* **My Bike** picks a single speed or a 6 speed, the bike color, helmet color and mohawk. The parked bike
  changes as you move over the colors.
* **Settings**: graphics quality (same as F7), windy trees, season, sound
  volume and full screen (full screen is hidden on a Steam Deck).
* **Quit** (hidden on a Steam Deck, which has its own quit).

Menus work with a mouse, the keyboard (arrows, Enter, Esc) and a gamepad
(D-pad or left stick, A to choose, B to go back). In a level, Esc or Start
opens the pause menu (Keep Riding, Neighborhoods, Bike, How to Ride, Settings,
Start Screen).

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

## Neighborhoods

![Where to ride?](docs/images/where_to_ride.jpg)

The game can have as many neighborhoods as you like. **Where to ride?** shows
a card for each one; pick a card and a loading screen comes up while the
place gets ready. There are three ways there:

* **Neighborhoods** on the start screen,
* **Neighborhoods** in the pause menu,
* riding through a **gate**. In Acorn Hills, take the dirt trail beside the
  corner store into the woods. In Maple Block, ride south past the corner
  behind where you start.

**Your own levels show up by themselves.** Anything in `scenes/levels/`,
where the Builder's **New neighborhood...** saves, gets a card named after
its file (`maple_street.tscn` is "Maple Street"). The first time you ride
there the game takes a photo for the card. To choose the name, a line about
the place, the picture and the order yourself, make a **NeighborhoodInfo**
next to the level: in the FileSystem panel, right click the folder, **Create
New → Resource → NeighborhoodInfo**, and save it as
`maple_street_info.tres`. The two that come with the game are
`scenes/neighborhood_info.tres` and `scenes/test_street_info.tres`; change
their names there.

To put a gate in a level, place **neighborhood_gate** (under Props in the
Builder) with the writing facing the riders coming up to it, and about 8 m of
flat, open ground in front. It lets the player choose where to go; to make it
lead to one place, click it and set **Goes To** in the Inspector. Riding out
of one gate brings you in at the other neighborhood's gate, if it has one.

The code is in `scripts/neighborhoods.gd` (finding levels), `scripts/game.gd`
(`travel_to`), `ui/travel_screen.gd` (both screens) and
`scripts/neighborhood_gate.gd`.

## Folder layout

| Folder | What's in it |
| --- | --- |
| `assets/` | The original `.glb` models exported from Blender. |
| `props/` | One ready-to-use scene per model. **Build levels from these, not from `assets/`.** |
| `scenes/` | Levels and the player. `neighborhood.tscn` is the default neighborhood (with its built streets in `neighborhood_streets.res`), `test_street.tscn` the older grid street, `levels/` holds the ones you make. |
| `tools/` | `make_neighborhood.gd` builds the default neighborhood; `add_hardhat_hollow.gd` adds the construction site to one; `add_neighborhood_gate.gd` added the trails and gates; `blender/` makes the models. |
| `scripts/` | Game code (`bike_player.gd`, `bike_animator.gd`, `rider_rig.gd`, `road_grid.gd`). |
| `addons/neighborhood_builder/` | The Builder panel and the Map tab (an editor plugin; the Map tab is in `map/`). |
| `quests/` | The delivery and pickup jobs, one file each. |
| `looks/` | Sky and light settings: `autumn_overcast.tres` and `summer_sunny.tres`. |
| `docs/` | `style_guide.md`: the game's look (colors, light, shapes). |

## The look: autumn street

The game's look comes from a photo of kids biking on a tree-lined street in
the fall, made low-poly and storybook. Read `docs/style_guide.md` for the
colors, light and shapes.

Every level has a **Season** node. Click it and pick **Spring**, **Summer**,
**Autumn** or **Winter** in the Inspector (in the game, pick it in Settings).
The sky, sun, grass and tree leaves change to match, in the editor and in the
game. Winter brings snow and bare trees, and the Christmas lights only show
in winter.

Each season has its own decorations (put out by **Dress the yards**, below):
pumpkins, jack-o'-lanterns, hay bales, corn stalks, scarecrows and door
wreaths in the fall; blow-up Santas, snowmen and gingerbread kids in winter
(they glow at night and wobble in the wind); tulips, daffodils and flower
pots in spring. Summer has the beating sun instead: brighter, warmer light,
sun glare and lens flare when you ride toward the sun, and heat shimmer over
the far street (untick **Summer Glare** on the Season node to turn it off).

## The neighborhood

![The neighborhood from above](docs/images/neighborhood_overview.jpg)

![Riding Maple Way](docs/images/neighborhood_ride.jpg)

`scenes/neighborhood.tscn` is about 600 × 600 m, with woods all around the
edge (you can't ride out of town). There's no road grid: the streets wind
over the hills.

* **Acorn Loop** goes all the way around, and **Maple Way** winds through
  the middle from one end of the loop to the other.
* Seven cul-de-sacs: **Hilltop Court** climbs the big hill in the
  north-east, then Pine, Owl, Acorn, Birch and Fox Courts, and **School
  Lane**, which ends at the school.
* The **park** in the middle has the pond, the playground, the skate park
  and BMX jumps. The **corner store** is at the west end of Maple Way, and
  there's a **treehouse** in the woods behind Pine Court.
* About 125 houses with street trees in the grass strip, lamps, mailboxes,
  parked cars, stop signs, leaves along the curbs and leaf piles to ride
  through, plus the neighbors, kids on bikes and scooters, pets and
  squirrels.

* **Hardhat Hollow**, past the woods east of Acorn Loop, is still being
  built. Hardhat Lane is paved as far as the trees, then the paving stops
  and it carries on as a dirt road (gravel and curbs down on the first
  stretch, then plain dirt) with a dirt loop, **Cement Circle**. Houses stand
  at every stage: staked-out lots, a hole being dug with the excavator,
  a bare foundation, wood stud walls, walls with roof trusses, and wrapped
  up with the windows in. There are dirt piles to jump, a big concrete pipe
  to ride through, the builder's office and porta-potties, cones, a
  ROAD CLOSED barricade at the end, a bulldozer, a dump truck and a cement
  mixer. You can ride right into the house frames through the front door
  or the garage.

It was made by `tools/make_neighborhood.gd`
(`godot --headless -s tools/make_neighborhood.gd`), which always makes the
same neighborhood. **Running it again throws away changes you made to the
level by hand**, so once you start changing it in the editor, keep it that
way.

Houses sit on the hills the way real ones do: each house (and the store
and school) gets a flat pad at its floor height, its front yard slopes
evenly from the sidewalk up or down to the porch, and the side and back
yards bank back into the hills. This happens by itself whenever the streets
are rebuilt, and when you place a house with the Builder in a level that has
streets (it doesn't matter which way the house faces). If you move a house
some other way, like dragging it in the editor, click **Rebuild streets**
in the Builder panel to fit its yard again.

Big levels stay smooth on the Steam Deck because:

* The **DrawDistance** node stops drawing small things when they're far
  away (mailboxes first, then cars and trees; houses stay in view longer).
  It's gentler on High than on Low (F7).
* The woods and the trees in the back yards are **TreeScatter** nodes:
  hundreds of trees drawn in a few batches.
* The streets are cut into 64 m pieces, so only the ones in view are drawn.
* People and pets stop moving and aren't drawn when you're more than 55 m
  away.

### What's going on in the neighborhood

![The ice cream truck, the garbage truck, jump rope, a yard sale, a sprinkler and an open garage](docs/images/life_by_day.jpg)

Every level with a **Season** node comes to life by itself while you play
(the `Life` autoload adds a **NeighborhoodLife** node, `scripts/life/`).
Nothing is saved into the level.

* **Trucks** (part of the Traffic node, so they follow the *Cars driving*
  setting): the ice cream truck plays its tune and pulls over near you. Roll
  up to its window and stop to get a cone. The mail truck stops at the
  mailboxes and the garbage truck lifts and empties the bins. They go home at
  night; no ice cream in winter or in the rain.
* **Kids** play catch, shoot hoops, jump rope and draw with chalk. In winter
  they throw a snowball. **Neighbors** sit on their porches and wave.
* **Yard sales** (they move every morning) and **open garages**.
* **Sprinklers** you can ride through, flags, pinwheels and wind chimes.
* **Robins** that fly off when you come close, **butterflies** in spring and
  summer, **fireflies** on spring and summer nights.
* **Windows** light up at dusk, room by room, and go dark at bedtime.
* Drifting **clouds**, and **chimney smoke** in fall and winter.
* **Rain showers** every few minutes, with puddles to splash through and
  umbrellas. Press **F9** to start or stop one. *Rain showers* in Settings
  turns them off. It never rains in winter.

![Rain, an umbrella, dusk and night](docs/images/life_rain_and_night.jpg)

To turn parts off in one level, add a NeighborhoodLife node to it yourself
and untick them in the Inspector. The porch furniture, flags and yard sale
tables are in the Builder too, if you want to place some by hand.

## Delivery and pickup jobs

![A job offer, the ride there, the hand-over and the map](docs/images/quests.jpg)

Every neighborhood has a **home** and jobs to do from there:

1. Ride home (the blue house on the map) and stop in the blue ring. Someone
   asks you to do a job. **Ring the bell** to say yes, or ride away.
2. An orange line on the map shows the way. In the street, an orange ring, a
   beam of light and a pin mark the house, and a neighbor waves you over.
3. Slow down in the ring and the thing changes hands by itself.

There are three kinds: **deliveries** (home to a house), **pickups** (fetch
something and bring it home) and **rounds** (a few houses in a row, like the
paper round). Things ride in a crate on the back of the bike. There's no
clock and you can't fail; *Drop This Job* in the pause menu gives one up.
The first jobs are close to home and later ones go farther. How many you've
done is saved.

Every house has an **address** and a family ("the Garcias, 50 Maple Way"),
worked out from its street. They're only shown on the job's card, not on the
houses. It all works by itself in neighborhoods you make, too:

* **Your home** is the house nearest to where the bike starts. To pick
  another, click the house in the level, and in the Inspector choose **Add
  Metadata**, name it `player_home`, type **bool**, and tick it.
* **To name a family yourself**, add metadata `family` (type **String**) with
  their last name, like `Webster`.
* **To make a new job**, right click the `quests` folder in the FileSystem
  panel, **Create New → Resource → Quest**, and fill in what's carried, its
  model and what people say (`{family}` becomes the neighbors' name). Save it
  in that folder and it's in the game.
* To turn jobs off in a level, add a NeighborhoodLife node and untick
  **Quests**.

The code is in `scripts/quests/`, the map is `ui/street_map_view.gd` and the
cards are `ui/quest_hud.gd`.

## Riding with friends

![Asking at a house, a friend coming out, riding together and saying goodbye](docs/images/riding_with_friends.jpg)

A kid lives in every house but yours. **Stop out front and ring the bell**: one
time in three they can play. They ride out from behind the house, keep you
company for two and a half to four minutes, then say goodbye and ride home.
The other times someone tells you why they can't, and you can ask there again
after a minute.

Up to two friends can ride along, one on each side. Where there's no room
beside you they drop in behind, right where your bike went. You can do jobs
together; at your own house the bell is only for jobs.

To change the odds, how long they stay, the names or what they say, edit the
top of `scripts/friends/friends.gd`. To turn friends off in a level, add a
NeighborhoodLife node and untick **Friends**.

## Building a neighborhood

The project comes with a **Neighborhood Builder** panel for making levels.
It's turned on already. If you don't see it, go to **Project → Project
Settings → Plugins** and tick **Neighborhood Builder**.

### Find the panel

The panel is called **Builder**. It's a tab next to **Inspector** on the
right side of the editor. Click the tab to open it. You'll see a list of
pictures: every road, house, tree, plant and prop you can use.

### Draw it from above: the Map tab

![The Map tab](docs/images/map_tab.jpg)

The quickest way to make a neighborhood is to draw it flat. Click **Map** at
the top of the editor, next to 2D and 3D.

1. **New...** asks for a name, a size (320, 440 or 600 m across) and the
   ground (flat, gentle hills or big hills).
2. **Street**: click along where the street goes and double-click to finish.
   Click another street to join it, or the street's first point to make a
   loop. Dead ends become cul-de-sacs (untick that on the right if you don't
   want them).
3. **Row of houses**: point at a street to see the houses it has room for,
   and click to put them all down. **House** adds one at a time. They turn to
   face the street by themselves.
4. **Place** has the school, the store, ponds, playgrounds, the skate park
   and so on, **Trees** plants trees (hold and drag), and **Bike start** sets
   where you begin.
5. **Build the neighborhood** makes it 3D: the streets are cut into the
   hills, every house gets its yard, and street trees, lamps, mailboxes, cars,
   neighbors, pets, the woods round the edge and the lived-in yards are filled
   in. Untick anything you don't want under **Build fills these in**.
6. **Ride it** saves and starts the game there.

**Move** changes things afterwards. Click a street and drag its yellow dots to
bend it (streets that end on it come along); double-click the street to add a
dot. Drag houses along the street. **R** turns a piece, **Delete** removes
it, **Ctrl+Z** undoes. Anything drawn red is standing on a street or on
something else. The mouse wheel zooms, the right or middle button scrolls, and
**F** shows everything.

The map and the 3D view are the same level, so you can switch back and forth:
draw it here, then add a fence or shape a hill with the Builder panel. Good to
know:

* Changes are built when you press Build, save, or leave the Map tab.
* Building again replaces everything it filled in. What you placed yourself
  stays, and so does a filled-in piece you moved by hand. One you only
  *erased* in 3D comes back with the next build, so move it or untick its box.
* The map also opens levels made another way, like the big neighborhood.
  There the boxes start unticked, so nothing gets added.
* A picture of the map is saved next to the level as `<level>_map.png`.

### Start a new neighborhood

(Or draw one from above, as described just before this.)


1. In the Builder panel, click **New neighborhood...**
2. Type a name, like `maple_street`, and click **Make it**.
3. Godot opens the new level. It already has grass you can shape into
   hills, sky, sunshine and the bike, so you can press **F6** (play this
   scene) at any time to ride it.

New levels are saved in `scenes/levels/`. You can also build in the
existing `scenes/neighborhood.tscn` or `scenes/test_street.tscn`.

### The tools

| Tool | What it does |
| --- | --- |
| **Select** | Normal Godot. The builder stays out of the way. |
| **Place** | Click in the 3D view to put down one piece. |
| **Paint** | Hold the left mouse button and drag to put down lots of pieces. |
| **Erase** | Point at a piece (it turns red) and click, or drag over many. |
| **Street** | Click points on the ground to draw a curvy street (see Streets below). |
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

### Streets (curvy roads)

Streets are drawn, not snapped to a grid. They can bend any way, go up and
down hills, meet other streets and end in a cul-de-sac.

1. Pick **Street** in the Builder panel. A yellow circle shows how wide the
   street is (16 m, like the road tiles).
2. Click on the ground where the street starts, then click along where it
   should go. Each click adds a point; the street bends smoothly through
   them. **Backspace** takes back the last point.
3. **Double-click** (or press **Enter**) to finish.

* **Start or finish on another street** (click on it) and the two join up
  into a crossing with rounded curb corners.
* A street that ends anywhere else becomes a **cul-de-sac** (a round
  turnaround with a little grass island), unless you untick **End new
  streets in a cul-de-sac**.
* To change a street later, click it in the Scene panel (they're under
  **Streets**) and drag its points in the 3D view, like any Path3D. In the
  Inspector you can make either end a cul-de-sac (**Start End** / **Finish
  End**), change the cul-de-sac's size or island, how steep it may get
  (**Max Grade**), or turn off **Follow Ground** to set each point's height
  yourself.
* Streets follow the hills by themselves, smoothed so they're never too
  steep (10% at most), and the ground is cut and filled to fit them. Shape
  the hills with Raise and Lower and the streets follow.
* The streets rebuild by themselves a moment after you change one. On a
  big level that takes a few seconds; to stop it, select **Streets** and
  untick **Auto Rebuild**, then click **Rebuild streets** in the Builder
  panel when you're done.
* The built streets are saved next to the level as `<level>_streets.res`.
  Keep that file with the level.

The bike rides on the streets themselves: curbs are low bumps you can roll
up, not walls.

### Lived-in yards

Click **Dress the yards** in the Builder panel (under Streets) and it fills
in the little things that make a street look lived in, based on where the
streets, houses and trees are:

* mulch around the street trees and most yard trees,
* flower beds along the front of houses, bushes, hostas, ferns and fall mums,
* concrete joining driveways and front walks to the sidewalk, solid to ride
  on (plants, mailboxes and bins in the way move onto the grass beside it),
* fall leaves in the gutters, over the grass strips and on the sidewalks
  (fall only; the lawns get loose leaves too),
* at about half the houses (most of them near where the bike starts), the
  things kids leave out: bikes dropped in the grass or on a kickstand, a
  scooter, a wagon, a trike, balls, a skateboard, and chalk drawings on the
  driveway or the sidewalk (hidden under the snow in winter),
* decorations for each season: pumpkins on porches beside the front door
  and on the step ends, fall wreaths on doors and the odd hay bale,
  corn stalks or scarecrow in the yard; inflatables on about half the front
  lawns (nearly all near where the bike starts); spring flower beds along
  the houses, tulips lining the front walks, daffodils around the trees and
  pots of flowers on the porches. It finds each house's door, porch and
  steps from the model, so new houses get decorated too.

It all goes in one **YardLife** node, in cheap batches. Press the button
again after moving houses or streets: it replaces what it made last time.
Every piece is also a normal prop in the palette (Plants and Props) if you
want to place one by hand. The YardLife node also gives the grass, the grass
strip and the pavement their texture (patchy grass, worn asphalt); untick
**Ground Detail** on it for the old flat colors.

To dress the default neighborhood again from the command line:
`godot --headless -s tools/dress_yards.gd`.

### Building sites

The **Construction** group in the palette has the house frames (four
stages), dirt and gravel piles, concrete pipes, lumber, cones, barrels,
barricades, safety fence, the office, porta-potty, dumpster, lot stakes and
signs, and the machines. They go under a **Construction** node.

* Tick **...or the paving stops (still being built)** under Streets before
  drawing a street: it ends in a straight line instead of a cul-de-sac, and
  a **DirtRoad** carries on from it. A dirt road scrapes the ground flat and
  bare as it goes. Drag its points to move it; set **Gravel Length** and
  **Curb Length** on it for how far the gravel and curbs are done.
* Any street can stop like this: set its **Finish End** (or Start End) to
  **Paving Stops**.
* The ground has a **Bare Color** for dug-up dirt (it gets snowy in winter).

`tools/add_hardhat_hollow.gd` adds Hardhat Hollow to a neighborhood that
doesn't have it yet, keeping everything else where it is
(`godot --headless -s tools/add_hardhat_hollow.gd`).

### Road tiles (the old grid roads)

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
* Holding the brake at speed skids the tire: it locks, dust puffs up and dark
  rubber marks are left on the ground, bigger the longer the brake is held.
  The marks fade after a while. Turning hard at top speed skids a little too.
* The front brake dips the nose, and holding it lifts the back wheel a bit.
* On the 6 speed the pedals spin fast in low gears and slowly in high ones.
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
