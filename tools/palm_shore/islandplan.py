# 팜 쇼어 섬 설계 확인용: 해안선 · 단 높이 · 길을 위에서 본 그림으로 (잡음 없이)
import math, json, sys
from PIL import Image, ImageDraw

def rot_local(x, z, c, rot):
    dx, dz = x - c[0], z - c[1]
    cs, sn = math.cos(-rot), math.sin(-rot)
    return dx * cs - dz * sn, dx * sn + dz * cs

def ell_pd(x, z, e):
    lx, lz = rot_local(x, z, e["c"], e.get("rot", 0.0))
    return math.hypot(lx / e["r"][0], lz / e["r"][1])

def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * 0.25

def coast(P, x, z):
    d = 1e9
    for b in P["blobs"]:
        pd = ell_pd(x, z, b)
        sd = (pd - 1.0) * min(b["r"])
        d = smin(d, sd, 6.0) if d < 1e8 else sd
    return d

def coast_b(P, x, z):
    d = coast(P, x, z)
    for b in P.get("bays", []):
        pd = ell_pd(x, z, b)
        d = max(d, -(pd - 1.0) * min(b["r"]))
    return d

def level(P, x, z):
    h = 0.0
    for t in P["plateaus"]:
        if ell_pd(x, z, t) < 1.0:
            h += t["h"]
    for ch in P.get("chasms", []):
        if math.hypot((x - ch["c"][0]) / ch["r"][0], (z - ch["c"][1]) / ch["r"][1]) < 0.95:
            h -= 99
    return h

def sample(pts, step):
    out = []
    acc = 0.0
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        L = math.dist((a[0], a[2]), (b[0], b[2]))
        n = max(1, int(L / 0.5))
        for k in range(n):
            t = k / n
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, acc + L * t))
        acc += L
    out.append((pts[-1][0], pts[-1][1], pts[-1][2], acc))
    return out, acc

def main(path, outpng):
    P = json.load(open(path))
    S = 10
    W, H = 124 * S, 92 * S
    img = Image.new("RGB", (W, H))
    px = img.load()
    def to_px(x, z): return int((x + 62) * S), int((z + 46) * S)
    for j in range(0, H, 2):
        for i in range(0, W, 2):
            x, z = i / S - 62, j / S - 46
            d = coast_b(P, x, z)
            if d > 0:
                c = (30, 80, 140)
            elif d > -4.5:
                c = (220, 200, 150)
            else:
                lv = level(P, x, z)
                if lv < -50:
                    c = (20, 40, 70)
                else:
                    g = 90 + int(lv * 7)
                    c = (60 + int(lv * 6), min(255, g + 40), 60)
            for a in (0, 1):
                for b in (0, 1):
                    if i + a < W and j + b < H:
                        px[i + a, j + b] = c
    dr = ImageDraw.Draw(img)
    for rv in P.get("rivers", []):
        dr.line([to_px(p[0], p[1]) for p in rv["pts"]], fill=(80, 170, 255), width=int(rv.get("w", 2.0) * S))
    bad = 0
    for ri, r in enumerate(P["routes"]):
        pts = r["pts"]
        dr.line([to_px(p[0], p[2]) for p in pts], fill=(255, 255, 255), width=2)
        smp, L = sample(pts, 0.5)
        sp = r.get("spacing", P.get("spacing", 3.85))
        two = len(pts) == 2 and sp > 50
        if two:
            continue
        n = max(1, round(L / sp))
        for k in range(n + 1):
            target = L * k / n
            p = min(smp, key=lambda s: abs(s[3] - target))
            x, y, z = p[0], p[1], p[2]
            ok = True
            if r.get("pier"):
                ok = coast_b(P, x, z) > 1.5
            else:
                for ox, oz in ((0, 0), (1.6, 0), (-1.6, 0), (0, 1.6), (0, -1.6)):
                    lv = level(P, x + ox, z + oz)
                    if abs(lv - y) > 0.1 or coast_b(P, x + ox, z + oz) > -1.2:
                        ok = False
            cx, cz = to_px(x, z)
            col = (255, 255, 255) if ok else (255, 0, 0)
            if not ok:
                bad += 1
                print("BAD route", ri, "pt", (round(x, 1), y, round(z, 1)), "level", level(P, x, z), "coast", round(coast_b(P, x, z), 1))
            dr.rectangle([cx - 12, cz - 12, cx + 12, cz + 12], outline=col, width=2)
        dr.text(to_px(pts[0][0], pts[0][2]), str(ri), fill=(255, 255, 0))
    for ri, r in enumerate(P["routes"]):
        pts = r["pts"]
        if len(pts) == 2 and r.get("spacing", 3.85) > 50:
            a, b = pts
            dy = b[1] - a[1]
            L = math.dist((a[0], a[2]), (b[0], b[2]))
            la, lb = level(P, a[0], a[2]), level(P, b[0], b[2])
            st = "ok" if abs(la - a[1]) < 0.1 and abs(lb - b[1]) < 0.1 else "LEVEL MISMATCH"
            print("LINK", ri, "dy", dy, "len", round(L, 1), "slope", round(dy / max(L, 0.1), 2), st, "levels", la, lb)
            dr.line([to_px(a[0], a[2]), to_px(b[0], b[2])], fill=(255, 140, 0), width=4)
    for sp in P.get("marks", []):
        cx, cz = to_px(sp[0], sp[1])
        dr.ellipse([cx - 6, cz - 6, cx + 6, cz + 6], fill=(255, 0, 255))
    img.save(outpng)
    print("bad tiles:", bad)

main(sys.argv[1], sys.argv[2])
