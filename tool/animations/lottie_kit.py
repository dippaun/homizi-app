"""Tiny helpers to hand-author Lottie (bodymovin 5.x) JSON.

Only shape layers: paths, ellipses, rounded rects, strokes, fills, trims.
Times are in frames at 60 fps. Every eased key uses the HOMIZI ease-out
cubic-bezier(0.2, 0.8, 0.2, 1); a soft overshoot is an extra key a few
percent past the target, never a bounce.
"""

import json
import math

FPS = 60


def hexc(h):
    h = h.lstrip('#')
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]


ORANGE = hexc('#F75620')
INK = hexc('#172033')
WHITE = [1, 1, 1, 1]

EASE = ({'x': [0.2], 'y': [0.8]}, {'x': [0.2], 'y': [1]})
LINEAR = ({'x': [0], 'y': [0]}, {'x': [1], 'y': [1]})
SOFT = ({'x': [0.4], 'y': [0]}, {'x': [0.2], 'y': [1]})  # ease-in-out, for loops


def _v(x):
    return x if isinstance(x, list) else [x]


def static(v):
    return {'a': 0, 'k': v}


def anim(keys, ease=EASE):
    """keys: [(frame, value[, ease])]. The last key needs no ease."""
    out = []
    for n, key in enumerate(keys):
        t, v = key[0], key[1]
        e = key[2] if len(key) > 2 else ease
        k = {'t': t, 's': _v(v)}
        if n < len(keys) - 1:
            if e == 'hold':
                k['h'] = 1
            else:
                k['o'], k['i'] = e[0], e[1]
        out.append(k)
    return {'a': 1, 'k': out}


def prop(v):
    """A static value or an already-built animated property."""
    if isinstance(v, dict):
        return v
    return static(v)


# ------------------------------------------------------------------ shapes
def path(points, closed=False, ins=None, outs=None):
    n = len(points)
    return {'ty': 'sh', 'ks': static({
        'i': ins or [[0, 0]] * n,
        'o': outs or [[0, 0]] * n,
        'v': points,
        'c': closed,
    })}


def anim_path(keys, ease=EASE):
    """keys: [(frame, (points, ins, outs, closed))]."""
    out = []
    for n, (t, (pts, ins, outs, closed)) in enumerate(keys):
        k = {'t': t, 's': [{'i': ins, 'o': outs, 'v': pts, 'c': closed}]}
        if n < len(keys) - 1:
            k['o'], k['i'] = ease
        out.append(k)
    return {'ty': 'sh', 'ks': {'a': 1, 'k': out}}


def smooth(points, closed=True, tension=0.38):
    """Catmull-Rom style bezier through points."""
    n = len(points)
    ins, outs = [], []
    for k in range(n):
        if closed:
            p0, p2 = points[k - 1], points[(k + 1) % n]
        else:
            p0 = points[max(k - 1, 0)]
            p2 = points[min(k + 1, n - 1)]
        dx, dy = (p2[0] - p0[0]) * tension / 2, (p2[1] - p0[1]) * tension / 2
        if not closed and k in (0, n - 1):
            dx, dy = dx / 2, dy / 2
        ins.append([-dx, -dy])
        outs.append([dx, dy])
    return path(points, closed, ins, outs)


def ellipse(cx, cy, w, h=None):
    return {'ty': 'el', 'p': static([cx, cy]), 's': static([w, h if h is not None else w]), 'd': 1}


def ellipse_anim(cx, cy, size):
    return {'ty': 'el', 'p': static([cx, cy]), 's': size, 'd': 1}


def rect(cx, cy, w, h, r=0):
    return {'ty': 'rc', 'p': prop([cx, cy]), 's': prop([w, h]), 'r': prop(r), 'd': 1}


def stroke(color, width, opacity=100):
    return {'ty': 'st', 'c': prop(color), 'o': prop(opacity), 'w': prop(width),
            'lc': 2, 'lj': 2, 'ml': 4, 'bm': 0}


def fill(color, opacity=100):
    return {'ty': 'fl', 'c': prop(color), 'o': prop(opacity), 'r': 1, 'bm': 0}


def trim(start=0, end=100, offset=0):
    return {'ty': 'tm', 's': prop(start), 'e': prop(end), 'o': prop(offset), 'm': 1}


def tr(p=(0, 0), a=(0, 0), s=(100, 100), r=0, o=100):
    def v(x):
        return x if isinstance(x, dict) else static(list(x))
    return {'ty': 'tr', 'p': v(p), 'a': v(a), 's': v(s),
            'r': prop(r), 'o': prop(o), 'sk': static(0), 'sa': static(0)}


