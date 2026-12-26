import * as THREE from 'three';
import { Builder, G, mulberry } from './builder';

export const WALLS = ['#C8643F', '#D9A13B', '#E3C08F', '#4F7DB3', '#3E9C9A', '#D9757A', '#EBDCC0', '#B9553A', '#E7B65C', '#6E9BC8', '#9FBF7A', '#F0D7A8'];
const SHUTTERS = ['#2F7D5B', '#2D5C8A', '#B23A2A', '#E2A32E', '#7A3B6E', '#1F6F78'];
const WOOD = '#6B3E22';
const WOOD_D = '#4A2A17';
const ROOFS = ['#3C7A66', '#B4532F', '#8A4A2A', '#2F6E8C'];
const GLOW = ['#FFC46B', '#FFB04A', '#FFD38A', '#FF9F45'];

export const HAVELI_Z = -61; // facade plane of the hero haveli
export const FLOOR_Y = 4.8; // first-floor level (balcony / interior floor)
export const OPEN = { x: 1.25, y0: FLOOR_Y, y1: 7.9 };

type Opts = { detail: number };

function archWindow(b: Builder, glow: Builder, lit: boolean, x: number, y: number, w: number, h: number, z = 0.02) {
  const col = lit ? GLOW[Math.floor(b.rng() * GLOW.length)] : '#2A1A12';
  const target = lit ? glow : b;
  target.box(col, x, y + h / 2, z, w, h, 0.06);
  target.add(G.archZ, col, x, y + h, z, w, w * 0.9, 0.06);
  // frame
  b.box(WOOD_D, x, y - 0.05, z + 0.04, w + 0.16, 0.1, 0.1);
}

function jharokha(b: Builder, glow: Builder, x0: number, y0: number, jw: number, roof: string, lit: boolean) {
  const d = 0.95;
  b.box(WOOD, x0, y0, d / 2, jw + 0.25, 0.18, d); // slab
  // brackets (stepped corbels)
  for (const bx of [-jw / 2 + 0.15, 0, jw / 2 - 0.15]) {
    b.box(WOOD_D, x0 + bx, y0 - 0.22, 0.35, 0.16, 0.26, 0.7);
    b.box(WOOD_D, x0 + bx, y0 - 0.48, 0.2, 0.14, 0.26, 0.4);
  }
  // carved railing
  b.box(WOOD, x0, y0 + 0.42, d - 0.04, jw, 0.66, 0.08);
  b.box('#D9A441', x0, y0 + 0.42, d + 0.005, jw - 0.25, 0.22, 0.02);
  const n = Math.max(3, Math.round(jw / 0.32));
  for (let i = 0; i < n; i++) b.box('#3a2012', x0 - jw / 2 + 0.2 + (i * (jw - 0.4)) / (n - 1), y0 + 0.62, d + 0.01, 0.05, 0.18, 0.02);
  // side rails
  b.box(WOOD, x0 - jw / 2, y0 + 0.42, d / 2, 0.08, 0.66, d);
  b.box(WOOD, x0 + jw / 2, y0 + 0.42, d / 2, 0.08, 0.66, d);
  // pillars
  for (const px of [-jw / 2 + 0.06, jw / 2 - 0.06]) {
    b.box(WOOD_D, x0 + px, y0 + 1.35, d - 0.07, 0.1, 1.2, 0.1);
  }
  if (jw > 1.6) b.box(WOOD_D, x0, y0 + 1.35, d - 0.07, 0.08, 1.2, 0.08);
  // cusped arches between pillars (approx with arch tops)
  b.add(G.archZ, WOOD, x0 - jw / 4, y0 + 1.75, d - 0.07, jw / 2 - 0.1, 0.32, 0.06);
  b.add(G.archZ, WOOD, x0 + jw / 4, y0 + 1.75, d - 0.07, jw / 2 - 0.1, 0.32, 0.06);
  // canopy + curved bangaldar roof
  b.box(WOOD_D, x0, y0 + 2.02, d / 2 + 0.05, jw + 0.45, 0.1, d + 0.25);
  b.add(G.archX, roof, x0, y0 + 2.07, d / 2 + 0.05, jw + 0.4, 0.5, d + 0.2);
  b.add(G.cone, '#D4A54A', x0, y0 + 2.42, d / 2 + 0.05, 0.08, 0.22, 0.08);
  // window behind
  archWindow(b, glow, lit, x0 - jw / 4, y0 + 0.3, Math.min(0.55, jw / 3), 1.0);
  archWindow(b, glow, lit, x0 + jw / 4, y0 + 0.3, Math.min(0.55, jw / 3), 1.0);
}

