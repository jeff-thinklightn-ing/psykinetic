# A person's head the goblin's way, for tools/body_gen.py (decision 910;
# art-kit's make_head_d.py of 2026-11-14, C:/dev/review/faces/d1114/, ported as a function so that body_gen
# builds it, keys it and wears it like every other part).
#
# Method (art-kit's): the head's volume is a surface over (angle round, height) from front, side and back
# profiles (front -Y, Z up, about the Head bone). Points are laid on it by hand in that (angle, height)
# plane, dense round the features and sparse over the crown, each with its own push in or out of the surface
# (the socket's depth, the brow ridge, the cheekbone, the lips). The feature lines (each eye's lids and
# orbit, the brow, the mouth line and lips, the crease from the nose's wing to the mouth's corner, the jaw
# line) are held as edges, and a constrained Delaunay fills between, so the triangles follow the points'
# spacing. A nose of its own (bridge, sides, wings, tip) and ears as thin blades.
#
# A face key (jaw, nose, brow, cheeks, eyes) moves the points' pushes and radii, never their place in the
# (angle, height) plane, so every key builds the same topology (body_gen keys a part by building it again).
# A style (STYLES) moves the plane's points once, for a different face, not a nudge.
#
# Regions by face: 0 skin, 1 the brows (hair), 2 the eyes and the mouth line (belt), as body_gen's face()
# parts were. Sharp edges, kept under body_gen's smooth shading (419 amended (2)) so the planes read: the held
# lines, every border between regions, and every nose and ear edge (flat). No blanket angle: one caught the
# sun in small facets across the cheeks and forehead (art-kit's shared_cmp.png); a plane gone soft that
# should break gets a held line.
import math

import bmesh
from mathutils import Vector as V
from mathutils.geometry import delaunay_2d_cdt

def _kv(text: str) -> dict:
	return {k: float(v) for k, v in (kv.split("=") for kv in text.split(",") if kv)}


## Each pick's (base keys, style), as art-kit builds them (C:/dev/review/faces/d1114/batch3.sh): A, plain
## planes; B, in the goblin's hand. The woman's softening is in the build itself (Head.fem).
STYLES = {
	"A": {"male": ({}, {}), "female": ({}, _kv("eye=1.1,nose_len=0.9,nose_out=0.88"))},
	"B": {
		"male": (_kv("brow=1,cheeks=1,jaw=0.5"), _kv("relief=1.8,nose_len=1.35,nose_out=1.7,nose_w=1.3,brow_drop=0.004,"
			"brow_out=0.004,eye=0.85,eye_h=0.6,mouth=1.25,chin=0.003")),
		"female": (_kv("cheeks=1"), _kv("relief=1.3,nose_len=1.15,nose_out=1.35,nose_w=1.1,brow_drop=0.002,"
			"brow_out=0.002,eye=1.0,eye_h=0.8,mouth=1.15")),
	},
}

#            h      F      fq    W      bq    B
LEVELS = [(-0.014, 0.060, 0.80, 0.030, 1.00, 0.020),
	(-0.004, 0.084, 0.86, 0.044, 1.05, 0.034),
	(0.010, 0.091, 0.90, 0.053, 1.10, 0.045),
	(0.022, 0.085, 0.93, 0.060, 1.14, 0.054),
	(0.032, 0.088, 0.94, 0.064, 1.16, 0.062),
	(0.048, 0.090, 0.96, 0.068, 1.04, 0.074),
	(0.060, 0.090, 0.98, 0.070, 1.00, 0.084),
	(0.074, 0.088, 1.00, 0.073, 1.00, 0.093),
	(0.090, 0.087, 1.03, 0.075, 1.00, 0.100),
	(0.106, 0.084, 1.02, 0.076, 1.00, 0.104),
	(0.122, 0.088, 1.01, 0.077, 1.00, 0.106),
	(0.136, 0.096, 1.00, 0.078, 1.00, 0.106),
	(0.152, 0.091, 0.99, 0.078, 1.00, 0.104),
	(0.172, 0.085, 0.98, 0.075, 1.00, 0.098),
	(0.192, 0.070, 0.98, 0.066, 1.00, 0.086),
	(0.208, 0.050, 0.98, 0.052, 1.00, 0.066),
	(0.220, 0.027, 0.98, 0.031, 1.00, 0.040),
	(0.228, 0.000, 1.00, 0.000, 1.00, 0.000)]

