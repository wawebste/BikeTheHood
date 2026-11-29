"""Make Bike the Hood models in Blender and save them as .glb files in assets/.

Easiest: double-click make_models.bat (Windows) in this folder.

From a command line:
    blender --background --python tools/blender/generate_models.py
    blender --background --python tools/blender/generate_models.py -- street
    blender --background --python tools/blender/generate_models.py -- lamp_post bench
    blender --background --python tools/blender/generate_models.py -- --list

From inside Blender: open this file in the Scripting tab and press Run
(the play button). It makes everything in ONLY below, or every model if ONLY
is empty, without touching what's in your open Blender file.

After it runs, open Godot. It imports the new .glb files by itself; then click
"Add new models from assets/" in the Builder panel to put them in the palette.
"""

import os
import sys
import time

# Pick what to make when running from Blender's Scripting tab, for example
# ONLY = ["street"] or ONLY = ["lamp_post", "bench"]. Empty means everything.
ONLY = []


def _here():
    try:
        return os.path.dirname(os.path.abspath(__file__))
    except NameError:
        pass
    import bpy
    for text in bpy.data.texts:  # Scripting tab: find this file's real path
        if text.filepath and text.filepath.endswith("generate_models.py"):
            return os.path.dirname(bpy.path.abspath(text.filepath))
    raise RuntimeError("Save generate_models.py inside the BikeTheHood/tools/blender folder and open it from there.")


HERE = _here()
if HERE not in sys.path:
    sys.path.insert(0, HERE)
# Forget old copies so edits are picked up when re-running inside Blender.
for mod_name in [m for m in sys.modules if m == "bth_models" or m.startswith("bth_models.")]:
    del sys.modules[mod_name]

import bpy  # noqa: E402

import bth_models  # noqa: E402
from bth_models import kit  # noqa: E402

DEFAULT_OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets"))


def _args():
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1:]
    return list(ONLY)


def pick(models, wanted):
    if not wanted:
        return list(models)
    out = []
    for w in wanted:
        hits = [n for n, (group, _, _) in models.items() if n == w or group == w]
        if not hits:
            raise SystemExit(f"Don't know a model or group called '{w}'. Try --list.")
        out.extend(h for h in hits if h not in out)
    return out


def export_one(scene, coll, name, fn, out_dir):
    try:
        m = fn(kit.Model(name))
        root = m.finish(coll)
        mn, mx = kit.bounds(root)
        # Make sure it sits on the ground: lowest point at height 0.
        # (Road tiles keep road_straight's layout, which dips 5 cm below.)
        if not name.startswith("road_") and abs(mn.z) > 0.0005:
            root.data.transform(kit.Matrix.Translation((0, 0, -mn.z)))
            for c in root.children:
                c.location.z -= mn.z
            mn, mx = kit.bounds(root)
        path = os.path.join(out_dir, name + ".glb")
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            use_active_scene=True,
            use_active_collection=True,  # only this model, nothing else
            export_apply=True,
            export_yup=True,
            export_animations=False,
            export_cameras=False,
            export_lights=False,
        )
        return path, kit.triangle_count(root), mx - mn
    finally:
        clear(scene)


def clear(scene):
    objs = list(scene.objects)
    meshes = [o.data for o in objs]
    for o in objs:
        bpy.data.objects.remove(o)
    for me in meshes:
        if me.users == 0:
            bpy.data.meshes.remove(me)


def main():
    args = _args()
    out_dir = DEFAULT_OUT
    if "--out" in args:
        i = args.index("--out")
        out_dir = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    models = bth_models.load_all()
    if "--list" in args:
        for n, (group, _, notes) in models.items():
            print(f"{group:8} {n:20} {notes}")
        return
    os.makedirs(out_dir, exist_ok=True)
    names = pick(models, args)
    print(f"\nMaking {len(names)} model(s) in {out_dir}\n")
    start = time.time()
    # Work in a scene of our own, so whatever is open in Blender is left alone.
    window = bpy.context.window
    old_scene = window.scene if window else None
    scene = bpy.data.scenes.new("BTH_Generator")
    if window:
        window.scene = scene
    coll = bpy.data.collections.new("BTH_Model")
    scene.collection.children.link(coll)
    layer = scene.view_layers[0]
    layer.active_layer_collection = layer.layer_collection.children[coll.name]
    try:
        for n in names:
            group, fn, _ = models[n]
            path, tris, size = export_one(scene, coll, n, fn, out_dir)
            # Blender X, Y, Z = Godot width, depth, height
            print(f"  {n + '.glb':24} {tris:5} triangles   {size.x:.2f} wide x {size.y:.2f} deep x {size.z:.2f} tall (m)")
    finally:
        if window and old_scene:
            window.scene = old_scene
        bpy.data.scenes.remove(scene)
        bpy.data.collections.remove(coll)
    print(f"\nDone in {time.time() - start:.1f} s. Open Godot and click 'Add new models from assets/' in the Builder panel.\n")


main()
