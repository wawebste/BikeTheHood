"""Building blocks for making Bike the Hood models in Blender.

Every model is made from simple shapes (boxes, cylinders, wedges, text) with
flat colors and no textures, to match the low-poly models in assets/.

Directions, so models line up with the rest of the game:
  * Blender is Z up. The glTF exporter turns that into Godot's Y up.
  * The FRONT of a model faces Blender -Y, which is Godot +Z (the same way
    the houses face).
  * Sizes are in meters. The origin is at the bottom center (or at a pole's
    base), so placing a model at height 0 puts it on the ground.
"""

import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

# --- Colors ------------------------------------------------------------------
# name: (red, green, blue, roughness, metallic). Colors are linear 0-1, the
# same numbers the existing models use. Reusing a name gives the same color
# everywhere (Concrete, Asphalt, FenceWhite, ... match the models in assets/).
PALETTE = {
    # Matches existing models
    "Asphalt": (0.14, 0.15, 0.17, 0.90, 0.0),
    "Concrete": (0.37, 0.35, 0.31, 0.85, 0.0),  # warm grey (docs/style_guide.md)
    "RoadLine": (0.92, 0.72, 0.15, 0.60, 0.0),
    "DrivewayConcrete": (0.42, 0.40, 0.36, 0.85, 0.0),
    "FenceWhite": (0.95, 0.95, 0.93, 0.65, 0.0),
    "WhiteTrim": (0.94, 0.94, 0.92, 0.60, 0.0),
    "GarageDoor": (0.88, 0.88, 0.86, 0.65, 0.0),
    "WindowGlass": (0.45, 0.70, 0.85, 0.20, 0.0),
    "BoxwoodGreen": (0.18, 0.44, 0.19, 0.85, 0.0),
    "BoxwoodLight": (0.24, 0.52, 0.23, 0.82, 0.0),
    "HedgeStem": (0.34, 0.22, 0.13, 0.92, 0.0),
    "PostWood": (0.45, 0.30, 0.18, 0.88, 0.0),
    # New
    "CrosswalkWhite": (0.92, 0.92, 0.90, 0.60, 0.0),
    "ConcreteJoint": (0.42, 0.42, 0.40, 0.90, 0.0),
    "PoleGreen": (0.10, 0.20, 0.16, 0.50, 0.4),
    "LampGlow": (1.00, 0.86, 0.55, 0.40, 0.0),
    "MetalGrey": (0.55, 0.57, 0.60, 0.40, 0.7),
    "DarkMetal": (0.10, 0.10, 0.11, 0.50, 0.6),
    "StopRed": (0.80, 0.06, 0.05, 0.50, 0.0),
    "SignWhite": (0.95, 0.95, 0.95, 0.50, 0.0),
    "GarageSiding": (0.86, 0.72, 0.42, 0.80, 0.0),
    "GarageRoof": (0.30, 0.27, 0.28, 0.90, 0.0),
    "HoopOrange": (0.95, 0.35, 0.05, 0.40, 0.3),
    "NetWhite": (0.95, 0.95, 0.95, 0.80, 0.0),
    "HoopBase": (0.10, 0.18, 0.40, 0.60, 0.0),
    "SprinklerYellow": (0.98, 0.78, 0.08, 0.45, 0.0),
    "HoseGreen": (0.10, 0.50, 0.15, 0.50, 0.0),
    "Mulch": (0.22, 0.13, 0.07, 0.95, 0.0),
    "BedEdge": (0.55, 0.30, 0.22, 0.90, 0.0),
    "LeafGreen": (0.20, 0.50, 0.18, 0.80, 0.0),
    "FlowerRed": (0.90, 0.12, 0.12, 0.60, 0.0),
    "FlowerYellow": (0.98, 0.80, 0.10, 0.60, 0.0),
    "FlowerPink": (0.95, 0.45, 0.65, 0.60, 0.0),
    "FlowerPurple": (0.50, 0.25, 0.80, 0.60, 0.0),
    "FlowerWhite": (0.96, 0.96, 0.94, 0.60, 0.0),
    "BenchWood": (0.62, 0.40, 0.22, 0.85, 0.0),
    "PicnicWood": (0.52, 0.32, 0.18, 0.88, 0.0),
    "StandWood": (0.80, 0.62, 0.40, 0.85, 0.0),
    "StandWhite": (0.96, 0.95, 0.90, 0.70, 0.0),
    "LemonYellow": (1.00, 0.85, 0.10, 0.55, 0.0),
    "SignBlue": (0.10, 0.25, 0.65, 0.60, 0.0),
    "CupRed": (0.85, 0.15, 0.15, 0.50, 0.0),
    "LeafOrange": (0.90, 0.38, 0.06, 0.80, 0.0),
    "LeafRed": (0.70, 0.10, 0.05, 0.80, 0.0),
    "LeafYellow": (0.95, 0.70, 0.12, 0.80, 0.0),
    "LeafBrown": (0.42, 0.22, 0.08, 0.90, 0.0),
    # Places to discover
    "PlayRed": (0.85, 0.12, 0.10, 0.45, 0.0),
    "PlayBlue": (0.10, 0.35, 0.80, 0.45, 0.0),
    "PlayYellow": (0.98, 0.78, 0.10, 0.45, 0.0),
    "PlayGreen": (0.15, 0.60, 0.25, 0.45, 0.0),
    "Sand": (0.86, 0.74, 0.50, 0.95, 0.0),
    "WoodChips": (0.50, 0.33, 0.18, 0.95, 0.0),
    "Plank": (0.66, 0.48, 0.30, 0.85, 0.0),
    "OldPlank": (0.48, 0.40, 0.32, 0.90, 0.0),
    "Brick": (0.62, 0.24, 0.18, 0.88, 0.0),
    "StoreGreen": (0.18, 0.42, 0.32, 0.70, 0.0),
    "AwningRed": (0.86, 0.14, 0.12, 0.70, 0.0),
    "RoofTar": (0.22, 0.22, 0.24, 0.95, 0.0),
    "Water": (0.12, 0.42, 0.62, 0.10, 0.0),
    "GrassBank": (0.22, 0.48, 0.18, 0.90, 0.0),
    "Rock": (0.50, 0.50, 0.48, 0.90, 0.0),
    "LilyPad": (0.20, 0.55, 0.20, 0.70, 0.0),
    "Reed": (0.45, 0.55, 0.22, 0.85, 0.0),
    "Cattail": (0.35, 0.20, 0.10, 0.90, 0.0),
    "DuckWhite": (0.96, 0.96, 0.94, 0.60, 0.0),
    "BeakOrange": (0.98, 0.55, 0.05, 0.50, 0.0),
    "SkateConcrete": (0.70, 0.70, 0.68, 0.80, 0.0),
    "Dirt": (0.52, 0.34, 0.18, 0.95, 0.0),
    "Bark": (0.36, 0.24, 0.14, 0.92, 0.0),
    "CanopyGreen": (0.20, 0.50, 0.18, 0.85, 0.0),
    "CanopyLight": (0.30, 0.60, 0.22, 0.85, 0.0),
    "Blanket": (0.25, 0.45, 0.80, 0.90, 0.0),
    "BlanketStripe": (0.95, 0.85, 0.30, 0.90, 0.0),
    "FlagRed": (0.80, 0.10, 0.12, 0.70, 0.0),
    "FlagBlue": (0.12, 0.20, 0.55, 0.70, 0.0),
    # Autumn street (see docs/style_guide.md)
    "StreetOakBark": (0.15, 0.13, 0.10, 0.92, 0.0),
    "StreetOakGold": (0.74, 0.40, 0.045, 0.85, 0.0),
    "StreetOakAmber": (0.75, 0.24, 0.03, 0.85, 0.0),
    "StreetOakRust": (0.43, 0.07, 0.022, 0.85, 0.0),
    "StreetOakOlive": (0.35, 0.30, 0.06, 0.85, 0.0),
    "StoneTan": (0.28, 0.22, 0.15, 0.95, 0.0),
    "StoneGrey": (0.21, 0.20, 0.19, 0.95, 0.0),
    "StoneBrown": (0.165, 0.11, 0.07, 0.95, 0.0),
    "StoneCap": (0.32, 0.30, 0.27, 0.92, 0.0),
    "StoneMortar": (0.07, 0.06, 0.045, 0.98, 0.0),
    "LitterBrown": (0.22, 0.10, 0.04, 0.95, 0.0),
    "LitterRust": (0.36, 0.10, 0.03, 0.92, 0.0),
    "LitterTan": (0.42, 0.26, 0.11, 0.95, 0.0),
    "LitterOrange": (0.58, 0.20, 0.04, 0.90, 0.0),
    "LitterGold": (0.62, 0.38, 0.06, 0.90, 0.0),
    "SilverLeaf": (0.28, 0.34, 0.27, 0.90, 0.0),
    "ShrubGreen": (0.06, 0.18, 0.07, 0.85, 0.0),
    "StrapGrass": (0.05, 0.14, 0.05, 0.85, 0.0),
    "Collider": (1.00, 0.00, 1.00, 1.00, 0.0),  # never seen: collision only
}

