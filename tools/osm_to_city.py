#!/usr/bin/env python3
"""Turn an OpenStreetMap extract into a district street file for the game.

Usage:
    python3 tools/osm_to_city.py EXTRACT.json old_city > data/city/osm/old_city.json

EXTRACT.json is the JSON the OSM API returns for a bounding box, for example
https://api.openstreetmap.org/api/0.6/map.json?bbox=78.4700,17.3572,78.4794,17.3660
(the Old City around Charminar). Map data (c) OpenStreetMap contributors, ODbL 1.0.

The output is {"roads": [{"pts": [[x, z], ...], "w": width, "name": ...}]} in
world metres, which CityBuilder._build_streets() lays instead of its
procedural lattice. The streets are:
- projected around an anchor (Charminar sits at the district's Charminar spot),
- split at every junction so each piece runs junction to junction,
- simplified, and kept inside the district,
- cut back from roundabouts and landmark footprints,
- dropped where they would run alongside an arterial or another street so
  closely that the road network would weld them together through a wall.
Only the Python standard library is used.
"""
import json
import math
import sys

S = 2.0  # game units to metres, as CityBuilder.S

# Each district we convert: the OSM point that maps onto a game landmark.
ANCHORS = {
    "old_city": {"lat": 17.36160, "lon": 78.47463, "landmark": "charminar"},
}

WIDTH = {
    "trunk": 12.0, "trunk_link": 10.0, "primary": 11.0, "secondary": 10.0,
    "tertiary": 9.0, "unclassified": 8.0, "residential": 7.0,
    "living_street": 6.5, "pedestrian": 6.5, "service": 6.0,
}
RANK = {k: i for i, k in enumerate(["trunk", "trunk_link", "primary", "secondary", "tertiary",
                                    "unclassified", "residential", "living_street", "pedestrian", "service"])}
WELD = 14.0          # RoadNet.weld radius in CityBuilder
MIN_PIECE = 12.0     # shorter dead ends are dropped
SERVICE_MIN = 60.0   # service lanes are kept only when they are long, real through-lanes


def load_city():
    with open("data/city/hyderabad.json", encoding="utf-8") as f:
        return json.load(f)


def landmark_offsets():
    """LANDMARK_OFFSET from city_builder.gd, so clipping matches the game."""
    src = open("scripts/world/city_builder.gd", encoding="utf-8").read()
    start = src.index("const LANDMARK_OFFSET := {")
    body = src[start:src.index("}", start) + 1]
    body = body[body.index("{"):]
    import re
    out = {}
    for name, x, z in re.findall(r'"(\w+)":\s*\[\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\]', body):
        out[name] = (float(x), float(z))
    return out


def footprints():
    import re
    src = open("scripts/procgen/landmarks.gd", encoding="utf-8").read()
    start = src.index("FOOTPRINT")
    body = src[start:src.index("}", start)]
    return {n: float(v) for n, v in re.findall(r'"(\w+)":\s*(\d+(?:\.\d+)?)', body)}


def roundabouts():
    import re
    src = open("scripts/world/city_builder.gd", encoding="utf-8").read()
    line = next(l for l in src.splitlines() if l.startswith("const ROUNDABOUTS"))
    return {n: (float(r), float(w)) for n, r, w in re.findall(r'"(\w+)":\s*\[(\d+(?:\.\d+)?),\s*(\d+(?:\.\d+)?)\]', line)}


def seg_dist(p, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L = dx * dx + dz * dz
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - az) * dz) / L))
    return math.hypot(p[0] - ax - t * dx, p[1] - az - t * dz)