/** A pol house. Local frame: facade on z=0 facing +z, centred on x=0. */
export function polHouse(b: Builder, glow: Builder, w: number, floors: number, depth: number, wall: string, o: Opts) {
  const r = b.rng;
  const FH = 3;
  const H = floors * FH + 0.4;
  b.box(wall, 0, H / 2, -depth / 2, w, H, depth);
  b.box('#7a4a32', 0, 0.25, 0.06, w + 0.06, 0.5, 0.14); // plinth (otla)
  const shutter = SHUTTERS[Math.floor(r() * SHUTTERS.length)];
  const roof = ROOFS[Math.floor(r() * ROOFS.length)];
  // ground floor: arched door + window with shutters
  const dx = (r() - 0.5) * (w - 2.2);
  b.box('#2a1a12', dx, 1.05, 0.02, 1.15, 2.1, 0.06);
  b.add(G.archZ, '#2a1a12', dx, 2.1, 0.02, 1.15, 0.9, 0.06);
  b.box(WOOD, dx - 0.3, 1.05, 0.06, 0.52, 2.0, 0.05);
  b.box(WOOD, dx + 0.3, 1.05, 0.06, 0.52, 2.0, 0.05);
  b.box('#E8D3A8', dx, 2.75, 0.04, 1.6, 0.12, 0.08);
  if (o.detail > 1) {
    // toran on the door
    for (let i = 0; i < 7; i++) {
      const tx = dx - 0.6 + i * 0.2;
      b.add(G.ball, i % 2 ? '#FFB020' : '#FF7A1A', tx, 2.55, 0.1, 0.12, 0.12, 0.12);
      b.add(G.tri, '#3f7d2a', tx + 0.1, 2.45, 0.1, 0.1, 0.22, 0.03, Math.PI);
    }
  }
  const wx = dx > 0 ? dx - 1.7 : dx + 1.7;
  if (Math.abs(wx) < w / 2 - 0.5) {
    archWindow(b, glow, r() > 0.5, wx, 0.9, 0.7, 1.0);
    b.box(shutter, wx - 0.55, 1.4, 0.15, 0.38, 1.0, 0.05, 0, 0.7);
    b.box(shutter, wx + 0.55, 1.4, 0.15, 0.38, 1.0, 0.05, 0, -0.7);
  }
  // upper floors
  for (let f = 1; f < floors; f++) {
    const y = f * FH;
    b.box(f % 2 ? WOOD : '#E9D7B4', 0, y - 0.05, 0.12, w + 0.2, 0.16, 0.3); // cornice band
    if (r() < 0.62) {
      const jw = Math.min(w - 1.0, 1.4 + r() * 1.2);
      jharokha(b, glow, (r() - 0.5) * (w - jw - 0.8), y + 0.25, jw, roof, r() > 0.35);
    } else {
      const nW = Math.max(1, Math.floor((w - 0.6) / 1.6));
      for (let i = 0; i < nW; i++) {
        const x = -((nW - 1) * 1.6) / 2 + i * 1.6;
        archWindow(b, glow, r() > 0.45, x, y + 0.6, 0.62, 1.1);
        b.box(shutter, x - 0.5, y + 1.15, 0.15, 0.34, 1.1, 0.05, 0, 0.8);
        b.box(shutter, x + 0.5, y + 1.15, 0.15, 0.34, 1.1, 0.05, 0, -0.8);
        b.box(WOOD_D, x, y + 0.5, 0.25, 0.9, 0.08, 0.5);
      }
    }
  }
  // roof parapet + rooftop clutter
  b.box('#E9D7B4', 0, H + 0.25, 0.0, w + 0.1, 0.5, 0.18);
  b.box('#E9D7B4', -w / 2, H + 0.25, -depth / 2, 0.18, 0.5, depth);
  b.box('#E9D7B4', w / 2, H + 0.25, -depth / 2, 0.18, 0.5, depth);
  if (r() < 0.35) {
    // small chhatri
    const cx = (r() - 0.5) * (w - 1.6), cz = -1.2;
    for (const px of [-0.45, 0.45]) for (const pz of [-0.45, 0.45]) b.box('#E3C08F', cx + px, H + 0.75, cz + pz, 0.12, 1.1, 0.12);
    b.box('#E3C08F', cx, H + 1.35, cz, 1.2, 0.12, 1.2);
    b.add(G.dome, roof, cx, H + 1.4, cz, 1.05, 0.9, 1.05);
    b.add(G.cone, '#D4A54A', cx, H + 1.95, cz, 0.1, 0.3, 0.1);
  } else if (r() < 0.7) {
    // black water tank, very Indian rooftop
    b.add(G.cyl, '#1d1d1f', (r() - 0.5) * (w - 1.5), H + 0.6, -depth * 0.5, 1.0, 1.2, 1.0);
  }
}

