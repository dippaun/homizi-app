import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

/** Collects many small coloured primitives and merges them into one vertex-coloured geometry (one draw call). */
export class Builder {
  parts: THREE.BufferGeometry[] = [];
  frame = new THREE.Matrix4();
  private m = new THREE.Matrix4();
  private q = new THREE.Quaternion();
  private e = new THREE.Euler();
  private s = new THREE.Vector3();
  private p = new THREE.Vector3();
  private c = new THREE.Color();
  jitter = 0;
  rng: () => number = Math.random;

  add(g: THREE.BufferGeometry, color: string | number, x: number, y: number, z: number,
    sx = 1, sy = 1, sz = 1, rx = 0, ry = 0, rz = 0) {
    const geo = g.index ? g.toNonIndexed() : g.clone();
    this.e.set(rx, ry, rz);
    this.q.setFromEuler(this.e);
    this.m.compose(this.p.set(x, y, z), this.q, this.s.set(sx, sy, sz));
    this.m.premultiply(this.frame);
    geo.applyMatrix4(this.m);
    this.c.set(color as THREE.ColorRepresentation);
    if (this.jitter) this.c.offsetHSL(0, 0, (this.rng() - 0.5) * this.jitter);
    const n = geo.attributes.position.count;
    const arr = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) { arr[i * 3] = this.c.r; arr[i * 3 + 1] = this.c.g; arr[i * 3 + 2] = this.c.b; }
    geo.setAttribute('color', new THREE.BufferAttribute(arr, 3));
    for (const k of Object.keys(geo.attributes)) if (!['position', 'normal', 'color'].includes(k)) geo.deleteAttribute(k);
    this.parts.push(geo);
  }
  /** box helper: centre + size */
  box(color: string, x: number, y: number, z: number, w: number, h: number, d: number, rx = 0, ry = 0, rz = 0) {
    this.add(G.box, color, x, y, z, w, h, d, rx, ry, rz);
  }
  build() {
    const g = this.parts.length ? mergeGeometries(this.parts, false)! : new THREE.BufferGeometry();
    this.parts.forEach((p) => p.dispose());
    this.parts = [];
    g.computeBoundingSphere();
    return g;
  }
}

function halfDiscZ() {
  // half cylinder, flat side down, arch in the XY plane, extruded along Z (unit size)
  const g = new THREE.CylinderGeometry(0.5, 0.5, 1, 18, 1, false, -Math.PI / 2, Math.PI);
  g.rotateX(-Math.PI / 2);
  return g;
}
function halfDiscX() {
  const g = halfDiscZ();
  g.rotateY(Math.PI / 2);
  return g;
}
export const G = {
  box: new THREE.BoxGeometry(1, 1, 1),
  archZ: halfDiscZ(),
  archX: halfDiscX(),
  dome: new THREE.SphereGeometry(0.5, 14, 8, 0, Math.PI * 2, 0, Math.PI / 2),
  sphere: new THREE.IcosahedronGeometry(0.5, 1),
  ball: new THREE.IcosahedronGeometry(0.5, 0),
  cyl: new THREE.CylinderGeometry(0.5, 0.5, 1, 10),
  cone: new THREE.ConeGeometry(0.5, 1, 10),
  cone4: new THREE.ConeGeometry(0.5, 1, 4),
  tri: new THREE.ConeGeometry(0.5, 1, 3),
};

export function mulberry(seed: number) {
  return () => {
    seed |= 0; seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
