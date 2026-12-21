# Decision 910: a head made by hand in Blender, written as data for tools/body_gen.py (--head file:<json>).
#   blender -b art/models/characters/head_f.blend -P tools/export_head.py -- art/models/characters/head_f.json
# Then build the body with tools/body_gen.py --head file:art/models/characters/head_f.json (art/models/SOURCES.txt).
import bpy, sys, json
out = sys.argv[sys.argv.index("--") + 1]
o = bpy.data.objects["Head_Template"]; me = o.data; arm = o.parent
bone = arm.matrix_world @ arm.data.bones["Head"].head_local
mw = o.matrix_world
keys = me.shape_keys.key_blocks
def offs(co_list): return [[round(c, 6) for c in (mw @ co - bone)] for co in co_list]
data = {"bone": list(bone), "basis": offs([v.co for v in me.vertices])}
data["keys"] = {k.name: offs([d.co for d in k.data]) for k in keys if k.name != "Basis"}
mats = [m.name for m in me.materials]
data["faces"] = [list(p.vertices) for p in me.polygons]
data["regions"] = [mats[p.material_index] for p in me.polygons]
data["sharp"] = sorted([sorted(e.vertices) for e in me.edges if e.use_edge_sharp])
# Connected pieces.
adj = {i: set() for i in range(len(me.vertices))}
for e in me.edges:
	a, b = e.vertices; adj[a].add(b); adj[b].add(a)
seen = set(); stack = [0]
while stack:
	v = stack.pop()
	if v in seen: continue
	seen.add(v); stack.extend(adj[v] - seen)
first_other = min(i for i in range(len(me.vertices)) if i not in seen)
data["shell"] = first_other
data["shell_contiguous"] = all(i in seen for i in range(first_other))
print("EXPORT verts", len(me.vertices), "faces", len(me.polygons), "keys", list(data["keys"]), "sharp", len(data["sharp"]), "shell", first_other, data["shell_contiguous"], "bone", [round(c, 4) for c in bone], "mats", sorted(set(data["regions"])))
json.dump(data, open(out, "w"))