def poly_dist(p, pts):
    return min(seg_dist(p, pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def simplify(pts, tol):
    """Douglas-Peucker."""
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    best, idx = 0.0, 0
    for i in range(1, len(pts) - 1):
        d = seg_dist(pts[i], a, b)
        if d > best:
            best, idx = d, i
    if best <= tol:
        return [a, b]
    return simplify(pts[:idx + 1], tol)[:-1] + simplify(pts[idx:], tol)


def length(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def clip_circle_out(pts, c, r):
    """Pieces of a polyline that lie outside a circle (cut exactly at its edge)."""
    out, cur = [], []
    def inside(p):
        return math.dist(p, c) < r
    def cross(p, q):
        # point on p->q at distance r from c
        lo, hi = 0.0, 1.0
        pin = inside(p)
        for _ in range(30):
            m = (lo + hi) * 0.5
            x = (p[0] + (q[0] - p[0]) * m, p[1] + (q[1] - p[1]) * m)
            if inside(x) == pin:
                lo = m
            else:
                hi = m
        m = (lo + hi) * 0.5
        return (p[0] + (q[0] - p[0]) * m, p[1] + (q[1] - p[1]) * m)
    for i, p in enumerate(pts):
        if not inside(p):
            if not cur and i > 0:
                cur.append(cross(pts[i - 1], p))
            cur.append(p)
        else:
            if cur:
                cur.append(cross(pts[i - 1], p))
                out.append(cur)
                cur = []
    if cur:
        out.append(cur)
    return [o for o in out if len(o) >= 2]


def clip_circle_in(pts, c, r):
    """Pieces of a polyline inside a circle (for keeping streets in their district)."""
    out, cur = [], []
    for p in pts:
        if math.dist(p, c) <= r:
            cur.append(p)
        else:
            if len(cur) >= 2:
                out.append(cur)
            cur = []
    if len(cur) >= 2:
        out.append(cur)
    return out


def clashes(rd, keep):
    """Would laying rd make the network weld through a wall, or two ribbons overlap?

    RoadNet.weld joins any two road points closer than WELD. That is harmless
    near a shared junction, but an interior point of one street beside a
    point of another street that is far from any junction they share makes a
    shortcut through the houses, so such a street is left out.
    """
    pts = rd["pts"]
    w = WIDTH[rd["kind"]]
    ends = [pts[0], pts[-1]]
    for k in keep:
        kp = k["pts"]
        kends = [kp[0], kp[-1]]
        shared = [e for e in ends if min(math.dist(e, q) for q in kends) < 1.0]
        def near_junction(x, margin):
            return any(math.dist(x, j) < margin for j in shared + ends + kends)
        # weld shortcuts: vertex to vertex, as RoadNet.weld sees them
        for p in pts[1:-1]:
            for q in kp:
                if math.dist(p, q) < WELD and not near_junction(q, WELD + 8.0) :
                    return True
        for q in kp[1:-1]:
            for p in pts:
                if math.dist(p, q) < WELD and not near_junction(p, WELD + 8.0):
                    return True
        # ribbons running into each other away from a junction
        gap = (w + WIDTH[k["kind"]]) * 0.5 + 1.0
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            n = max(1, int(math.dist(a, b) / 3.0))
            for j in range(1, n):
                x = (a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n)
                if not near_junction(x, gap * 2.0 + 4.0) and poly_dist(x, kp) < gap:
                    return True
    return False


def main():
    src, did = sys.argv[1], sys.argv[2]
    anchor = ANCHORS[did]
    osm = json.load(open(src, encoding="utf-8"))
    city = load_city()
    dist = next(d for d in city["districts"] if d["id"] == did)
    centre = (dist["center"][0] * S, dist["center"][1] * S)
    radius = dist["radius"] * S
    offs = landmark_offsets()
    lm_pos = {}
    for lm in dist.get("landmarks", []):
        o = offs.get(lm, (0.0, 0.0))
        lm_pos[lm] = (centre[0] + o[0] * S, centre[1] + o[1] * S)
    origin = lm_pos[anchor["landmark"]]
    kx = 111320.0 * math.cos(math.radians(anchor["lat"]))
    kz = 110574.0

    def proj(n):
        return (origin[0] + (n["lon"] - anchor["lon"]) * kx, origin[1] - (n["lat"] - anchor["lat"]) * kz)

    nodes = {e["id"]: e for e in osm["elements"] if e["type"] == "node"}
    ways = [e for e in osm["elements"] if e["type"] == "way" and e.get("tags", {}).get("highway") in WIDTH]
    ways = [w for w in ways if w["tags"].get("area") != "yes"]
    use = {}
    for w in ways:
        for n in w["nodes"]:
            use[n] = use.get(n, 0) + 1
    # split at junctions (nodes shared by two or more ways, or used twice in one)
    pieces = []
    for w in ways:
        kind = w["tags"]["highway"]
        ids = [n for n in w["nodes"] if n in nodes]
        cur = [ids[0]] if ids else []
        for n in ids[1:]:
            cur.append(n)
            if use.get(n, 0) > 1:
                pieces.append((kind, w["tags"].get("name", ""), cur))
                cur = [n]
        if len(cur) >= 2:
            pieces.append((kind, w["tags"].get("name", ""), cur))
    roads = []
    for kind, name, ids in pieces:
        pts = simplify([proj(nodes[n]) for n in ids], 2.0)
        for part in clip_circle_in(pts, centre, radius * 0.93):
            roads.append({"kind": kind, "name": name, "pts": part})
    # cut back from roundabouts and landmark footprints
    rb = roundabouts()
    fp = footprints()
    holes = []
    for lm, p in lm_pos.items():
        if lm in rb:
            holes.append((p, rb[lm][0] + rb[lm][1] * 0.5 + 3.0))
        elif fp.get(lm, 0.0) > 0.0:
            holes.append((p, fp[lm] * 0.9))
    for c, r in holes:
        nxt = []
        for rd in roads:
            for part in clip_circle_out(rd["pts"], c, r):
                nxt.append({**rd, "pts": part})
        roads = nxt
    # arterials crossing the district, as the game lays them (straight legs)
    arts = []
    for r in city["roads"]:
        pts = [(p[0] * S, p[1] * S) for p in r["points"]]
        if any(math.dist(p, centre) < radius * 1.2 for p in pts):
            arts.append((pts, float(r.get("width", 12))))
    for lm, p in lm_pos.items():
        if lm in rb:
            r0 = rb[lm][0]
            ring = [(p[0] + math.cos(a) * r0, p[1] + math.sin(a) * r0) for a in [i * math.tau / 32 for i in range(33)]]
            arts.append((ring, rb[lm][1]))
    keep = []
    for rd in sorted(roads, key=lambda r: (RANK[r["kind"]], -length(r["pts"]))):
        pts = rd["pts"]
        L = length(pts)
        w = WIDTH[rd["kind"]]
        if rd["kind"] == "service" and L < SERVICE_MIN:
            continue
        # a street that runs along an arterial is the arterial itself: the game has it already
        along = sum(1 for p in pts if any(poly_dist(p, a) < aw * 0.5 + w * 0.5 + 6.0 for a, aw in arts))
        mids = [((pts[i][0] + pts[i + 1][0]) * 0.5, (pts[i][1] + pts[i + 1][1]) * 0.5) for i in range(len(pts) - 1)]
        along_mid = sum(1 for p in mids if any(poly_dist(p, a) < aw * 0.5 + w * 0.5 + 4.0 for a, aw in arts))
        if along_mid > 0 and along >= len(pts) - 1:
            continue
        if along_mid * 2 > len(mids):
            continue
        if clashes(rd, keep):
            continue
        keep.append(rd)
    # keep only streets that join up with the arterials or roundabouts:
    # an island of lanes the taxi can't reach is no use
    def touches_art(e):
        return any(poly_dist(e, a) < aw * 0.5 + WELD for a, aw in arts)
    n = len(keep)
    parent = list(range(n + 1))   # n is the arterial network
    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    def union(i, j):
        parent[find(i)] = find(j)
    for i, rd in enumerate(keep):
        for e in (rd["pts"][0], rd["pts"][-1]):
            if touches_art(e):
                union(i, n)
            for j, o in enumerate(keep):
                if j != i and min(math.dist(e, q) for q in o["pts"]) < WELD:
                    union(i, j)
    keep = [rd for i, rd in enumerate(keep) if find(i) == find(n)]
    keep = [rd for rd in keep if length(rd["pts"]) >= MIN_PIECE]
    out = {}
    for name, x, z in re.findall(r'"(\w+)":\s*\[\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\]', body):
        out[name] = (float(x), float(z))
    return out


def footprints():
    import re
    src = open("scripts/procgen/landmarks.gd", encoding="utf-8").read()
    start = src.index("FOOTPRINT")
    body = src[start:src.index("}", start)]
    return {n: float(v) for n, v in re.findall(r'"(\w+)":\s*(\d+(?:\.\d+)?)', body)}


def roundabouts():
    import re
    src = open("scripts/world/city_builder.gd", encoding="utf-8").read()
    line = next(l for l in src.splitlines() if l.startswith("const ROUNDABOUTS"))
    return {n: (float(r), float(w)) for n, r, w in re.findall(r'"(\w+)":\s*\[(\d+(?:\.\d+)?),\s*(\d+(?:\.\d+)?)\]', line)}


def seg_dist(p, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L = dx * dx + dz * dz
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - az) * dz) / L))
    return math.hypot(p[0] - ax - t * dx, p[1] - az - t * dz)


