import * as THREE from 'three';
import { Builder, G } from './builder';
import { FLOOR_Y, HAVELI_Z } from './city';

export const ROOM = { x: 6.6, z0: HAVELI_Z - 0.6, z1: HAVELI_Z - 15.4, y0: FLOOR_Y, y1: FLOOR_Y + 4.3 };

export function buildInterior() {
  const b = new Builder();
  const glow = new Builder();
  const { x, z0, z1, y0, y1 } = ROOM;
  const zc = (z0 + z1) / 2, D = z0 - z1, Hh = y1 - y0;
  const plaster = '#EAD2A6', dado = '#B4532F', wood = '#6B3E22', woodD = '#4A2A17';
  // floor (kota stone feel), ceiling, walls
  b.box('#C99B6B', 0, y0 - 0.05, zc, x * 2, 0.1, D);
  b.box('#5a3420', 0, y1 + 0.05, zc, x * 2, 0.1, D);
  for (let zz = z0 - 1; zz > z1; zz -= 1.8) b.box(woodD, 0, y1 - 0.12, zz, x * 2, 0.22, 0.28); // ceiling beams
  b.box(plaster, -x - 0.05, (y0 + y1) / 2, zc, 0.1, Hh, D);
  b.box(plaster, x + 0.05, (y0 + y1) / 2, zc, 0.1, Hh, D);
  b.box(plaster, 0, (y0 + y1) / 2, z1 - 0.05, x * 2, Hh, 0.1);
  // inner face of facade wall around the opening
  b.box(plaster, -(x + 1.25) / 2, (y0 + y1) / 2, z0 + 0.05, x - 1.25, Hh, 0.1);
  b.box(plaster, (x + 1.25) / 2, (y0 + y1) / 2, z0 + 0.05, x - 1.25, Hh, 0.1);
  // terracotta dado band + border
  b.box(dado, -x + 0.01, y0 + 0.6, zc, 0.04, 1.2, D);
  b.box(dado, x - 0.01, y0 + 0.6, zc, 0.04, 1.2, D);
  b.box(dado, 0, y0 + 0.6, z1 + 0.01, x * 2, 1.2, 0.04);
  for (const s of [-1, 1]) b.box('#D9A441', s * (x - 0.03), y0 + 1.22, zc, 0.03, 0.08, D);
  b.box('#D9A441', 0, y0 + 1.22, z1 + 0.03, x * 2, 0.08, 0.03);
  // back wall: carved doorway with toran
  b.box('#24140c', 0, y0 + 1.35, z1 + 0.02, 1.9, 2.7, 0.04);
  b.add(G.archZ, '#24140c', 0, y0 + 2.7, z1 + 0.02, 1.9, 1.0, 0.04);
  b.box(wood, -1.05, y0 + 1.5, z1 + 0.06, 0.2, 3.0, 0.08);
  b.box(wood, 1.05, y0 + 1.5, z1 + 0.06, 0.2, 3.0, 0.08);
  b.add(G.archZ, wood, 0, y0 + 2.95, z1 + 0.05, 2.3, 1.2, 0.04);
  for (let i = 0; i < 15; i++) {
    const tx = -1.2 + i * (2.4 / 14);
    const drop = i % 3 === 1 ? 4 : 2;
    for (let k = 0; k < drop; k++) b.add(G.ball, k % 2 ? '#FFB020' : '#FF6A10', tx, y0 + 3.15 - k * 0.15, z1 + 0.14, 0.14, 0.14, 0.14);
    b.add(G.tri, '#3f7d2a', tx + 0.08, y0 + 3.0, z1 + 0.16, 0.11, 0.3, 0.03, Math.PI);
  }
  // niches with brass pots on the back wall
  for (const nx of [-3.6, 3.6]) {
    b.box('#5a3420', nx, y0 + 2.2, z1 + 0.04, 1.3, 1.4, 0.05);
    b.add(G.archZ, '#5a3420', nx, y0 + 2.9, z1 + 0.04, 1.3, 0.6, 0.05);
    b.add(G.sphere, '#C9922E', nx - 0.3, y0 + 1.75, z1 + 0.25, 0.4, 0.42, 0.4);
    b.add(G.cyl, '#C9922E', nx - 0.3, y0 + 2.02, z1 + 0.25, 0.16, 0.14, 0.16);
    b.add(G.sphere, '#B8832A', nx + 0.25, y0 + 1.7, z1 + 0.25, 0.3, 0.3, 0.3);
  }
  // pichwai-style painting panel (left of door) - colours only
  b.box('#8a1f12', -2.1, y0 + 2.3, z1 + 0.03, 0.05, 0.05, 0.05);
  // gaddi seating along the right wall with bolsters
  b.box('#8B1E1E', x - 0.6, y0 + 0.2, zc - 1, 1.2, 0.4, 7);
  b.box('#E7B65C', x - 0.6, y0 + 0.42, zc - 1, 1.15, 0.06, 6.9);
  for (let i = 0; i < 4; i++) b.add(G.cyl, i % 2 ? '#E2A32E' : '#B23A2A', x - 0.3, y0 + 0.65, zc - 3.6 + i * 1.75, 0.4, 1.4, 0.4, Math.PI / 2, 0, 0);
  for (let i = 0; i < 5; i++) b.box(['#2D5C8A', '#E43C1B', '#2F7D5B', '#E2A32E', '#7A3B6E'][i], x - 0.15, y0 + 0.9, zc - 4 + i * 1.5, 0.2, 0.7, 0.8);
  // low wooden bajot table with brass thali and diya
  b.box(wood, x - 2.2, y0 + 0.35, zc - 1, 1.0, 0.08, 1.4);
  for (const a of [-0.4, 0.4]) for (const c of [-0.6, 0.6]) b.box(woodD, x - 2.2 + a, y0 + 0.16, zc - 1 + c, 0.08, 0.32, 0.08);
  b.add(G.cyl, '#D4A54A', x - 2.2, y0 + 0.41, zc - 1, 0.7, 0.03, 0.7);
  // left wall: jali window (frame), wooden chest, brass lamp stand
  b.box(woodD, -x + 0.06, y0 + 2.25, zc + 0.8, 0.1, 2.5, 2.6);
  b.box('#7a4a2a', -x + 0.5, y0 + 0.45, zc - 3.2, 0.9, 0.9, 1.8);
  b.box('#D4A54A', -x + 0.96, y0 + 0.5, zc - 3.2, 0.02, 0.15, 1.6);
  b.add(G.cyl, '#C9922E', -x + 1.2, y0 + 0.9, zc - 5.2, 0.12, 1.8, 0.12);
  b.add(G.cyl, '#C9922E', -x + 1.2, y0 + 0.05, zc - 5.2, 0.6, 0.1, 0.6);
  b.add(G.cyl, '#C9922E', -x + 1.2, y0 + 1.82, zc - 5.2, 0.5, 0.08, 0.5);
  glow.add(G.cone, '#FFC46B', -x + 1.2, y0 + 1.95, zc - 5.2, 0.08, 0.18, 0.08);
  // diyas around the rangoli
  const rz = HAVELI_Z - 4.6;
  const diyas: [number, number][] = [];
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2;
    const dx = Math.cos(a) * 1.75, dz = rz + Math.sin(a) * 1.75;
    b.add(G.cone, '#B8832A', dx, y0 + 0.05, dz, 0.22, 0.1, 0.22, Math.PI);
    glow.add(G.cone, '#FFD27A', dx, y0 + 0.17, dz, 0.06, 0.16, 0.06);
    diyas.push([dx, dz]);
  }
  // hanging brass lanterns
  for (const lx of [-3.6, 3.6]) {
    b.add(G.cyl, '#3a2a20', lx, y1 - 0.6, HAVELI_Z - 7, 0.02, 1.2, 0.02);
    b.add(G.cone, '#C9922E', lx, y1 - 1.35, HAVELI_Z - 7, 0.5, 0.35, 0.5);
    glow.add(G.cyl, '#FFC46B', lx, y1 - 1.65, HAVELI_Z - 7, 0.32, 0.4, 0.32);
    b.add(G.cone, '#C9922E', lx, y1 - 1.95, HAVELI_Z - 7, 0.4, 0.25, 0.4, Math.PI);
  }
  return { solid: b.build(), glow: glow.build(), rangoliZ: rz, diyas };
}

