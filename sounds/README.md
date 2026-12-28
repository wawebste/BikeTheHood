# Sounds

Every sound here is made by `tools/audio/make_sounds.py` from noise, sine
waves and filters. No recordings or outside sound packs are used, so there
is nothing to credit: the sounds are part of this project and can be used,
changed and shipped with the game freely (treat them as CC0).

To change a sound, edit its recipe in the script and run
`python tools/audio/make_sounds.py` (needs Python 3 and numpy), then open
the project in Godot so it re-imports them.

Loops (tires, chain, hub, skid, wind, crickets) carry their loop points in
the WAV file, and Godot picks them up on import.

Where they're used: `scripts/sound.gd` (menus, leaves, dogs),
`scripts/bike_sounds.gd` (the bike) and `scripts/ambience.gd` (birds,
crickets, owl, wind). The ice cream tune, chimes, sprinkler, splashes and
rain are played by `scripts/life/` and `scripts/traffic/service_truck.gd`. The job tunes are
played by `scripts/quests/`.