# Colors that glow (for lamps): name -> strength
GLOW = {"LampGlow": 4.0}
# Colors seen from both sides (thin surfaces like the hoop net)
DOUBLE_SIDED = {"NetWhite", "FlagRed", "FlagBlue", "SignWhite", "Blanket",
                "LitterBrown", "LitterRust", "LitterTan", "LitterOrange", "LitterGold"}


def material(name):
    """The shared material with this name, made on first use."""
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    r, g, b, rough, metal = PALETTE[name]
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (r, g, b, 1.0)  # what Blender's solid view shows
    mat.roughness = rough
    mat.metallic = metal
    mat.use_backface_culling = name not in DOUBLE_SIDED
    try:
        mat.use_nodes = True  # always on (and deprecated) in Blender 5
    except Exception:
        pass
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if name in GLOW:
            # "Emission Color" in Blender 4+, "Emission" before that
            key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
            bsdf.inputs[key].default_value = (r, g, b, 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = GLOW[name]
    return mat


# --- Transforms --------------------------------------------------------------

def at(x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0):
    """Move to (x, y, z) after turning rx, ry, rz degrees (X, then Y, then Z)."""
    rot = (Matrix.Rotation(math.radians(rz), 4, "Z")
           @ Matrix.Rotation(math.radians(ry), 4, "Y")
           @ Matrix.Rotation(math.radians(rx), 4, "X"))
    return Matrix.Translation((x, y, z)) @ rot


# --- Part: one object being built --------------------------------------------

class Part:
    """One mesh object. Add shapes to it, then call Model.finish()."""

    def __init__(self, name, pivot=(0.0, 0.0, 0.0)):
        self.name = name
        # Shapes are given in model space. The pivot becomes this part's
        # origin (where it turns from, e.g. a gate's hinge).
        self.pivot = Vector(pivot)
        # Optional starting turn around the pivot, in degrees (X, Y, Z), for
        # posing a model (a kid sitting on a bike). Shapes are still given
        # in the unturned model space; the game can turn the part further.
        self.rotation = (0.0, 0.0, 0.0)
        self.bm = bmesh.new()
        self.materials = []
        self.children = []

    def _mat_index(self, mat_name):
        if mat_name not in self.materials:
            self.materials.append(mat_name)
        return self.materials.index(mat_name)

    def _add(self, new_faces, mat_name):
        idx = self._mat_index(mat_name)
        for f in new_faces:
            f.material_index = idx
            f.smooth = False

    def _faces_since(self, count_before):
        self.bm.faces.ensure_lookup_table()
        return [self.bm.faces[i] for i in range(count_before, len(self.bm.faces))]

    def _merge(self, tmp, mat):
        """Copy the shapes in bmesh tmp into this part with color mat.

        Shapes are made in their own bmesh and copied in, because making
        cones and balls straight into a busy bmesh can reset the colors of
        some faces made before them.
        """
        mesh = bpy.data.meshes.new("tmp_shape")
        tmp.to_mesh(mesh)
        tmp.free()
        n = len(self.bm.faces)
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        self._add(self._faces_since(n), mat)

    def box(self, mn, mx, mat, xf=None):
        """A box from corner mn to corner mx (then moved by xf, if given)."""
        mn, mx = Vector(mn), Vector(mx)
        size = mx - mn
        center = (mn + mx) / 2
        m = Matrix.Translation(center) @ Matrix.Diagonal((size.x, size.y, size.z, 1.0))
        if xf is not None:
            m = xf @ m
        n = len(self.bm.faces)
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        self._add(self._faces_since(n), mat)

    def rounded_box(self, mn, mx, mat, bevel=0.08):
        """A box with its edges cut off at an angle (softer, still low poly)."""
        mn, mx = Vector(mn), Vector(mx)
        size = mx - mn
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Translation((mn + mx) / 2)
                              @ Matrix.Diagonal((size.x, size.y, size.z, 1.0)))
        bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=1,
                        affect="EDGES", profile=0.5)
        mesh = bpy.data.meshes.new("tmp_rounded")
        tmp.to_mesh(mesh)
        tmp.free()
        n = len(self.bm.faces)
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        self._add(self._faces_since(n), mat)

    def block(self, size, mat, xf):
        """A box of this size centered on xf's position (handy for tilted boards)."""
        sx, sy, sz = size
        self.box((-sx / 2, -sy / 2, -sz / 2), (sx / 2, sy / 2, sz / 2), mat, xf)

    def cylinder(self, base, radius, height, mat, segments=8, radius_top=None,
                 xf=None, caps=True):
        """A round post standing up from base (radius_top makes a cone)."""
        r2 = radius if radius_top is None else radius_top
        m = Matrix.Translation(Vector(base) + Vector((0, 0, height / 2)))
        if xf is not None:
            m = xf @ m
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=caps, cap_tris=False,
                              segments=segments, radius1=radius, radius2=r2,
                              depth=height, matrix=m)
        self._merge(tmp, mat)

    def ball(self, center, radius, mat, scale=(1, 1, 1), detail=1):
        """A low-poly ball (squash it with scale)."""
        m = Matrix.Translation(center) @ Matrix.Diagonal((*scale, 1.0))
        # Made in its own bmesh first: create_icosphere straight into a busy
        # bmesh can reset the colors of faces made just before it.
        tmp = bmesh.new()
        bmesh.ops.create_icosphere(tmp, subdivisions=detail, radius=radius, matrix=m)
        self._merge(tmp, mat)

    def dome(self, center, radius, mat, scale=(1, 1, 1), detail=2):
        """The top half of a low-poly ball (a mound sitting on the ground)."""
        tmp = bmesh.new()
        bmesh.ops.create_icosphere(tmp, subdivisions=detail, radius=radius,
                                   matrix=Matrix.Diagonal((*scale, 1.0)))
        # Flatten everything below the middle onto the ground, then drop the
        # squashed bottom faces (nobody sees under a mound).
        for v in tmp.verts:
            if v.co.z < 0:
                v.co.z = 0
        bottom = [f for f in tmp.faces if all(v.co.z == 0 for v in f.verts)]
        bmesh.ops.delete(tmp, geom=bottom, context="FACES")
        tmp.transform(Matrix.Translation(center))
        mesh = bpy.data.meshes.new("tmp_dome")
        tmp.to_mesh(mesh)
        tmp.free()
        n = len(self.bm.faces)
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        self._add(self._faces_since(n), mat)

    def ring(self, center, radius, thickness, mat, segments=12, sides=4, xf=None):
        """A flat donut lying down (like a basketball rim)."""
        verts = []
        for i in range(segments):
            a = 2 * math.pi * i / segments
            ring_pts = []
            for j in range(sides):
                b = 2 * math.pi * j / sides
                rr = radius + thickness * math.cos(b)
                p = Vector((rr * math.cos(a), rr * math.sin(a), thickness * math.sin(b)))
                p = Matrix.Translation(center) @ p
                if xf is not None:
                    p = xf @ p
                ring_pts.append(self.bm.verts.new(p))
            verts.append(ring_pts)
        faces = []
        for i in range(segments):
            for j in range(sides):
                a = verts[i][j]
                b = verts[(i + 1) % segments][j]
                c = verts[(i + 1) % segments][(j + 1) % sides]
                d = verts[i][(j + 1) % sides]
                faces.append(self.bm.faces.new((a, b, c, d)))
        self._add(faces, mat)

    def prism(self, outline, depth, mat, xf=None):
        """Extrude a flat outline [(x, y), ...] (counter-clockwise) by depth along Z.

        Turn it with xf to stand it up. Used for octagons, pointy pickets,
        gable roof ends and so on.
        """
        m = xf if xf is not None else Matrix.Identity(4)
        bottom = [self.bm.verts.new(m @ Vector((x, y, 0.0))) for x, y in outline]
        top = [self.bm.verts.new(m @ Vector((x, y, depth))) for x, y in outline]
        faces = [self.bm.faces.new(list(reversed(bottom))), self.bm.faces.new(top)]
        k = len(outline)
        for i in range(k):
            j = (i + 1) % k
            faces.append(self.bm.faces.new((bottom[i], bottom[j], top[j], top[i])))
        self._add(faces, mat)

    def text(self, body, size, mat, xf, depth=0.01):
        """Raised letters, centered on xf. Letters face +Z before xf turns them."""
        curve = bpy.data.curves.new("tmp_text", type="FONT")
        curve.body = body
        curve.size = size
        curve.extrude = depth / 2
        curve.align_x = "CENTER"
        curve.align_y = "CENTER"
        curve.fill_mode = "BOTH"
        curve.resolution_u = 2  # low poly letters
        obj = bpy.data.objects.new("tmp_text", curve)
        bpy.context.scene.collection.objects.link(obj)
        deps = bpy.context.evaluated_depsgraph_get()
        ev = obj.evaluated_get(deps)
        mesh = ev.to_mesh()
        tmp = bmesh.new()
        tmp.from_mesh(mesh)
        # Move the letters forward so their back sits on xf's plane.
        tmp.transform(xf @ Matrix.Translation((0, 0, depth / 2)))
        tmp_mesh = bpy.data.meshes.new("tmp_text_mesh")
        tmp.to_mesh(tmp_mesh)
        tmp.free()
        ev.to_mesh_clear()
        bpy.data.objects.remove(obj)
        bpy.data.curves.remove(curve)
        n = len(self.bm.faces)
        self.bm.from_mesh(tmp_mesh)
        bpy.data.meshes.remove(tmp_mesh)
        self._add(self._faces_since(n), mat)

    def profile_x(self, outline_yz, x0, x1, mat):
        """A side outline [(y, z), ...] pushed out from x0 to x1 (ramps, jumps)."""
        m = Matrix(((0, 0, 1, x0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        self.prism(outline_yz, x1 - x0, mat, m)

    def profile_y(self, outline_xz, y0, y1, mat):
        """A front outline [(x, z), ...] pushed back from y0 to y1 (roofs, arches)."""
        m = Matrix(((1, 0, 0, 0), (0, 0, 1, y0), (0, 1, 0, 0), (0, 0, 0, 1)))
        self.prism(outline_xz, y1 - y0, mat, m)

    def add_child(self, part):
        self.children.append(part)
        return part


# --- Model: a whole model, exported as one .glb -------------------------------

class Model:
    """A model made of a main Part and optional moving child Parts.

    Most models are a single mesh. Give a model children only for pieces a
    game might move (a gate that swings, a sprinkler bar that rocks). Each
    child's origin is set at its pivot, so it turns the right way in Godot.
    """

    def __init__(self, name, seed=None):
        self.name = name
        self.root = Part(name)
        self.rand = random.Random(seed if seed is not None else name)

    def part(self, name, pivot):
        return self.root.add_child(Part(name, pivot))

    def collider(self, name="Collision"):
        """Shapes that the bike bumps into or rides on, but never sees.

        Godot turns a part whose name ends in "-colonly" into a solid
        StaticBody3D with this exact shape (ramps you can ride up, walls you
        can't ride through) and no visible mesh. Use simple shapes.
        """
        return self.root.add_child(Part(name + "-colonly"))

    def _build(self, part, collection, parent=None, parent_pivot=Vector()):
        mesh = bpy.data.meshes.new(part.name)
        bm = part.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)  # all faces point outward
        bm.transform(Matrix.Translation(-part.pivot))
        bm.to_mesh(mesh)
        bm.free()
        for mat_name in part.materials:
            mesh.materials.append(material(mat_name))
        obj = bpy.data.objects.new(part.name, mesh)
        collection.objects.link(obj)
        obj.location = part.pivot - parent_pivot
        if any(part.rotation):
            obj.rotation_euler = [math.radians(a) for a in part.rotation]
        if parent is not None:
            obj.parent = parent
        for child in part.children:
            self._build(child, collection, obj, part.pivot)
        return obj

    def finish(self, collection):
        """Turn the parts into Blender objects. Returns the root object."""
        return self._build(self.root, collection)


def all_objects(root):
    out = [root]
    for c in root.children:
        out.extend(all_objects(c))
    return out


def bounds(root):
    """World-space (min, max) corners of what you can see of a model.

    Collision parts are left out, so a ramp's collision can start a little
    under the ground without lifting the whole model.
    """
    bpy.context.view_layer.update()
    pts = []
    for obj in all_objects(root):
        if obj.name.endswith("-colonly"):
            continue
        for v in obj.data.vertices:
            pts.append(obj.matrix_world @ v.co)
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def triangle_count(root):
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons)
               for o in all_objects(root) if not o.name.endswith("-colonly"))