export function buildJhula() {
  const b = new Builder();
  const wood = '#7A4524', woodD = '#4A2A17', brass = '#C9922E';
  const { y0, y1 } = ROOM;
  const seatY = y0 + 0.75 - y1; // relative to pivot at ceiling
  const W = 2.6, Dp = 0.95;
  b.box(wood, 0, seatY, 0, W, 0.12, Dp);
  b.box(woodD, 0, seatY - 0.09, 0, W - 0.1, 0.06, Dp - 0.1);
  // carved back rest + arm rests
  b.box(wood, 0, seatY + 0.42, -Dp / 2 + 0.05, W, 0.7, 0.07);
  b.box('#D9A441', 0, seatY + 0.42, -Dp / 2 + 0.1, W - 0.3, 0.26, 0.02);
  for (let i = 0; i < 9; i++) b.box(woodD, -W / 2 + 0.25 + i * ((W - 0.5) / 8), seatY + 0.62, -Dp / 2 + 0.1, 0.05, 0.18, 0.02);
  for (const s of [-1, 1]) {
    b.box(wood, s * (W / 2 - 0.05), seatY + 0.3, 0, 0.08, 0.45, Dp);
    b.add(G.sphere, brass, s * (W / 2 - 0.05), seatY + 0.6, Dp / 2 - 0.05, 0.14, 0.14, 0.14);
  }
  // cushion
  b.box('#B23A2A', 0, seatY + 0.11, 0.05, W - 0.3, 0.1, Dp - 0.25);
  b.box('#E2A32E', -0.7, seatY + 0.3, -0.25, 0.55, 0.35, 0.15);
  b.box('#2D5C8A', 0.7, seatY + 0.3, -0.25, 0.55, 0.35, 0.15);
  // brass chains to the ceiling beam
  const len = -seatY;
  for (const cx of [-W / 2 + 0.1, W / 2 - 0.1]) for (const cz of [-Dp / 2 + 0.08, Dp / 2 - 0.08]) {
    b.add(G.cyl, brass, cx, seatY + len / 2, cz, 0.04, len, 0.04);
  }
  b.box(woodD, 0, -0.05, 0, W + 0.6, 0.18, 0.3);
  return b.build();
}