EYE_C, EYE_H = 22.0, 0.107
## Metres a degree, near the face (the parameter plane's x).
U = 0.085 * math.pi / 180.0
KEYS = ("jaw", "nose", "brow", "cheeks", "eyes")
MOUTH_LINE = ("m_mt", "m_mb", "mt1", "mt2", "mb1", "mb2", "mc")

NOSE_FACES = [("root", "root_l", "brid_l", "brid"), ("root", "brid", "brid_r", "root_r"),
	("brid", "brid_l", "tip_l", "tip"), ("brid", "tip", "tip_r", "brid_r"),
	("brid_l", "ala_l", "tip_l"), ("brid_r", "tip_r", "ala_r"),
	("root_l", "back", "ala_l", "brid_l"), ("root_r", "brid_r", "ala_r", "back"),
	("tip", "tip_l", "col"), ("tip", "col", "tip_r"),
	("tip_l", "ala_l", "base_l", "col"), ("tip_r", "col", "base_r", "ala_r"),
	("ala_l", "back", "base_l"), ("ala_r", "base_r", "back"),
	("col", "base_l", "back", "base_r"), ("root", "root_r", "back", "root_l")]

EAR_OUTLINE = [(-0.004, 0.076), (0.006, 0.070), (0.018, 0.074), (0.026, 0.090), (0.027, 0.108),
	(0.020, 0.124), (0.008, 0.127), (-0.004, 0.118)]


def _ell(f, w, deg):
	if f <= 0 or w <= 0:
		return 0.0
	t = math.radians(deg)
	return 1.0 / math.sqrt((math.cos(t) / f) ** 2 + (math.sin(t) / w) ** 2)