def poly_dist(p, pts):
    return min(seg_dist(p, pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def simplify(pts, tol):
    """Douglas-Peucker."""
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    best, idx = 0.0, 0
    for i in range(1, len(pts) - 1):
        d = seg_dist(pts[i], a, b)
        if d > best:
            best, idx = d, i
    if best <= tol:
        return [a, b]
    return simplify(pts[:idx + 1], tol)[:-1] + simplify(pts[idx:], tol)


def length(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def clip_circle_out(pts, c, r):
    """Pieces of a polyline that lie outside a circle (cut exactly at its edge)."""
    out, cur = [], []
    def inside(p):
        return math.dist(p, c) < r
    def cross(p, q):
        # point on p->q at distance r from c
        lo, hi = 0.0, 1.0
        pin = inside(p)
        for _ in range(30):
            m = (lo + hi) * 0.5
            x = (p[0] + (q[0] - p[0]) * m, p[1] + (q[1] - p[1]) * m)
            if inside(x) == pin:
                lo = m
            else:
                hi = m
        m = (lo + hi) * 0.5
        return (p[0] + (q[0] - p[0]) * m, p[1] + (q[1] - p[1]) * m)
    for i, p in enumerate(pts):
        if not inside(p):
            if not cur and i > 0:
                cur.append(cross(pts[i - 1], p))
            cur.append(p)
        else:
            if cur:
                cur.append(cross(pts[i - 1], p))
                out.append(cur)
                cur = []
    if cur:
        out.append(cur)
    return [o for o in out if len(o) >= 2]


def clip_circle_in(pts, c, r):
    """Pieces of a polyline inside a circle (for keeping streets in their district)."""
    out, cur = [], []
    for p in pts:
        if math.dist(p, c) <= r:
            cur.append(p)
        else:
            if len(cur) >= 2:
                out.append(cur)
            cur = []
    if len(cur) >= 2:
        out.append(cur)
    return out


def clashes(rd, keep):
    """Would laying rd make the network weld through a wall, or two ribbons overlap?

    RoadNet.weld joins any two road points closer than WELD. That is harmless
    near a shared junction, but an interior point of one street beside a
    point of another street that is far from any junction they share makes a
    shortcut through the houses, so such a street is left out.
    """
    pts = rd["pts"]
    w = WIDTH[rd["kind"]]
    ends = [pts[0], pts[-1]]
    for k in keep:
        kp = k["pts"]
        kends = [kp[0], kp[-1]]
        shared = [e for e in ends if min(math.dist(e, q) for q in kends) < 1.0]
        def near_junction(x, margin):
            return any(math.dist(x, j) < margin for j in shared + ends + kends)
        # weld shortcuts: vertex to vertex, as RoadNet.weld sees them
        for p in pts[1:-1]:
            for q in kp:
                if math.dist(p, q) < WELD and not near_junction(q, WELD + 8.0) :
                    return True
        for q in kp[1:-1]:
            for p in pts:
                if math.dist(p, q) < WELD and not near_junction(p, WELD + 8.0):
                    return True
        # ribbons running into each other away from a junction
        gap = (w + WIDTH[k["kind"]]) * 0.5 + 1.0
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            n = max(1, int(math.dist(a, b) / 3.0))
            for j in range(1, n):
                x = (a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n)
                if not near_junction(x, gap * 2.0 + 4.0) and poly_dist(x, kp) < gap:
                    return True
    return False


def main():
    src, did = sys.argv[1], sys.argv[2]
    anchor = ANCHORS[did]
    osm = json.load(open(src, encoding="utf-8"))
    city = load_city()
    dist = next(d for d in city["districts"] if d["id"] == did)
    centre = (dist["center"][0] * S, dist["center"][1] * S)
    radius = dist["radius"] * S
    offs = landmark_offsets()
    lm_pos = {}
    for lm in dist.get("landmarks", []):
        o = offs.get(lm, (0.0, 0.0))
        lm_pos[lm] = (centre[0] + o[0] * S, centre[1] + o[1] * S)
    origin = lm_pos[anchor["landmark"]]
    kx = 111320.0 * math.cos(math.radians(anchor["lat"]))
    kz = 110574.0

    def proj(n):
        return (origin[0] + (n["lon"] - anchor["lon"]) * kx, origin[1] - (n["lat"] - anchor["lat"]) * kz)

    nodes = {e["id"]: e for e in osm["elements"] if e["type"] == "node"}
    ways = [e for e in osm["elements"] if e["type"] == "way" and e.get("tags", {}).get("highway") in WIDTH]
    ways = [w for w in ways if w["tags"].get("area") != "yes"]
    use = {}
    for w in ways:
        for n in w["nodes"]:
            use[n] = use.get(n, 0) + 1
    # split at junctions (nodes shared by two or more ways, or used twice in one)
    pieces = []
    for w in ways:
        kind = w["tags"]["highway"]
        ids = [n for n in w["nodes"] if n in nodes]
        cur = [ids[0]] if ids else []
        for n in ids[1:]:
            cur.append(n)
            if use.get(n, 0) > 1:
                pieces.append((kind, w["tags"].get("name", ""), cur))
                cur = [n]
        if len(cur) >= 2:
            pieces.append((kind, w["tags"].get("name", ""), cur))
    roads = []
    for kind, name, ids in pieces:
        pts = simplify([proj(nodes[n]) for n in ids], 2.0)
        for part in clip_circle_in(pts, centre, radius * 0.93):
            roads.append({"kind": kind, "name": name, "pts": part})
    # cut back from roundabouts and landmark footprints
    rb = roundabouts()
    fp = footprints()
    holes = []
    for lm, p in lm_pos.items():
        if lm in rb:
            holes.append((p, rb[lm][0] + rb[lm][1] * 0.5 + 3.0))
        elif fp.get(lm, 0.0) > 0.0:
            holes.append((p, fp[lm] * 0.9))
    for c, r in holes:
        nxt = []
        for rd in roads:
            for part in clip_circle_out(rd["pts"], c, r):
                nxt.append({**rd, "pts": part})
        roads = nxt
    # arterials crossing the district, as the game lays them (straight legs)
    arts = []
    for r in city["roads"]:
        pts = [(p[0] * S, p[1] * S) for p in r["points"]]
        if any(math.dist(p, centre) < radius * 1.2 for p in pts):
            arts.append((pts, float(r.get("width", 12))))
    for lm, p in lm_pos.items():
        if lm in rb:
            r0 = rb[lm][0]
            ring = [(p[0] + math.cos(a) * r0, p[1] + math.sin(a) * r0) for a in [i * math.tau / 32 for i in range(33)]]
            arts.append((ring, rb[lm][1]))
    keep = []
    for rd in sorted(roads, key=lambda r: (RANK[r["kind"]], -length(r["pts"]))):
        pts = rd["pts"]
        L = length(pts)
        w = WIDTH[rd["kind"]]
        if rd["kind"] == "service" and L < SERVICE_MIN:
            continue
        # a street that runs along an arterial is the arterial itself: the game has it already
        along = sum(1 for p in pts if any(poly_dist(p, a) < aw * 0.5 + w * 0.5 + 6.0 for a, aw in arts))
        mids = [((pts[i][0] + pts[i + 1][0]) * 0.5, (pts[i][1] + pts[i + 1][1]) * 0.5) for i in range(len(pts) - 1)]
        along_mid = sum(1 for p in mids if any(poly_dist(p, a) < aw * 0.5 + w * 0.5 + 4.0 for a, aw in arts))
        if along_mid > 0 and along >= len(pts) - 1:
            continue
        if along_mid * 2 > len(mids):
            continue
        if clashes(rd, keep):
            continue
        keep.append(rd)
    # drop short dead ends (both of their ends must meet something to be worth driving)
    def ends_meet(rd):
        cnt = 0
        for e in (rd["pts"][0], rd["pts"][-1]):
            ok = any(o is not rd and min(math.dist(e, q) for q in o["pts"]) < WELD for o in keep)
            ok = ok or any(poly_dist(e, a) < aw * 0.5 + WELD for a, aw in arts)
            cnt += 1 if ok else 0
        return cnt
    keep = [rd for rd in keep if length(rd["pts"]) >= MIN_PIECE or ends_meet(rd) == 2]
    keep = [rd for rd in keep if ends_meet(rd) >= 1]
    out = {
        "_source": "OpenStreetMap, (c) OpenStreetMap contributors, ODbL 1.0. Made by tools/osm_to_city.py.",
        "_bbox": osm.get("bounds", {}),
        "roads": [{"pts": [[round(x, 1), round(z, 1)] for x, z in rd["pts"]], "w": WIDTH[rd["kind"]],
                   "name": rd["name"], "kind": rd["kind"]} for rd in keep],
    }
    json.dump(out, sys.stdout, ensure_ascii=False, separators=(",", ":"))
    total = sum(length(rd["pts"]) for rd in keep)
    print("%d streets, %.1f km kept of %d pieces" % (len(keep), total / 1000.0, len(roads)), file=sys.stderr)


if __name__ == "__main__":
    main()