export function rangoliTexture() {
  const s = 1024, c = document.createElement('canvas');
  c.width = c.height = s;
  const g = c.getContext('2d')!;
  g.translate(s / 2, s / 2);
  const ring = (r: number, n: number, rx: number, ry: number, col: string, rot = 0) => {
    g.fillStyle = col;
    for (let i = 0; i < n; i++) {
      g.save(); g.rotate((i / n) * Math.PI * 2 + rot); g.translate(0, -r);
      g.beginPath(); g.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2); g.fill(); g.restore();
    }
  };
  g.fillStyle = '#F7E9D0'; g.beginPath(); g.arc(0, 0, 500, 0, Math.PI * 2); g.fill();
  g.fillStyle = '#C2185B'; g.beginPath(); g.arc(0, 0, 480, 0, Math.PI * 2); g.fill();
  ring(440, 36, 26, 40, '#FFD20A');
  g.fillStyle = '#1F6F78'; g.beginPath(); g.arc(0, 0, 400, 0, Math.PI * 2); g.fill();
  ring(330, 16, 55, 95, '#F47B0B');
  ring(330, 16, 30, 60, '#FFD20A');
  ring(330, 16, 10, 20, '#C2185B', Math.PI / 16);
  g.fillStyle = '#F7E9D0'; g.beginPath(); g.arc(0, 0, 225, 0, Math.PI * 2); g.fill();
  ring(170, 12, 40, 70, '#2F7D5B');
  ring(170, 12, 18, 36, '#9FD36A');
  g.fillStyle = '#E43C1B'; g.beginPath(); g.arc(0, 0, 95, 0, Math.PI * 2); g.fill();
  ring(60, 8, 18, 30, '#FFD20A');
  g.fillStyle = '#F7E9D0'; g.beginPath(); g.arc(0, 0, 22, 0, Math.PI * 2); g.fill();
  ring(400 + 40, 72, 5, 5, '#ffffff', Math.PI / 72);
  ring(240, 48, 5, 5, '#ffffff');
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 4;
  return t;
}

/** Sidi-Saiyyed-inspired geometric jali (stone lattice) with transparent holes. */
export function jaliTexture() {
  const s = 512, c = document.createElement('canvas');
  c.width = c.height = s;
  const g = c.getContext('2d')!;
  g.fillStyle = '#D9B98A'; g.fillRect(0, 0, s, s);
  g.globalCompositeOperation = 'destination-out';
  const n = 8, cell = s / n;
  for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
    const cx = i * cell + cell / 2, cy = j * cell + cell / 2;
    g.beginPath();
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * Math.PI * 2 + Math.PI / 8;
      const r = k % 2 ? cell * 0.42 : cell * 0.2;
      g.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
    }
    g.closePath(); g.fill();
    g.beginPath(); g.arc(i * cell, j * cell, cell * 0.12, 0, Math.PI * 2); g.fill();
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