export function neem(b: Builder, x: number, z: number, s: number, ground = 0) {
  const r = b.rng;
  b.add(G.cyl, '#5a3b26', x, ground + 1.6 * s, z, 0.32 * s, 3.2 * s, 0.32 * s);
  b.add(G.cyl, '#5a3b26', x + 0.5 * s, ground + 3.0 * s, z, 0.16 * s, 1.6 * s, 0.16 * s, 0, 0, -0.6);
  const greens = ['#3F6B34', '#4E7D3A', '#5E8C3F', '#355F2E'];
  for (let i = 0; i < 7; i++) {
    const a = (i / 7) * Math.PI * 2;
    const rr = (0.9 + r() * 0.9) * s;
    b.add(G.sphere, greens[i % 4], x + Math.cos(a) * rr, ground + (3.6 + r() * 1.4) * s, z + Math.sin(a) * rr,
      (1.6 + r()) * s, (1.2 + r() * 0.6) * s, (1.6 + r()) * s);
  }
  b.add(G.sphere, greens[1], x, ground + 4.9 * s, z, 2.4 * s, 1.6 * s, 2.4 * s);
}

/** Bunting strung across the street (very common in pols during festivals). */
export function bunting(b: Builder, z: number, y: number, span: number) {
  const cols = ['#E43C1B', '#FFD20A', '#2F7D5B', '#F47B0B', '#2D5C8A', '#D9757A'];
  const n = 16;
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const x = -span / 2 + t * span;
    const sag = Math.sin(t * Math.PI) * 0.9;
    b.add(G.tri, cols[i % cols.length], x, y - sag - 0.22, z, 0.32, 0.42, 0.04, Math.PI);
  }
  // rope
  for (let i = 0; i < n; i++) {
    const t0 = (i + 0.5) / n;
    const x = -span / 2 + t0 * span;
    b.box('#3a2a20', x, y - Math.sin(t0 * Math.PI) * 0.9, z, span / n + 0.02, 0.03, 0.03);
  }
}

