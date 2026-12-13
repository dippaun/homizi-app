"""Builds the HOMIZI Lottie animations into assets/animations/.

Run from the repo root:  python3 tool/animations/build_animations.py
Palette: orange #F75620, ink #172033, white. Transparent, no text, 60 fps,
1080x1080 (pull_refresh 120x120). Ease-out cubic-bezier(0.2, 0.8, 0.2, 1).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lottie_kit import (  # noqa: E402
    EASE, INK, LINEAR, ORANGE, SOFT, WHITE, Comp, anim, ellipse, fill, group,
    heart_pts, house_pts, path, pin_pts, rect, smooth, star4, stroke, tr, trim,
)

OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'animations')
EASE_IN = ({'x': [0.55], 'y': [0]}, {'x': [0.85], 'y': [0.45]})


def s3(x, y=None):
    return [x, x if y is None else y, 100]


def p3(x, y):
    return [x, y, 0]


# 1 ---------------------------------------------------------------- splash
def splash_logo():
    c = Comp('splash_logo', 1.6)
    outline = group([
        path(house_pts(540, 800, 480, 300, 200) + [[300, 800]]),
        trim(0, anim([(0, 0), (36, 100)])),
        stroke(INK, 40),
    ], name='outline')
    door = group([
        rect(540, 705, 150, 190, 22),
        fill(ORANGE, anim([(36, 0), (48, 100)])),
    ], tr(p=(540, 800), a=(540, 800), s=anim([(36, [100, 0]), (60, [100, 100])])), name='door')
    c.layer([outline, door], p=(540, 560), a=(540, 560),
            s=anim([(0, s3(92), 'hold'), (60, s3(92)), (80, s3(101.6)), (96, s3(100))]))
    return c


# 2 ------------------------------------------------------------- searching
def searching_loader():
    c = Comp('searching_loader', 2.0)
    c.layer([group([path([[200, 720], [880, 720]]), stroke(INK, 8, 35)])])
    for x in (300, 540, 780):
        c.layer([group([path(house_pts(x, 720, 110, 80, 56)), stroke(INK, 12)])])
    hops = [(0, 300), (30, 540), (60, 780), (90, 540), (120, 300)]
    for t, x in hops[:-1]:
        c.layer([group([ellipse(0, 0, 80, 24), stroke(ORANGE, 6)])],
                p=(x, 578), s=anim([(t, s3(40)), (t + 28, s3(230))]),
                o=anim([(t, 70), (t + 28, 0)]), ip=t, op=t + 28)
    xs = anim([(t, x, SOFT) for t, x in hops])
    ys = []
    for t, _ in hops[:-1]:
        ys += [(t, 570), (t + 15, 440, EASE_IN)]
    ys.append((120, 570))
    scale = [(0, s3(112, 88)), (6, s3(100, 100)), (26, s3(95, 106))]
    for t in (30, 60, 90):
        scale += [(t, s3(112, 88)), (t + 6, s3(100, 100)), (t + 26, s3(95, 106))]
    scale.append((120, s3(112, 88)))
    pin = group([pin_pts(1.1), fill(ORANGE)], name='pin')
    dot = group([ellipse(0, -77, 28), fill(WHITE)], name='dot')
    c.layer([dot, pin], p={'s': True, 'x': xs, 'y': anim(ys)}, s=anim(scale))
    return c


# 3 ------------------------------------------------------------------ like
def like_sent():
    c = Comp('like_sent', 0.9)
    for k in range(8):
        a = math.radians(k * 45 + 22.5)
        x0, y0 = 540 + 170 * math.cos(a), 560 + 170 * math.sin(a)
        x1, y1 = 540 + 400 * math.cos(a), 560 + 400 * math.sin(a)
        c.layer([group([ellipse(0, 0, 28 if k % 2 else 22), fill(ORANGE if k % 2 == 0 else INK)])],
                p=anim([(10, p3(x0, y0)), (40, p3(x1, y1))]),
                s=anim([(10, s3(100)), (40, s3(40))]),
                o=anim([(10, 0), (14, 100), (40, 0)]), ip=10, op=41)
    heart = group([
        heart_pts(540, 560, 440),
        fill(ORANGE, anim([(4, 0), (16, 100)])),
        stroke(anim([(4, INK), (16, ORANGE)]), 30),
    ], name='heart')
    c.layer([heart], p=(540, 560), a=(540, 560),
            s=anim([(0, s3(60)), (16, s3(115)), (30, s3(100))]))
    return c


# 4 ----------------------------------------------------------------- match
def its_a_match():
    c = Comp('its_a_match', 2.2)
    rnd = random.Random(7)
    for k in range(16):
        t0 = 48 + rnd.randint(0, 20)
        x = rnd.randint(150, 930)
        y0 = rnd.randint(-60, 160)
        r0 = rnd.randint(0, 180)
        dur = 62
        c.layer([group([rect(0, 0, 14, 46, 7), fill(ORANGE if k % 2 else INK)])],
                p=anim([(t0, p3(x, y0)), (t0 + dur, p3(x + rnd.randint(-60, 60), y0 + 520))], LINEAR),
                r=anim([(t0, r0), (t0 + dur, r0 + rnd.choice([-1, 1]) * 200)], LINEAR),
                o=anim([(t0, 0), (t0 + 6, 100), (t0 + dur - 22, 100), (t0 + dur, 0)]),
                ip=t0, op=t0 + dur)
    c.layer([group([ellipse(0, 0, 300, 300), stroke(INK, 26), fill(WHITE)])],
            p=anim([(0, p3(-220, 560)), (30, p3(432, 560)), (44, p3(420, 560))]))
    c.layer([group([ellipse(0, 0, 300, 300), fill(INK)])],
            p=anim([(0, p3(1300, 560)), (30, p3(648, 560)), (44, p3(660, 560))]))
    c.layer([group([ellipse(0, 0, 240), fill(ORANGE)])], p=(540, 360),
            s=anim([(52, s3(60)), (100, s3(170))]),
            o=anim([(52, 0), (64, 32), (100, 0)]), ip=52, op=101)
    c.layer([group([heart_pts(0, 0, 170), fill(ORANGE), stroke(WHITE, 16)])],
            p=anim([(40, p3(540, 450)), (60, p3(540, 360))]),
            s=anim([(40, s3(0)), (56, s3(120)), (68, s3(100))]), ip=40)
    return c


# 5 --------------------------------------------------------------- success
def success_tick():
    c = Comp('success_tick', 1.0)
    c.layer([group([ellipse(0, 0, 440), stroke(ORANGE, 10)])], p=(540, 540),
            s=anim([(22, s3(100)), (58, s3(150))]), o=anim([(22, 60), (58, 0)]), ip=22, op=59)
    c.layer([group([ellipse(0, 0, 440), fill(ORANGE)])], p=(540, 540),
            s=anim([(0, s3(0)), (16, s3(108)), (26, s3(100))]))
    c.layer([group([path([[432, 548], [505, 620], [655, 466]]),
                    trim(0, anim([(16, 0), (40, 100)])), stroke(WHITE, 44)])])
    return c


# 6 ------------------------------------------------------------------- otp
def otp_verified():
    c = Comp('otp_verified', 1.2)
    phone = c.layer([
        group([path([[505, 268], [575, 268]]), stroke(INK, 14)]),
        group([rect(540, 540, 380, 660, 64), stroke(INK, 26)]),
    ], p=(540, 870), a=(540, 870),
        r=anim([(0, 0, 'hold'), (56, 0), (61, -5), (66, 3), (71, 0)]))
    for i in range(6):
        x = 540 + (i - 2.5) * 54
        t = round(4 + i * 3.6)
        c.layer([group([ellipse(0, 0, 30), fill(ORANGE, anim([(t, 0), (t + 6, 100)])),
                        stroke(anim([(t, INK), (t + 6, ORANGE)]), 6)])],
                p=anim([(34, p3(x, 540)), (46, p3(540, 540))]),
                s=anim([(34, s3(100)), (46, s3(40))]),
                o=anim([(40, 100), (46, 0)]), op=46, parent=phone)
    c.layer([group([ellipse(0, 0, 170), fill(ORANGE)])], p=(540, 540),
            s=anim([(40, s3(0)), (52, s3(108)), (58, s3(100))]), ip=40, parent=phone)
    c.layer([group([path([[503, 543], [530, 570], [580, 516]]),
                    trim(0, anim([(48, 0), (62, 100)])), stroke(WHITE, 18)])],
            ip=48, parent=phone)
    return c


# 7 -------------------------------------------------------------- location
def location_permission():
    intro, loop = 30, 144
    c = Comp('location_permission', (intro + loop) / 60)
    c.marker('intro', 0, intro)
    c.marker('loop', intro, loop)
    grid = []
    for k in range(7):
        v = 180 + 120 * k
        grid.append(path([[v, 160], [v, 920]]))
        grid.append(path([[160, v], [920, v]]))
    c.layer([group(grid + [stroke(INK, 4, 16)]),
             group([path([[160, 780], [920, 380]]), path([[420, 160], [620, 920]]),
                    stroke(INK, 16, 22)])])
    end = intro + loop
    for k in range(3):
        start = intro + 48 * k
        for s0, ip, op in ((start, start, end), (start - loop, intro, start)):
            if op <= ip:
                continue
            c.layer([group([ellipse(0, 0, 100, 34), stroke(ORANGE, 5)])], p=(540, 600),
                    s=anim([(s0, s3(100)), (s0 + loop, s3(560))], LINEAR),
                    o=anim([(s0, 55), (s0 + loop, 0)], LINEAR), ip=ip, op=op)
    c.layer([group([ellipse(0, 0, 130, 36), fill(INK, 14)])], p=(540, 604),
            s=anim([(0, s3(30)), (16, s3(100))]))
    c.layer([group([ellipse(0, -84, 34), fill(WHITE)]), group([pin_pts(1.25), fill(ORANGE)])],
            p=anim([(0, p3(540, -140), EASE_IN), (16, p3(540, 600)), (22, p3(540, 584)), (30, p3(540, 600))]),
            s=anim([(0, s3(100)), (14, s3(94, 108)), (16, s3(114, 88)), (22, s3(97, 104)), (30, s3(100))]))
    return c


# 8 ----------------------------------------------------------------- empty
def sofa(cx, base, w, ink_w, white=True):
    seat_h, back_h = w * 0.2, w * 0.34
    shapes = []

    def part(items):
        body = list(items) + ([fill(WHITE)] if white else []) + [stroke(INK, ink_w)]
        return group(body)
    shapes.append(group([path([[cx - w * 0.38, base], [cx - w * 0.38, base + 34]]),
                         path([[cx + w * 0.38, base], [cx + w * 0.38, base + 34]]),
                         stroke(INK, ink_w)]))
    shapes.append(part([rect(cx - w / 2 + w * 0.06, base - seat_h * 0.95, w * 0.13, seat_h * 1.9, w * 0.06)]))
    shapes.append(part([rect(cx + w / 2 - w * 0.06, base - seat_h * 0.95, w * 0.13, seat_h * 1.9, w * 0.06)]))
    shapes.append(part([rect(cx, base - seat_h / 2, w * 0.82, seat_h, w * 0.05)]))
    shapes.append(part([rect(cx, base - seat_h - back_h / 2 + 10, w * 0.78, back_h, w * 0.08)]))
    return shapes


def empty_matches():
    c = Comp('empty_matches', 3.0)
    c.layer([group([path([[170, 790], [930, 790]]), stroke(INK, 10, 25)])])
    c.layer([group([ellipse(772, 590, 18), fill(INK)]),
             group([rect(820, 585, 170, 400, 14), stroke(INK, 18)])])
    c.layer(sofa(440, 740, 420, 18))
    c.layer([group([heart_pts(0, 0, 76), fill(ORANGE)])],
            p={'s': True,
               'x': anim([(20, 440, SOFT), (70, 462, SOFT), (120, 428)]),
               'y': anim([(20, 600), (125, 330)])},
            s=anim([(20, s3(50)), (40, s3(100))]),
            o=anim([(20, 0), (36, 100), (96, 100), (125, 0)]), ip=20, op=126)
    return c


def bubble(cx, cy, w, h, tail_left):
    x0 = cx - w / 2 + 70 if tail_left else cx + w / 2 - 70
    d = -1 if tail_left else 1
    tail = path([[x0 - d * 30, cy + h / 2 - 4], [x0 + d * 26, cy + h / 2 + 64], [x0 + d * 52, cy + h / 2 - 4]])
    return [group([tail, fill(WHITE), stroke(INK, 18)]), group([rect(cx, cy, w, h, 70), fill(WHITE), stroke(INK, 18)])]


def empty_chats():
    c = Comp('empty_chats', 3.0)
    c.layer(bubble(430, 440, 400, 230, True), p=anim([(0, p3(0, 0), SOFT), (90, p3(0, -16), SOFT), (180, p3(0, 0))]))
    b = c.layer(bubble(650, 650, 400, 230, False),
                p=anim([(0, p3(0, 0), SOFT), (90, p3(0, 14), SOFT), (180, p3(0, 0))]))
    for i in range(3):
        t = 30 + 12 * i
        c.layer([group([ellipse(590 + 60 * i, 650, 32), fill(ORANGE)])], parent=b,
                o=anim([(t, 0), (t + 10, 100), (132, 100), (150, 0)]),
                p=anim([(t, p3(0, 8)), (t + 10, p3(0, 0)), (t + 24, p3(0, -6), SOFT), (t + 40, p3(0, 0))]),
                ip=t, op=151)
    return c


def empty_listings():
    c = Comp('empty_listings', 3.0)
    roads = [path([[160, 470], [920, 470]]), path([[160, 690], [920, 690]]),
             path([[430, 200], [430, 900]]), path([[680, 200], [680, 900]])]
    c.layer([group(roads + [stroke(INK, 10, 16)])])
    houses = [(300, 420), (560, 620), (800, 420), (310, 850), (790, 850)]
    c.layer([group([path(house_pts(x, y, 96, 70, 48), closed=True) for x, y in houses]
                   + [stroke(INK, 12)])])
    # The lens rests 18 frames on each house; sparkles appear while it rests.
    stops = [(0, 0), (45, 1), (90, 2), (135, 4)]
    keys = []
    for t, hi in stops:
        x, y = houses[hi]
        keys += [(t, p3(x, y - 60), 'hold'), (t + 18, p3(x, y - 60), SOFT)]
        for dx, dy, r, lag in ((84, -128, 34, 0), (-74, -36, 24, 5)):
            c.layer([group([star4(0, 0, r), fill(ORANGE)])], p=(x + dx, y + dy),
                    s=anim([(t + 2 + lag, s3(0)), (t + 12 + lag, s3(100)), (t + 26 + lag, s3(0))]),
                    r=anim([(t + 2 + lag, 0), (t + 26 + lag, 60)]), ip=t + 2 + lag, op=t + 27 + lag)
    keys.append((180, p3(houses[0][0], houses[0][1] - 60)))
    lens = [group([path([[60, 60], [126, 126]]), stroke(INK, 28)]),
            group([ellipse(0, 0, 170), stroke(INK, 20)])]
    c.layer(lens, p=anim(keys))
    return c


# 9 --------------------------------------------------------------- refresh
def pull_refresh():
    c = Comp('pull_refresh', 1.0, 120, 120)
    c.layer([group([path([[37, 62], [37, 96], [83, 96], [83, 62]]), stroke(INK, 9)])])
    c.layer([group([path([[30, 58], [60, 32], [90, 58]]), stroke(ORANGE, 9)])],
            p=(60, 49), a=(60, 49), r=anim([(0, 0), (60, 360)], LINEAR))
    return c


# 10 ------------------------------------------------------------ onboarding
def sway(amp, period=240, axis='x'):
    """A soft back-and-forth drift that loops: the parallax for one layer."""
    def v(d):
        return p3(d, 0) if axis == 'x' else p3(0, d)
    return anim([(0, v(0), SOFT), (period // 2, v(amp), SOFT), (period, v(0))])


def onboard_flat():
    c = Comp('onboard_flat', 4.0)
    wins = [rect(x, y, 90, 110, 12) for x in (230, 850) for y in (260, 450)]
    c.layer([group([rect(540, 440, 820, 640, 30), stroke(INK, 12, 30)]),
             group(wins + [stroke(INK, 10, 30)])], p=sway(-10))
    door_light = c.layer([group([rect(620, 500, 220, 380, 14), fill(ORANGE, anim(
        [(0, 20, SOFT), (120, 100, SOFT), (240, 20)]))])], p=sway(-4))
    c.layer([group([ellipse(690, 510, 16), fill(INK)]),
             group([rect(620, 500, 220, 380, 14), fill(WHITE), stroke(INK, 14)])],
            p=(510, 500), a=(510, 500),
            s=anim([(0, s3(100, 100), SOFT), (120, s3(26, 100), SOFT), (240, s3(100, 100))]),
            parent=door_light)
    c.layer([group([rect(620, 500, 240, 400, 18), stroke(INK, 16)])], p=sway(-4))
    for x, rot in ((270, -5), (390, 4)):
        leaves = [smooth([[x, 760], [x - 50, 680], [x - 10, 610], [x + 8, 690]]),
                  smooth([[x, 760], [x + 54, 660], [x + 18, 600], [x - 4, 690]]),
                  smooth([[x, 760], [x - 6, 640], [x + 10, 560], [x + 20, 650]])]
        c.layer([group(leaves + [fill(WHITE), stroke(INK, 12)])], p=(x, 760), a=(x, 760),
                r=anim([(0, 0, SOFT), (120, rot, SOFT), (240, 0)]))
        c.layer([group([path([[x - 48, 750], [x + 48, 750], [x + 34, 840], [x - 34, 840]], True),
                        fill(ORANGE), stroke(INK, 12)])])
    rails = [path([[150, 700], [930, 700]]), path([[150, 870], [930, 870]])]
    rails += [path([[x, 700], [x, 870]]) for x in range(180, 930, 70)]
    c.layer([group(rails + [stroke(INK, 14)])], p=sway(14))
    return c


def onboard_flatmate():
    c = Comp('onboard_flatmate', 4.0)
    c.layer([group([rect(300, 230, 200, 130, 16), stroke(INK, 12, 35)]),
             group([path([[880, 260], [880, 520]]), path([[820, 260], [940, 260], [910, 200], [850, 200]], True),
                    stroke(INK, 12, 35)])], p=sway(-12))
    w, base = 640, 790
    c.layer([group([rect(540, base - 128 - 108 + 10, w * 0.78, 216, 50), fill(WHITE), stroke(INK, 18)])])
    for x in (430, 650):
        c.layer([group([ellipse(x, 430, 110), fill(INK)]),
                 group([rect(x, 590, 190, 230, 95), fill(INK)])])
    c.layer([group([path([[720, 545], [790, 470], [800, 410]]), stroke(INK, 40)])],
            p=(720, 545), a=(720, 545),
            r=anim([(0, 0), (22, -26, SOFT), (40, 6, SOFT), (58, -24, SOFT), (78, 0, 'hold'), (240, 0)]))
    seat_h = w * 0.2
    c.layer([group([rect(540, base - seat_h / 2, w * 0.86, seat_h, 34), fill(WHITE), stroke(INK, 18)]),
             group([rect(540 - w / 2 + 30, base - seat_h * 0.95, 84, seat_h * 1.9, 38), fill(WHITE), stroke(INK, 18)]),
             group([rect(540 + w / 2 - 30, base - seat_h * 0.95, 84, seat_h * 1.9, 38), fill(WHITE), stroke(INK, 18)]),
             group([path([[310, base], [310, base + 36]]), path([[770, base], [770, base + 36]]), stroke(INK, 18)])])
    c.layer([group([heart_pts(0, 0, 80), fill(ORANGE)])],
            p=anim([(90, p3(540, 400)), (200, p3(548, 200))]),
            s=anim([(90, s3(40)), (112, s3(100))]),
            o=anim([(90, 0), (106, 100), (170, 100), (200, 0)]), ip=90, op=201)
    return c


def onboard_safe():
    c = Comp('onboard_safe', 4.0)
    rnd = random.Random(3)
    for k in range(6):
        x, y = rnd.randint(170, 910), rnd.randint(170, 910)
        if 330 < x < 750 and 230 < y < 860:
            x = 200 if x < 540 else 880
        c.layer([group([ellipse(x, y, 22 if k % 2 else 16), fill(ORANGE if k % 2 else INK, 55)])],
                p=sway((k % 3 + 1) * 8 * (-1 if k % 2 else 1), axis='y'))
    c.layer([group([ellipse(540, 540, 560), fill(ORANGE, anim([(0, 14, SOFT), (120, 34, SOFT), (240, 14)]))])],
            p=(540, 540), a=(540, 540), s=anim([(0, s3(92), SOFT), (120, s3(108), SOFT), (240, s3(92))]))
    shield = path([[540, 250], [710, 310], [710, 540], [540, 830], [370, 540], [370, 310]], True,
                  ins=[[0, 0], [0, 0], [0, 0], [110, -70], [0, 140], [0, 0]],
                  outs=[[0, 0], [0, 0], [0, 140], [-110, -70], [0, 0], [0, 0]])
    check = path([[452, 548], [520, 616], [636, 482]])
    c.layer([group([check, stroke(ORANGE, 38)]), group([shield, fill(WHITE), stroke(INK, 30)])],
            p=sway(-10, axis='y'))
    return c


ALL = [splash_logo, searching_loader, like_sent, its_a_match, success_tick, otp_verified,
       location_permission, empty_matches, empty_chats, empty_listings, pull_refresh,
       onboard_flat, onboard_flatmate, onboard_safe]


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for build in ALL:
        comp = build()
        with open(os.path.join(OUT, comp.name + '.json'), 'w') as f:
            f.write(comp.json())
        print(f'{comp.name}.json  {comp.op / 60:.1f}s  {len(comp.layers)} layers')
