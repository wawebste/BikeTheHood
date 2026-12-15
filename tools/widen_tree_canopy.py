"""Make a tree's leafy top wider, without making its trunk fatter.

    python tools/widen_tree_canopy.py assets/tree_red_maple.glb 1.4

Every part of the model whose material is NOT bark (the name has "Bark" in
it) is stretched sideways from the trunk by that much; the height stays the
same. The .glb file is changed in place, so keep a copy (or use git) if you
want the old one back. Works on .glb files with plain (not compressed)
meshes, like the ones in assets/. Needs only Python 3, no Blender.
"""

import json
import math
import struct
import sys


def widen(path, factor, bark_word="Bark"):
    data = bytearray(open(path, "rb").read())
    json_len = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + json_len])
    bin_start = 20 + json_len + 8  # skip the BIN chunk header
    done = set()
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            mat = gltf["materials"][prim["material"]]["name"] if "material" in prim else ""
            if bark_word.lower() in mat.lower():
                continue
            for attr, is_normal in (("POSITION", False), ("NORMAL", True)):
                index = prim["attributes"].get(attr)
                if index is None or index in done:
                    continue
                done.add(index)
                acc = gltf["accessors"][index]
                view = gltf["bufferViews"][acc["bufferView"]]
                stride = view.get("byteStride", 12)
                base = bin_start + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
                lo = [math.inf] * 3
                hi = [-math.inf] * 3
                for i in range(acc["count"]):
                    at = base + i * stride
                    x, y, z = struct.unpack_from("<3f", data, at)
                    if is_normal:  # normals bend the other way
                        x, z = x / factor, z / factor
                        n = math.sqrt(x * x + y * y + z * z) or 1.0
                        x, y, z = x / n, y / n, z / n
                    else:
                        x, z = x * factor, z * factor
                    struct.pack_into("<3f", data, at, x, y, z)
                    for k, v in enumerate((x, y, z)):
                        lo[k] = min(lo[k], v)
                        hi[k] = max(hi[k], v)
                if not is_normal:
                    acc["min"], acc["max"] = lo, hi
    new_json = json.dumps(gltf, separators=(",", ":")).encode()
    new_json += b" " * ((4 - len(new_json) % 4) % 4)
    out = bytearray(data[:12])
    out += struct.pack("<I", len(new_json)) + b"JSON" + new_json
    out += data[20 + json_len:]
    struct.pack_into("<I", out, 8, len(out))
    open(path, "wb").write(out)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    widen(sys.argv[1], float(sys.argv[2]))
    print("Widened", sys.argv[1])