def group(items, transform=None, name='g'):
    return {'ty': 'gr', 'nm': name, 'it': list(items) + [transform or tr()]}


# ------------------------------------------------------------------ layers
class Comp:
    def __init__(self, name, seconds, w=1080, h=1080):
        self.name = name
        self.op = round(seconds * FPS)
        self.w, self.h = w, h
        self.layers = []
        self.markers = []

    def layer(self, shapes, p=None, a=(0, 0), s=(100, 100), r=0, o=100,
              ip=0, op=None, parent=None, name=None):
        """Adds a shape layer on top of the ones before. Returns its index."""
        ind = len(self.layers) + 1
        ks = {
            'o': prop(o), 'r': prop(r),
            'p': p if isinstance(p, dict) else static(list(p or (0, 0)) + [0]),
            'a': static(list(a) + [0]),
            's': prop(list(s) + [100]) if not isinstance(s, dict) else s,
        }
        layer = {'ddd': 0, 'ind': ind, 'ty': 4, 'nm': name or f'l{ind}', 'sr': 1,
                 'ks': ks, 'ao': 0, 'shapes': shapes, 'ip': ip,
                 'op': self.op if op is None else op, 'st': 0, 'bm': 0}
        if parent:
            layer['parent'] = parent
        self.layers.append(layer)
        return ind

    def marker(self, name, start, duration):
        self.markers.append({'tm': start, 'cm': name, 'dr': duration})

    def json(self):
        # Lottie draws the first layer on top: reverse so later = on top.
        layers = list(reversed(self.layers))
        doc = {'v': '5.7.4', 'fr': FPS, 'ip': 0, 'op': self.op, 'w': self.w,
               'h': self.h, 'nm': self.name, 'ddd': 0, 'assets': [],
               'layers': layers, 'markers': self.markers}
        return json.dumps(doc, separators=(',', ':'))


def anim_scale(keys, ease=EASE):
    """keys: [(frame, sx[, sy][, ease])] → animated 3-d scale."""
    out = []
    for k in keys:
        t, sx = k[0], k[1]
        sy = k[2] if len(k) > 2 and not isinstance(k[2], tuple) and k[2] != 'hold' else sx
        e = k[-1] if isinstance(k[-1], (tuple, str)) and len(k) > 2 else ease
        out.append((t, [sx, sy, 100], e))
    return anim(out, ease)


def anim_pos(keys, ease=EASE):
    return anim([(k[0], [k[1], k[2], 0]) + ((k[3],) if len(k) > 3 else ()) for k in keys], ease)


def heart_pts(cx, cy, size):
    """A rounded heart centred on (cx, cy), about [size] wide."""
    s = size / 2
    v = [(0, 0.82), (-0.94, -0.12), (-0.5, -0.74), (0, -0.44), (0.5, -0.74), (0.94, -0.12)]
    i = [(0.42, -0.36), (0.0, 0.3), (-0.26, 0), (-0.04, -0.2), (-0.24, 0), (0, -0.3)]
    o = [(-0.42, -0.36), (0, -0.3), (0.24, 0), (0.04, -0.2), (0.26, 0), (0, 0.3)]
    pts = [[cx + x * s, cy + y * s] for x, y in v]
    return path(pts, True, [[x * s, y * s] for x, y in i], [[x * s, y * s] for x, y in o])


def pin_pts(size=1.0):
    """Map pin with its tip at (0, 0), pointing down."""
    k = size
    v = [[0, 0], [-36 * k, -70 * k], [0, -108 * k], [36 * k, -70 * k]]
    i = [[16 * k, -22 * k], [0, 24 * k], [-21 * k, 0], [0, -22 * k]]
    o = [[-16 * k, -22 * k], [0, -22 * k], [21 * k, 0], [0, 24 * k]]
    return path(v, True, i, o)


def house_pts(cx, base, w, h, roof):
    """Closed house outline: walls of width w and height h, roof rise."""
    x0, x1 = cx - w / 2, cx + w / 2
    top = base - h
    return [[x0, base], [x0, top], [cx, top - roof], [x1, top], [x1, base]]


def star4(cx, cy, r):
    """A soft four-point sparkle."""
    q = r * 0.28
    pts = [[cx, cy - r], [cx + q, cy - q], [cx + r, cy], [cx + q, cy + q],
           [cx, cy + r], [cx - q, cy + q], [cx - r, cy], [cx - q, cy - q]]
    return path(pts, True)


def circle_pos(cx, cy, r, deg):
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)
