# THE TRAILER'S TRANSITIONS (Kong, 2026-12-30: "scene transitions can be more
# creative/fluid"). Each is something out of the game's own world, painted over
# the last frames of one shot and the first of the next, half each side of the
# beat. cut.py names one per cut (EDIT) and hands the frames here.
#   wave r|l|u   a swell with a foam edge washes the next shot in
#   iris x,y     the dial's ring opens from a point (parts of the screen)
#   wash         brushed in like a chapter's painting
#   mist         the North's fog rolls over and off
#   smoke        a broadside's smoke
#   page r|l     the next page laid over, its edge cut on a slant
#   dive x,y     straight in at a point, and out into the next
#   bolt         a fork of lightning splits the picture
#   ember        burns through from the middle, like the forge
#   fade         a plain dissolve
import hashlib, os, pathlib, subprocess
import numpy as np
from PIL import Image, ImageFilter

W, H = 1920, 1080
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)


def noise(seed, cell, w=W, h=H, octaves=4):
    """Soft clouds, 0 to 1, spread evenly."""
    rng, out, amp = np.random.default_rng(seed), np.zeros((h, w), np.float32), 1.0
    for o in range(octaves):
        c = max(2, cell >> o)
        small = rng.random((h // c + 3, w // c + 3)).astype(np.float32)
        out += amp * np.asarray(Image.fromarray(small).resize((w, h), Image.BICUBIC))
        amp *= 0.5
    lo, hi = np.percentile(out, [1, 99])
    return np.clip((out - lo) / (hi - lo), 0, 1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, m):
    return a + (b - a) * (m[..., None] if getattr(m, "ndim", 0) == 2 else m)


def zoomed(im, k, cx, cy):
    """The picture k times larger about a point."""
    x, y = cx * W, cy * H
    box = (x - x / k, y - y / k, x + (W - x) / k, y + (H - y) / k)
    return np.asarray(Image.fromarray(im).resize((W, H), Image.BILINEAR, box=box), np.float32)


def slid(im, dx):
    out = np.zeros((H, W, 3), np.float32)
    dx = int(dx)
    if dx >= W or dx <= -W:
        return out
    if dx >= 0:
        out[:, dx:] = im[:, :W - dx]
    else:
        out[:, :W + dx] = im[:, -dx:]
    return out


FOAM = np.array([236, 246, 242], np.float32)


def render(kind, A, B):
    """Frames of A and B (n, H, W, 3 uint8) -> the frames between them."""
    name, _, arg = kind.partition(" ")
    n = len(A)
    seed = sum(map(ord, kind)) + int(A[0][::97, ::97].sum()) % 997
    if name in ["iris", "dive"]:
        cx, cy = (float(v) for v in (arg or "0.5,0.5").split(","))
    if name == "wave":
        up = arg == "u"
        along, across, span = (H - YY, XX, H) if up else ((XX if arg != "l" else W - XX), YY, W)
        lumps, fine = noise(seed, 150), noise(seed + 1, 34)
        shape = 70 * np.sin(across / 190.0 + seed) + 34 * np.sin(across / 71.0) + 120 * (lumps - 0.5)
    elif name == "wash":
        field = 1.0 * np.hypot((XX - W * 0.35) / W, (YY - H * 0.5) / H * 0.8) + 0.2 * noise(seed, 200)
        field = (field - field.min()) / (field.max() - field.min())
    elif name == "ember":
        field = 1.0 * np.hypot((XX - W * 0.5) / W, (YY - H * 0.5) / H * 0.7) + 0.2 * noise(seed, 150)
        field = (field - field.min()) / (field.max() - field.min())
    elif name in ["mist", "smoke"]:
        cloud = noise(seed, 420 if name == "mist" else 260, W * 2, H, 5)
    elif name == "bolt":
        rng = np.random.default_rng(seed)
        ys = np.linspace(0, H, 15)
        xs = W * 0.5 + 150 - np.linspace(0, 300, 15) + rng.uniform(-105, 105, 15)
        line = np.interp(YY[:, 0], ys, xs).astype(np.float32)[:, None]
        off = np.abs(XX - line)
    for i in range(n):
        u = (i + 0.5) / n
        e = u * u * (3 - 2 * u)
        a, b = A[i].astype(np.float32), B[i].astype(np.float32)
        if name == "wave":
            edge = -330 + (span + 660) * e
            d = edge + shape - along             # how far behind the front
            out = mix(a * (1 - 0.35 * step(-190, 0, d) * (d < 0))[..., None], b, step(-3, 3, d))
            crest = step(-16, 4, d) * (1 - step(20, 95, d + 70 * (fine - 0.5)))
            lace = step(0, 60, d) * (1 - step(120, 330, d)) * step(0.56, 0.7, fine) * 0.6
            out = mix(out, FOAM, np.clip(np.maximum(crest * 0.95, lace), 0, 1))
        elif name == "iris":
            r = np.hypot(XX - cx * W, YY - cy * H)
            R = 150 + (np.hypot(max(cx, 1 - cx) * W, max(cy, 1 - cy) * H) + 60) * (e ** 1.7)
            R = R if u > 0.12 else 150 * (u / 0.12)
            thick = 9 + 12 * e
            out = mix(a * (0.72 + 0.28 * step(0, 260, r - R))[..., None], b, step(-1.5, 1.5, R - r))
            out = mix(out, np.array([240, 228, 200], np.float32), 1 - step(thick - 2, thick, np.abs(r - R)))
        elif name == "wash":
            k = -0.12 + 1.24 * e
            m = step(-0.035, 0.035, k - field)
            rim = np.exp(-((k - field) / 0.045) ** 2)
            out = mix(a, b, m)
            out = mix(out, np.array([238, 226, 198], np.float32), rim * 0.8)
        elif name == "ember":
            k = -0.1 + 1.25 * e
            d = k - field
            out = mix(a * (1 - 0.8 * np.exp(-(np.minimum(d, 0) / 0.07) ** 2) * (d < 0))[..., None], b, step(-0.004, 0.004, d))
            out = out + np.exp(-(d / 0.035) ** 2)[..., None] * np.array([255, 128, 34], np.float32)
            out = out + np.exp(-(d / 0.010) ** 2)[..., None] * np.array([120, 130, 90], np.float32)
        elif name in ["mist", "smoke"]:
            s = int((W * 0.55) * u)
            c = cloud[:, W - s:2 * W - s]
            peak = np.sin(np.pi * u) ** 0.75
            dens = np.clip(step(1 - peak * 1.25, 1.35 - peak * 1.25, 0.25 + 0.75 * c), 0, 1)
            out = mix(a, b, step(0.36, 0.64, u))
            lit = 0.82 + 0.18 * c
            tone = np.array([196, 210, 216] if name == "mist" else [148, 146, 144], np.float32) * lit[..., None]
            out = out + (tone - out) * dens[..., None]
            if name == "smoke" and u < 0.4:     # the guns, lighting it from within
                g = np.exp(-(np.hypot(XX - W * 0.42, YY - H * 0.5) / 620) ** 2) * (1 - u / 0.4)
                out = out + g[..., None] * np.array([255, 190, 96], np.float32)
        elif name == "page":
            q = 1 - (1 - u) ** 3
            sgn = 1 if arg != "l" else -1
            dx = (W + 160) * (1 - q)
            lean = 60 * (YY / H - 0.5)
            pos = XX if sgn > 0 else W - XX
            d = pos - dx - lean + 34             # in from the right (r) or left (l)
            under = slid(A[i], -sgn * W * 0.22 * q)
            under *= (1 - 0.55 * np.exp(-np.maximum(-d, 0) / 90))[..., None]
            out = mix(under, slid(B[i], sgn * max(0.0, dx - 70)) if dx - 70 < W else under, step(-1.5, 1.5, d))
        elif name == "dive":
            out = mix(zoomed(A[i], 1 + 2.4 * u ** 2.2, cx, cy), zoomed(B[i], 1 + 0.55 * (1 - u) ** 2.2, 0.5, 0.5), float(step(0.38, 0.66, u)))
        elif name == "bolt":
            k = max(0.0, (u - 0.18) / 0.82)
            gap = (W * 0.75) * k ** 1.8
            out = mix(a * (1 - 0.35 * min(1, u * 4)), b, step(-2, 2, gap - off))
            glow = np.exp(-np.abs(off - gap) / 42) * (1 - k * 0.6) * min(1, u * 9)
            out = out + glow[..., None] * np.array([120, 205, 255], np.float32) + (np.abs(off - gap) < 6)[..., None] * 180.0
            out = out + 150.0 * max(0.0, 1 - abs(u - 0.2) / 0.12)
        else:
            out = mix(a, b, e)
        yield np.clip(out, 0, 255).astype(np.uint8)


def frames(clip, t, look, count):
    r = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{max(0, t):.4f}", "-i", clip, "-frames:v", str(count),
                        "-vf", look + ",format=rgb24", "-f", "rawvideo", "-"], capture_output=True)
    f = np.frombuffer(r.stdout, np.uint8).reshape(-1, H, W, 3)
    return f if len(f) >= count else np.concatenate([f, np.repeat(f[-1:], count - len(f), 0)])


def paint(job):
    """One transition into its own clip; left alone when nothing it is made of has changed."""
    kind, a, b, count, path = job
    here = pathlib.Path(__file__).read_bytes()
    key = hashlib.md5(repr((job, os.path.getmtime(a[0]), os.path.getmtime(b[0]))).encode() + here).hexdigest()
    note = pathlib.Path(path + ".key")
    if note.exists() and pathlib.Path(path).exists() and note.read_text() == key:
        return
    pipe = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", "60", "-i", "-",
                             "-pix_fmt", "yuv420p", "-c:v", "libx264", "-preset", "ultrafast", "-crf", "8", path], stdin=subprocess.PIPE)
    for f in render(kind, frames(*a, count), frames(*b, count)):
        pipe.stdin.write(f.tobytes())
    pipe.stdin.close()
    if pipe.wait() == 0:
        note.write_text(key)


if __name__ == "__main__":
    import json, sys
    paint(json.loads(sys.argv[1]))