/** The hero haveli at the end of the pol. Facade plane z = HAVELI_Z, faces +z, with an opening for the camera. */
export function haveli(b: Builder, glow: Builder) {
  const z = HAVELI_Z;
  const W = 18, H = 13.2, T = 0.6;
  const stone = '#D9B98A', stone2 = '#C9A06A', band = '#8A4A2A';
  const zc = z - T / 2;
  // facade pieces around the opening
  b.box(stone, -(W / 2 + OPEN.x) / 2, H / 2, zc, W / 2 - OPEN.x, H, T);
  b.box(stone, (W / 2 + OPEN.x) / 2, H / 2, zc, W / 2 - OPEN.x, H, T);
  b.box(stone, 0, OPEN.y0 / 2, zc, OPEN.x * 2, OPEN.y0, T);
  b.box(stone, 0, (OPEN.y1 + H) / 2, zc, OPEN.x * 2, H - OPEN.y1, T);
  // side + back walls and roof (so it reads as a building from the street)
  b.box(stone2, -W / 2 + 0.3, H / 2, z - 8, 0.6, H, 16);
  b.box(stone2, W / 2 - 0.3, H / 2, z - 8, 0.6, H, 16);
  b.box(stone2, 0, H / 2, z - 16, W, H, 0.6);
  b.box(stone2, 0, H, z - 8, W, 0.4, 16);
  // plinth and carved bands
  b.box(band, 0, 0.35, z + 0.1, W + 0.3, 0.7, 0.3);
  for (const y of [FLOOR_Y - 0.3, 9.25, H - 0.1]) {
    b.box(band, 0, y, z + 0.12, W + 0.4, 0.22, 0.4);
    b.box('#E9D7B4', 0, y + 0.18, z + 0.08, W + 0.2, 0.1, 0.3);
  }
  // pilasters
  for (const px of [-8.6, -4.6, 4.6, 8.6]) b.box(stone2, px, H / 2, z + 0.12, 0.5, H, 0.25);
  // grand ground-floor gate with toran
  b.box('#2a1a12', 0, 1.6, z + 0.02, 2.4, 3.2, 0.06);
  b.add(G.archZ, '#2a1a12', 0, 3.2, z + 0.02, 2.4, 1.6, 0.06);
  b.box(WOOD, -0.6, 1.6, z + 0.07, 1.1, 3.1, 0.06);
  b.box(WOOD, 0.6, 1.6, z + 0.07, 1.1, 3.1, 0.06);
  for (let i = 0; i < 6; i++) for (let j = 0; j < 2; j++) b.add(G.ball, '#D4A54A', (j ? 0.6 : -0.6) + (i % 2 ? 0.25 : -0.25), 0.6 + Math.floor(i / 2) * 0.9, z + 0.11, 0.08, 0.08, 0.05);
  for (let i = 0; i < 13; i++) {
    const tx = -1.3 + i * 0.216;
    for (let k = 0; k < 2 + (i % 3 === 1 ? 1 : 0); k++) b.add(G.ball, k % 2 ? '#FFB020' : '#FF6A10', tx, 4.15 - k * 0.17, z + 0.18, 0.15, 0.15, 0.15);
    b.add(G.tri, '#3f7d2a', tx + 0.1, 3.95, z + 0.2, 0.12, 0.3, 0.03, Math.PI);
  }
  // side windows ground floor
  for (const sx of [-6.6, -2.6, 2.6, 6.6]) {
    archWindow(b, glow, true, sx, 1.3, 0.9, 1.4, z + 0.03);
    b.box('#2F7D5B', sx - 0.7, 2.0, z + 0.2, 0.45, 1.4, 0.05, 0, 0.6);
    b.box('#2F7D5B', sx + 0.7, 2.0, z + 0.2, 0.45, 1.4, 0.05, 0, -0.6);
  }
  // first floor: side jharokhas
  const lz = new THREE.Matrix4().makeTranslation(0, 0, z);
  const save = b.frame.clone();
  b.frame.copy(lz);
  jharokha(b, glow, -6.6, FLOOR_Y + 0.2, 2.6, '#3C7A66', true);
  jharokha(b, glow, 6.6, FLOOR_Y + 0.2, 2.6, '#3C7A66', true);
  // second floor: three jharokhas
  for (const x of [-5.2, 0, 5.2]) jharokha(b, glow, x, 9.7, 2.2, '#B4532F', true);
  b.frame.copy(save);
  // hero balcony (walk-through) in front of the opening
  const bz = z;
  b.box(WOOD, 0, FLOOR_Y - 0.09, bz + 0.85, 4.6, 0.18, 1.7);
  for (const bx of [-2, -1, 0, 1, 2]) {
    b.box(WOOD_D, bx, FLOOR_Y - 0.35, bz + 0.6, 0.18, 0.32, 1.1);
    b.box(WOOD_D, bx, FLOOR_Y - 0.65, bz + 0.35, 0.16, 0.3, 0.6);
  }
  b.box(WOOD, 0, FLOOR_Y + 0.35, bz + 1.66, 4.6, 0.62, 0.08);
  b.box('#D9A441', 0, FLOOR_Y + 0.35, bz + 1.71, 4.2, 0.22, 0.02);
  for (let i = 0; i < 14; i++) b.box('#3a2012', -2.05 + i * 0.315, FLOOR_Y + 0.55, bz + 1.72, 0.05, 0.18, 0.02);
  b.box(WOOD, -2.3, FLOOR_Y + 0.35, bz + 0.85, 0.08, 0.62, 1.7);
  b.box(WOOD, 2.3, FLOOR_Y + 0.35, bz + 0.85, 0.08, 0.62, 1.7);
  for (const px of [-2.2, 2.2]) b.box(WOOD_D, px, FLOOR_Y + 1.7, bz + 1.6, 0.14, 3.4, 0.14);
  b.add(G.archZ, WOOD, -1.1, FLOOR_Y + 2.9, bz + 1.6, 2.0, 0.5, 0.08);
  b.add(G.archZ, WOOD, 1.1, FLOOR_Y + 2.9, bz + 1.6, 2.0, 0.5, 0.08);
  b.box(WOOD_D, 0, FLOOR_Y + 3.45, bz + 0.9, 5.0, 0.12, 2.0);
  b.add(G.archX, '#3C7A66', 0, FLOOR_Y + 3.5, bz + 0.9, 4.9, 0.7, 1.9);
  b.add(G.cone, '#D4A54A', 0, FLOOR_Y + 4.0, bz + 0.9, 0.1, 0.3, 0.1);
  // opening frame (carved) and a small toran over the balcony door
  b.box(WOOD_D, -OPEN.x - 0.08, (OPEN.y0 + OPEN.y1) / 2, z + 0.04, 0.16, OPEN.y1 - OPEN.y0, 0.12);
  b.box(WOOD_D, OPEN.x + 0.08, (OPEN.y0 + OPEN.y1) / 2, z + 0.04, 0.16, OPEN.y1 - OPEN.y0, 0.12);
  b.box(WOOD_D, 0, OPEN.y1 + 0.08, z + 0.04, OPEN.x * 2 + 0.32, 0.16, 0.12);
  for (let i = 0; i < 11; i++) {
    const tx = -1.05 + i * 0.21;
    b.add(G.ball, i % 2 ? '#FFB020' : '#FF6A10', tx, OPEN.y1 - 0.1, z + 0.12, 0.14, 0.14, 0.14);
    if (i % 2 === 0) b.add(G.ball, '#FF6A10', tx, OPEN.y1 - 0.26, z + 0.12, 0.13, 0.13, 0.13);
    b.add(G.tri, '#3f7d2a', tx + 0.1, OPEN.y1 - 0.3, z + 0.14, 0.1, 0.26, 0.03, Math.PI);
  }
  // roof chhatris and central dome
  for (const cx of [-7.4, 7.4]) {
    for (const px of [-0.8, 0.8]) for (const pz of [-0.8, 0.8]) b.box('#E3C08F', cx + px, H + 1.0, z - 1.5 + pz, 0.18, 1.6, 0.18);
    b.box('#E3C08F', cx, H + 1.85, z - 1.5, 2.0, 0.16, 2.0);
    b.add(G.dome, '#B4532F', cx, H + 1.92, z - 1.5, 1.8, 1.5, 1.8);
    b.add(G.cone, '#D4A54A', cx, H + 2.85, z - 1.5, 0.14, 0.45, 0.14);
  }
  b.box('#E9D7B4', 0, H + 0.45, z + 0.05, W, 0.7, 0.25);
  for (let i = 0; i < 18; i++) b.add(G.cone4, '#E9D7B4', -8.5 + i, H + 0.95, z + 0.05, 0.4, 0.35, 0.2, 0, Math.PI / 4);
}