class Head:
	"""One head: [origin] the Head bone's head; [sex] "male" or "female"; [style] a STYLES key or
	(base, style) dicts; [scale] its offsets from the bone (body_gen builds at BUILD_HEIGHT and scales the
	whole to the person's height after, so a head drawn at the person's height is given BUILD_HEIGHT /
	height)."""

	def __init__(self, origin: V, sex: str, style="A", scale: float = 1.0):
		self.bone = V(origin)
		self.scale = scale
		self.fem = sex == "female"
		base, look = STYLES[style][sex] if isinstance(style, str) else style
		self.base = {k: 0.0 for k in KEYS}
		self.base.update(base)
		self.style = {"relief": 1.0, "eye": 1.0, "eye_h": 1.0, "brow_drop": 0.0, "brow_out": 0.0, "mouth": 1.0,
			"chin": 0.0, "nose_len": 1.0, "nose_out": 1.0, "nose_w": 1.0}
		self.style.update(look)
		self.sc = (0.216 / 0.228) if self.fem else 1.0
		self.ws = 0.96 if self.fem else 1.0
		self.fwd = 0.72 if self.fem else 1.0
		self.ox, self.oy, self.oz = self.bone.x, self.bone.y + 0.012, self.bone.z
		self.pts = {}
		self.lines = []
		self._lay()
		self._apply_style()

	# ---- the surface ----

	def _level_radius(self, L, a, p):
		h, F, fq, W, bq, B = L
		F *= 1.0 if h > 0.07 else (1.0 + (self.fwd - 1.0) * (0.07 - h) / 0.084)
		W *= self.ws
		if h < 0.07:  # The jaw key: broader and squarer below the cheeks.
			k = (0.07 - h) / 0.084
			W *= 1.0 + 0.12 * p["jaw"] * k
			bq *= 1.0 + 0.07 * p["jaw"] * k
			fq *= 1.0 + 0.05 * p["jaw"] * k
		if a <= 90:
			return _ell(F, W, a) * (1.0 + (fq - 1.0) * math.sin(math.radians(2 * a)))
		return _ell(B, W, 180 - a) * (1.0 + (bq - 1.0) * math.sin(math.radians(2 * (a - 90))))

	def surface(self, deg, h, p, dr=0.0):
		"""The point at angle [deg] (0 front, + toward +x) and height [h], pushed [dr] out of the surface."""
		a = min(180.0, abs(deg))
		hh = max(LEVELS[0][0], min(LEVELS[-1][0], h))
		r = 0.0
		for i in range(len(LEVELS) - 1):
			if LEVELS[i][0] <= hh <= LEVELS[i + 1][0]:
				t = (hh - LEVELS[i][0]) / (LEVELS[i + 1][0] - LEVELS[i][0])
				r = (1 - t) * self._level_radius(LEVELS[i], a, p) + t * self._level_radius(LEVELS[i + 1], a, p)
				break
		r = max(0.0, r + dr)
		th = math.radians(deg)
		z = h
		if h < 0.0:  # Under the chin, rising toward the neck at the back.
			z = h + 0.042 * min(1.0, max(0.0, (a - 35) / 100.0))
		back = 0.012 * min(1.0, max(0.0, (h - 0.17) / 0.058)) ** 2  # The crown leans back gradually.
		return V((self.ox + r * math.sin(th), self.oy - r * math.cos(th) + back, self.oz + z * self.sc))

	# ---- the points, (angle, height, push, {key: push}), the +x half and the midline ----

	def P(self, name, deg, h, dr=0.0, **keys):
		self.pts[name] = (deg, h, dr, keys)

	def _ellipse(self, prefix, dc, hc, ddeg, dh, n, dr, keys=None, tilt=0.0, push=None):
		names = []
		for k in range(n):
			t = 2 * math.pi * k / n
			nm = "%s%d" % (prefix, k)
			d = dr if push is None else push(k, t)
			self.P(nm, dc + ddeg * math.cos(t), hc + dh * math.sin(t) + tilt * math.cos(t), d, **(keys or {}))
			names.append(nm)
		self.lines.append(names + [names[0]])
		return names

	def _lay(self):
		P = self.P
		# Midline, front, top down.
		P("m_fh1", 0, 0.196)
		P("m_fh2", 0, 0.168)
		P("m_fh3", 0, 0.150, 0.001)
		P("m_glab", 0, 0.134, 0.001, brow=0.004)
		P("m_nas", 0, 0.118, -0.006)
		P("m_nose", 0, 0.090, -0.002)
		P("m_sub", 0, 0.062, -0.001)
		P("m_phil", 0, 0.052, 0.003)
		P("m_ulip", 0, 0.0445, 0.005)
		P("m_mt", 0, 0.0405, -0.004)
		P("m_mb", 0, 0.0385, -0.004)
		P("m_llip", 0, 0.033, 0.004)
		P("m_sulc", 0, 0.023, -0.004)
		P("m_chin", 0, 0.010, 0.005, jaw=0.002)
		P("m_chinb", 0, -0.002, 0.002)
		P("m_under", 0, -0.014)
		# Midline, back.
		for i, h in enumerate((0.205, 0.17, 0.12, 0.075, 0.04, 0.005, -0.014)):
			P("b%d" % i, 180, h)
		# Eye: the opening (lids), an almond of 8, wider and lower, the upper lid's peak toward the nose and
		# standing forward of the lower lid, so the lid and the brow shade the opening from above; the orbit
		# round it, its top overhung by the brow.
		eye = []
		for k in range(8):
			t = 2 * math.pi * k / 8
			up = math.sin(t) > 0.01
			lo = math.sin(t) < -0.01
			hk = 0.0060 * math.sin(t) * (1.0 if up else 0.7) + (0.0010 * math.sin(t) * (-math.cos(t)) if up else 0.0)
			P("eye%d" % k, EYE_C + 9.5 * math.cos(t), EYE_H + hk, -0.006 if up else (-0.009 if lo else -0.010), eyes=-0.006)
			eye.append("eye%d" % k)
		self.lines.append(eye + [eye[0]])
		self._ellipse("orb", EYE_C + 1.0, EYE_H + 0.002, 15.0, 0.0165, 7, 0.0,
			push=lambda k, t: (-0.002 if math.sin(t) > 0.3 else -0.004))
		for k in range(7):  # The orbit's points take the eyes key half-way, its top the brow key.
			nm = "orb%d" % k
			d, h, dr, keys = self.pts[nm]
			t = 2 * math.pi * k / 7
			self.pts[nm] = (d, h, dr, {"eyes": -0.003} if math.sin(t) < 0.3 else {"brow": 0.004})
		# The brow: its ridge line over the orbit, the brow hair a band on it (its lower and upper edge).
		brow_lo, brow_hi = [], []
		for i, (d, h) in enumerate(((7, 0.1315), (20, 0.1345), (33, 0.1335), (45, 0.128))):
			P("brl%d" % i, d, h, 0.007, brow=0.006)
			P("bru%d" % i, d + 1.0, h + 0.0075 - 0.0015 * i, 0.004, brow=0.004)
			brow_lo.append("brl%d" % i)
			brow_hi.append("bru%d" % i)
		self.lines += [brow_lo, brow_hi, [brow_lo[0], brow_hi[0]], [brow_lo[-1], brow_hi[-1]]]
		# Cheekbone: a high point out and forward, its planes falling to the cheek's hollow.
		P("ck", 44, 0.086, 0.009, cheeks=0.005)
		P("ck_in", 30, 0.084, 0.002, cheeks=0.003)
		P("ck_out", 60, 0.092, 0.004, cheeks=0.003)
		P("ck_lo", 46, 0.070, 0.0, cheeks=0.002)
		P("hollow", 52, 0.054, -0.0045)  # Deeper read as a dark speck on the cheek.
		self.lines.append(["ck_in", "ck", "ck_out"])
		P("temple", 62, 0.135, -0.006)
		P("temple2", 70, 0.110, -0.002)
		# The nose's side on the face, where the nose sits; the crease from its wing to the mouth's corner.
		P("ns_top", 7, 0.116, -0.004)
		P("ns_mid", 10, 0.092, -0.001)
		P("wing", 13, 0.066, 0.000)
		P("nl1", 16, 0.058, -0.004)
		P("nl2", 19, 0.049, -0.005)
		self.lines.append(["ns_top", "ns_mid", "wing"])
		self.lines.append(["wing", "nl1", "nl2", "mc"])
		# Mouth: the corner, the upper lip's line, the mouth line (a thin dark strip), the lower lip.
		P("mc", 17, 0.0395, -0.006)
		P("ul1", 6, 0.0450, 0.005)
		P("ul2", 12, 0.0435, 0.003)
		P("ph1", 5, 0.052, 0.002)
		P("mt1", 6, 0.0405, -0.004)
		P("mt2", 12, 0.0400, -0.005)
		P("mb1", 6, 0.0385, -0.004)
		P("mb2", 12, 0.0385, -0.005)
		P("ll1", 6, 0.0330, 0.004)
		P("ll2", 12, 0.0345, 0.002)
		P("sl1", 9, 0.023, -0.003)
		self.lines += [["m_ulip", "ul1", "ul2", "mc"], ["m_mt", "mt1", "mt2", "mc"], ["m_mb", "mb1", "mb2", "mc"],
			["m_llip", "ll1", "ll2", "mc"]]
		# Chin and jaw: the chin's plane, the jaw line from it back to the angle under the ear and up to it.
		P("chin1", 11, 0.008, 0.003, jaw=0.002)
		P("chin2", 20, 0.012, 0.001)
		P("chinb", 14, -0.004, 0.001)
		P("jw1", 34, 0.012, 0.002, jaw=0.002)
		P("jw2", 58, 0.018, 0.003, jaw=0.003)
		P("jw3", 86, 0.024, 0.006, jaw=0.004)
		P("jang", 112, 0.030, 0.008, jaw=0.006)
		P("jup", 112, 0.060, 0.002)
		self.lines.append(["m_chinb", "chinb", "jw1", "jw2", "jw3", "jang", "jup"])
		P("cheek_lo", 36, 0.034, -0.001)
		P("cheek_mid", 70, 0.040, -0.002)
		P("under1", 30, -0.012)
		P("under2", 70, -0.010)
		P("under3", 120, -0.012)
		P("under4", 155, -0.014)
		# The ear's root on the side; the ear blade stands on it.
		P("ear_f", 93, 0.075)
		P("ear_t", 96, 0.124)
		P("ear_b", 104, 0.098)
		# Forehead, temple and crown: sparse, the triangles large.
		for i, (d, h) in enumerate(((14, 0.150), (30, 0.152), (48, 0.150), (16, 0.172), (40, 0.174), (66, 0.170),
				(20, 0.196), (52, 0.196), (88, 0.150), (88, 0.190), (36, 0.214), (90, 0.214),
				(120, 0.205), (150, 0.205), (120, 0.160), (150, 0.165), (120, 0.115), (150, 0.120),
				(130, 0.075), (155, 0.075), (140, 0.040), (160, 0.040), (85, 0.060), (78, 0.090),
				(130, 0.010), (160, 0.005), (24, 0.062), (34, 0.050), (28, 0.072))):
			P("f%d" % i, d, h)
		# A ring under the crown's pole, so the top closes in small even triangles, not long pinched ones.
		for i, d in enumerate((0, 60, 120, 180)):
			P("cr%d" % i, d, 0.2215)

	def _apply_style(self):
		S = self.style
		for nm, (d, h, dr, keys) in list(self.pts.items()):
			if self.fem:  # The woman's brow lower in relief and arched higher, her chin narrower and rounder.
				if nm.startswith(("brl", "bru")) or nm == "m_glab":
					dr *= 0.55
					if nm[3:].isdigit():
						h += (0.0, 0.0015, 0.0022, 0.0008)[int(nm[3:])]
				if nm.startswith("orb") and h > EYE_H + 0.004:
					dr *= 0.6
				if nm in ("chin1", "chin2", "chinb"):
					d *= 0.8
				if nm in ("m_chin", "chin1"):
					dr -= 0.0015
				if nm == "jw1":
					d *= 0.9
			if abs(d) < 75 and -0.005 < h < 0.14 and not nm.startswith(("eye", "f")):
				dr *= S["relief"]
			if nm.startswith(("brl", "bru")) or nm == "m_glab" or (nm.startswith("orb") and h > EYE_H + 0.004):
				h -= S["brow_drop"]
				dr += S["brow_out"]
			if nm.startswith("eye"):
				d = EYE_C + (d - EYE_C) * S["eye"]
				h = EYE_H + (h - EYE_H) * S["eye"] * S["eye_h"]
			if nm in ("mc", "ul2", "mt2", "mb2", "ll2", "nl2"):
				d *= S["mouth"]
			if nm.startswith(("m_chin", "chin")):
				dr += S["chin"]
			self.pts[nm] = (d, h, dr, keys)

	# ---- the parameter plane: mirrored, the seam at the back, the crown ----

	def _all_points(self):
		out = []  # (key, deg, h, dr, keys)
		for nm, (d, h, dr, keys) in self.pts.items():
			if d == 0 or d == 180:
				out.append((nm, d, h, dr, keys))
				if d == 180:
					out.append((nm + "@w", -180, h, dr, keys))
			else:
				out.append((nm, d, h, dr, keys))
				out.append((nm + "@m", -d, h, dr, keys))
		# The crown's row: points along the strip's top edge, all one point in 3D.
		for d in range(-180, 181, 60):
			out.append(("crown@%d" % d, d, 0.228, 0.0, {}))
		return out

	def _mirror_line(self, names):
		return [nm if self.pts[nm][0] in (0, 180) else nm + "@m" for nm in names]

	def _base_name(self, k):
		if k.startswith("crown"):
			return "crown"
		return k.split("@")[0] if k.endswith("@w") else k

	def build(self, keys: dict = None) -> dict:
		"""The head with the face keys [keys] (each 0..1 over the style's base): {"verts": [Vector],
		"faces": [(i, ...)], "regions": [0 skin, 1 brows, 2 eyes and mouth line per face], "sharp": {(i, j)},
		"nose": number of the nose's verts}, offsets from the bone times [scale]."""
		p = dict(self.base)
		for k, v in (keys or {}).items():
			p[k] = p.get(k, 0.0) + v
		pts = self._all_points()
		names = [k for k, *_ in pts]
		index = {k: i for i, k in enumerate(names)}
		co2 = [V((d * U, h)) for (_, d, h, _, _) in pts]
		held = []
		for line in self.lines:
			for ln in (line, self._mirror_line(line)):
				for a, b in zip(ln, ln[1:]):
					held.append((index[a], index[b]))
		vc, ec, fc, *_ = delaunay_2d_cdt(co2, held, [], 0, 1e-7)
		# Each output vertex is one of ours (a constraint crossing would make a new one: refused).
		from mathutils.kdtree import KDTree
		kd = KDTree(len(pts))
		for i, (_, d, h, _, _) in enumerate(pts):
			kd.insert(V((d * U, h, 0.0)), i)
		kd.balance()
		placed = []  # (key, Vector)
		for v in vc:
			_, i, dist = kd.find(V((v.x, v.y, 0.0)))
			if dist >= 1e-5:
				raise ValueError("head_build: a new vertex at %s near %s (%g)" % (v, pts[i][0], dist))
			k, d, h, dr, pk = pts[i]
			push = dr + sum(pk.get(n, 0.0) * p[n] for n in p)
			placed.append((k, self.surface(d, h, p, push)))
		bm = bmesh.new()
		vid, verts = {}, []
		for k, co in placed:
			base = self._base_name(k)
			if base not in vid:
				vid[base] = len(verts)
				verts.append(bm.verts.new(co))
			vid[k] = vid[base]
		bmv = [verts[vid[k]] for k, _ in placed]
		for f in fc:
			vs = [bmv[i] for i in f]
			if len(set(vs)) < 3:
				continue
			try:
				bf = bm.faces.new(vs)
			except ValueError:
				continue
			fn = [self._base_name(placed[i][0]) for i in f]
			if all(n.startswith("eye") for n in fn) or all(n in MOUTH_LINE for n in fn):
				bf.material_index = 2
			elif all(n.startswith(("brl", "bru")) for n in fn):
				bf.material_index = 1
		# The held lines' edges, by the merged vertices.
		sharp_names = set()
		for line in self.lines:
			for ln in (line, self._mirror_line(line)):
				for a, b in zip(ln, ln[1:]):
					sharp_names.add(frozenset((vid[a], vid[b])))
		# The bottom closed.
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		bmesh.ops.holes_fill(bm, edges=bm.edges[:], sides=40)
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		shell = len(bm.verts)
		self._add_nose_and_ears(bm, p)
		bm.verts.index_update()
		bm.faces.index_update()
		bm.verts.ensure_lookup_table()
		out_verts = [self.bone + (v.co - self.bone) * self.scale for v in bm.verts]
		faces = [tuple(v.index for v in f.verts) for f in bm.faces]
		regions = [f.material_index for f in bm.faces]
		sharp = set()
		for e in bm.edges:
			i, j = e.verts[0].index, e.verts[1].index
			own = i >= shell or j >= shell  # The nose's and the ears' every edge: flat.
			border = len(e.link_faces) == 2 and e.link_faces[0].material_index != e.link_faces[1].material_index
			if own or border or frozenset((i, j)) in sharp_names:
				sharp.add((min(i, j), max(i, j)))
		bm.free()
		return {"verts": out_verts, "faces": faces, "regions": regions, "sharp": sharp, "shell": shell}

	# ---- the nose and the ears ----

	def _nose_pts(self, p):
		L = (1.0 + 0.18 * p["nose"]) * self.style["nose_len"]
		out = (1.0 + 0.30 * p["nose"]) * self.style["nose_out"]
		f = self.fwd
		face = self.surface(0, 0.09, p, -0.002)
		fy = self.oy - face.y  # The face's depth behind the nose.
		raw = {
			"root": (0.0, 0.000, 0.121), "root_l": (0.009, -0.006, 0.119), "root_r": (-0.009, -0.006, 0.119),
			"brid": (0.0, 0.011 * f * out, 0.099), "brid_l": (0.0075, 0.003, 0.098), "brid_r": (-0.0075, 0.003, 0.098),
			"tip": (0.0, 0.025 * f * out, 0.121 - 0.052 * L), "tip_l": (0.0065, 0.020 * f * out, 0.121 - 0.051 * L),
			"tip_r": (-0.0065, 0.020 * f * out, 0.121 - 0.051 * L),
			"ala_l": (0.0155, 0.004, 0.121 - 0.056 * L), "ala_r": (-0.0155, 0.004, 0.121 - 0.056 * L),
			"col": (0.0, 0.011 * f, 0.121 - 0.062 * L),
			"base_l": (0.010, -0.005, 0.121 - 0.063 * L), "base_r": (-0.010, -0.005, 0.121 - 0.063 * L),
			"back": (0.0, -0.014, 0.092),
		}
		return {k: V((self.ox + x * self.ws * self.style["nose_w"], self.oy - fy - y, self.oz + z * self.sc))
			for k, (x, y, z) in raw.items()}

	def _add_nose_and_ears(self, bm, p):
		nv = {k: bm.verts.new(v) for k, v in self._nose_pts(p).items()}
		nf = [bm.faces.new([nv[k] for k in fs]) for fs in NOSE_FACES]
		bmesh.ops.recalc_face_normals(bm, faces=nf)
		for side in (1, -1):
			root = self.surface(side * 95, 0.10, p)
			xs = root.x - side * 0.004
			pts = []
			for (y, z) in EAR_OUTLINE:
				stand = 0.004 + 0.010 * (z - 0.07) / 0.06 + 0.006 * (y / 0.027)
				pts.append(V((xs + side * stand, self.oy + 0.004 + y, self.oz + z * self.sc)))
			a = [bm.verts.new(q) for q in pts]
			b = [bm.verts.new(q - V((side * 0.006, 0, 0))) for q in pts]
			ef = [bm.faces.new(a), bm.faces.new(list(reversed(b)))]
			m = len(a)
			for i in range(m):
				j = (i + 1) % m
				ef.append(bm.faces.new((a[i], a[j], b[j], b[i])))
			bmesh.ops.recalc_face_normals(bm, faces=ef)