export function buildCity(detail: number) {
  const b = new Builder();
  const glow = new Builder();
  const far = new Builder();
  const rng = mulberry(7);
  b.rng = rng; glow.rng = rng;
  glow.frame = b.frame; // glow windows share the house transform
  b.jitter = 0.06;
  const o = { detail };
  // street + ground
  b.box('#B9946C', 0, -0.05, -20, 8.2, 0.1, 120);
  b.box('#8f6a48', 0, 0.004, -20, 0.5, 0.01, 120); // central gutter
  b.box('#8C5E3C', 0, -0.2, -40, 600, 0.2, 600);
  for (let z = 30; z > -60; z -= 2.6) for (const sx of [-2.4, 2.4]) b.box(rng() > 0.5 ? '#C4A078' : '#AD8862', sx + (rng() - 0.5) * 0.6, 0.006, z, 2.6 + rng(), 0.01, 2.2);
  // two sides of the pol
  for (const side of [-1, 1]) {
    let z = 34;
    while (z > -58) {
      const w = 4.2 + rng() * 2.6;
      const floors = 2 + Math.floor(rng() * 3);
      const wall = WALLS[Math.floor(rng() * WALLS.length)];
      const cz = z - w / 2;
      b.frame.makeRotationY(side < 0 ? Math.PI / 2 : -Math.PI / 2).setPosition(side * 4.1, 0, cz);
      polHouse(b, glow, w, floors, 7, wall, o);
      z -= w;
    }
    // background rows (roofscape)
    const rows = detail > 1 ? [12, 20, 28, 38] : [12, 22];
    for (const rx of rows) {
      let z2 = 60;
      while (z2 > -90) {
        const w = 5 + rng() * 4;
        const floors = 2 + Math.floor(rng() * 3);
        const wall = WALLS[Math.floor(rng() * WALLS.length)];
        b.frame.makeRotationY(side < 0 ? Math.PI / 2 : -Math.PI / 2).setPosition(side * rx, 0, z2 - w / 2);
        polHouse(b, glow, w, floors, 7, wall, { detail: 1 });
        z2 -= w + rng() * 1.5;
      }
    }
  }
  // behind the haveli
  for (let x = -40; x < 40; x += 7) {
    b.frame.makeRotationY(0).setPosition(x + rng() * 2, 0, -80 - rng() * 8);
    polHouse(b, glow, 6, 3 + Math.floor(rng() * 2), 7, WALLS[Math.floor(rng() * WALLS.length)], { detail: 1 });
  }
  b.frame.identity();
  haveli(b, glow);
  // neem trees
  neem(b, -6, -56.5, 1.05);
  neem(b, 6.2, -57, 0.95);
  neem(b, -7.5, 40, 1.3);
  neem(b, 8, 46, 1.2);
  for (let i = 0; i < 14; i++) neem(b, (rng() - 0.5) * 120, -10 - rng() * 120, 1 + rng() * 0.8, 6 + rng() * 4);
  // bunting across the pol
  for (const z of [18, 4, -12, -28, -44]) bunting(b, z, 6.8 + rng() * 1.5, 8.2);
  // distant skyline silhouettes (Ahmedabad: minarets, temple shikharas, a few towers)
  far.rng = rng;
  const sil = (c: string) => c;
  const farZ = -300;
  for (let i = 0; i < 40; i++) {
    const x = -340 + i * 17 + rng() * 8;
    const h = 6 + rng() * 14;
    far.box(sil('#6A3550'), x, h / 2, farZ - rng() * 30, 12 + rng() * 10, h, 8);
  }
  const minaret = (x: number, z: number, h: number) => {
    far.add(G.cyl, '#4A2540', x, h / 2, z, 2.4, h, 2.4);
    for (let k = 1; k < 4; k++) far.add(G.cyl, '#4A2540', x, (h * k) / 4, z, 4, 0.8, 4);
    far.add(G.cone, '#4A2540', x, h + 2.2, z, 2.6, 4.4, 2.6);
  };
  minaret(-92, -290, 46); minaret(-74, -290, 46); // twin minarets (Jama Masjid style)
  far.add(G.dome, '#4A2540', -83, 16, -295, 16, 13, 16);
  far.box('#4A2540', -83, 8, -295, 26, 16, 12);
  const shikhara = (x: number, z: number, s: number) => {
    far.box('#4A2540', x, 6 * s, z, 16 * s, 12 * s, 12 * s);
    for (let k = 0; k < 4; k++) far.add(G.cone4, '#4A2540', x, (12 + k * 7) * s, z, (14 - k * 3) * s, 16 * s, (14 - k * 3) * s, 0, Math.PI / 4);
    far.box('#4A2540', x, 44 * s, z, 0.6 * s, 6 * s, 0.6 * s);
    far.box('#E43C1B', x + 1.5 * s, 46 * s, z, 3 * s, 1.6 * s, 0.2);
  };
  shikhara(70, -285, 1.1);
  shikhara(-170, -300, 0.8);
  shikhara(150, -310, 0.7);
  for (const [x, h] of [[200, 48], [222, 36], [246, 58], [-240, 40], [-262, 52], [-14, 30]] as const) {
    far.box('#5E3150', x, h / 2, -320, 14, h, 14);
  }
  return { solid: b.build(), glow: glow.build(), far: far.build() };
}
