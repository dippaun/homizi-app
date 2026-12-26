'use client';
import * as THREE from 'three';
import { useMemo, useRef } from 'react';
import { useFrame, useThree } from '@react-three/fiber';
import { buildCity, HAVELI_Z, FLOOR_Y, OPEN } from './city';
import { buildInterior, buildJhula, rangoliTexture, jaliTexture, ROOM } from './interior';
import { journey } from '@/lib/store';

const SUN = new THREE.Vector3(-0.42, 0.07, -1).normalize();
const FOG_OUT = new THREE.Color('#E99A6B');
const FOG_IN = new THREE.Color('#3a2416');

function Sky() {
  const mat = useMemo(() => new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, fog: false, toneMapped: false,
    uniforms: { sunDir: { value: SUN } },
    vertexShader: `varying vec3 vDir; void main(){ vDir = normalize(position); vec4 p = modelViewMatrix*vec4(position,1.); gl_Position = projectionMatrix*p; gl_Position.z = gl_Position.w; }`,
    fragmentShader: `uniform vec3 sunDir; varying vec3 vDir;
      void main(){ vec3 d = normalize(vDir); float h = d.y;
        vec3 hor = vec3(1.0,0.70,0.42); vec3 low = vec3(0.98,0.47,0.26); vec3 mid = vec3(0.74,0.32,0.40); vec3 top = vec3(0.19,0.14,0.30);
        vec3 col = mix(hor, low, smoothstep(0.0,0.07,h)); col = mix(col, mid, smoothstep(0.07,0.28,h)); col = mix(col, top, smoothstep(0.28,0.85,h));
        col = mix(col, vec3(0.55,0.30,0.22), smoothstep(0.0,-0.15,h));
        float s = max(dot(d, sunDir), 0.0);
        col += vec3(1.0,0.55,0.25) * pow(s, 6.0) * 0.55 + vec3(1.0,0.8,0.5) * pow(s, 60.0) * 0.6;
        col = mix(col, vec3(1.0,0.93,0.75), smoothstep(0.9982, 0.9987, s));
        gl_FragColor = vec4(col, 1.0); }`,
  }), []);
  return <mesh material={mat} frustumCulled={false}><sphereGeometry args={[500, 32, 16]} /></mesh>;
}

function Kites({ count }: { count: number }) {
  const group = useRef<THREE.Group>(null);
  const kites = useMemo(() => {
    const cols = ['#E43C1B', '#FFD20A', '#2D5C8A', '#2F7D5B', '#F47B0B', '#C2185B', '#7A3B6E', '#ffffff'];
    const shape = new THREE.Shape();
    shape.moveTo(0, 0.75); shape.lineTo(0.55, 0.05); shape.lineTo(0, -0.55); shape.lineTo(-0.55, 0.05); shape.closePath();
    const geo = new THREE.ShapeGeometry(shape);
    const tail = new THREE.ShapeGeometry(new THREE.Shape([new THREE.Vector2(0, -0.5), new THREE.Vector2(0.18, -0.85), new THREE.Vector2(-0.18, -0.85)]));
    const rng = (() => { let s = 3; return () => (s = (s * 16807) % 2147483647) / 2147483647; })();
    return Array.from({ length: count }, (_, i) => ({
      geo, tail,
      col: cols[i % cols.length], col2: cols[(i + 3) % cols.length],
      pos: new THREE.Vector3((rng() - 0.5) * 120, 22 + rng() * 38, 30 - rng() * 150),
      s: 1.6 + rng() * 1.6, ph: rng() * 10,
    }));
  }, [count]);
  useFrame(({ clock }) => {
    const t = clock.elapsedTime;
    group.current?.children.forEach((k, i) => {
      const d = kites[i];
      k.position.set(d.pos.x + Math.sin(t * 0.3 + d.ph) * 1.5, d.pos.y + Math.sin(t * 0.7 + d.ph) * 0.8, d.pos.z);
      k.rotation.z = Math.sin(t * 0.9 + d.ph) * 0.25;
      k.rotation.y = Math.sin(t * 0.4 + d.ph) * 0.4;
    });
  });
  return (
    <group ref={group}>
      {kites.map((k, i) => (
        <group key={i} scale={k.s}>
          <mesh geometry={k.geo}><meshBasicMaterial color={k.col} side={THREE.DoubleSide} fog /></mesh>
          <mesh geometry={k.tail} position={[0, 0, 0.01]}><meshBasicMaterial color={k.col2} side={THREE.DoubleSide} /></mesh>
          <mesh position={[0, 0.1, 0.02]}><boxGeometry args={[1.0, 0.02, 0.01]} /><meshBasicMaterial color="#3a2a20" /></mesh>
        </group>
      ))}
    </group>
  );
}

function Doors() {
  const l = useRef<THREE.Group>(null), r = useRef<THREE.Group>(null);
  const h = OPEN.y1 - OPEN.y0, w = OPEN.x;
  useFrame(() => {
    const o = THREE.MathUtils.smoothstep(journey.p, 0.6, 0.74) * 1.75;
    if (l.current) l.current.rotation.y = o;
    if (r.current) r.current.rotation.y = -o;
  });
  const panel = (sign: number) => (
    <>
      <mesh position={[sign * w / 2, h / 2, 0]}><boxGeometry args={[w, h, 0.1]} /><meshStandardMaterial color="#5C3219" roughness={0.8} /></mesh>
      <mesh position={[sign * w / 2, h / 2, 0.06]}><boxGeometry args={[w * 0.7, h * 0.35, 0.02]} /><meshStandardMaterial color="#7A4524" roughness={0.7} /></mesh>
      <mesh position={[sign * w / 2, h * 0.78, 0.06]}><boxGeometry args={[w * 0.7, h * 0.25, 0.02]} /><meshStandardMaterial color="#7A4524" roughness={0.7} /></mesh>
      {[0.2, 0.5, 0.8].map((f) => (
        <mesh key={f} position={[sign * w * 0.85, h * f, 0.08]}><sphereGeometry args={[0.05, 8, 6]} /><meshStandardMaterial color="#D4A54A" metalness={0.8} roughness={0.3} /></mesh>
      ))}
    </>
  );
  return (
    <group position={[0, OPEN.y0, HAVELI_Z - 0.3]}>
      <group ref={l} position={[-w, 0, 0]}>{panel(1)}</group>
      <group ref={r} position={[w, 0, 0]}>{panel(-1)}</group>
    </group>
  );
}

function Jhula({ geo }: { geo: THREE.BufferGeometry }) {
  const g = useRef<THREE.Group>(null);
  useFrame(({ clock }) => { if (g.current) g.current.rotation.x = Math.sin(clock.elapsedTime * 0.9) * 0.07; });
  return (
    <group ref={g} position={[0, ROOM.y1, HAVELI_Z - 8.6]}>
      <mesh geometry={geo}><meshStandardMaterial vertexColors roughness={0.75} /></mesh>
    </group>
  );
}

// camera keyframes (position, look-at)
const P = [
  [0, 30, 80], [0, 26, 58], [0, 17, 30], [0, 7.5, 8], [0, 6.6, -30], [0, 6.4, -50.5], [0, 6.35, -57.5], [0, 6.3, -62.4], [0.5, 6.25, -63.6],
].map((a) => new THREE.Vector3(...(a as [number, number, number])));
const L = [
  [0, 19, -60], [0, 14, -60], [0, 9, -60], [0, 7, -60], [0, 6.6, -61], [0, 6.4, -61], [0, 6.3, -64], [0, 5.7, -70], [-0.2, 5.5, -72],
].map((a) => new THREE.Vector3(...(a as [number, number, number])));
const curveP = new THREE.CatmullRomCurve3(P, false, 'centripetal');
const curveL = new THREE.CatmullRomCurve3(L, false, 'centripetal');

function Rig({ onPhase }: { onPhase?: (p: number) => void }) {
  const { camera, scene, gl } = useThree();
  const sun = useRef<THREE.DirectionalLight>(null);
  const hemi = useRef<THREE.HemisphereLight>(null);
  const warm = useRef<THREE.Group>(null);
  const tmpP = new THREE.Vector3(), tmpL = new THREE.Vector3(), dir = new THREE.Vector3();
  useFrame((_, dt) => {
    const k = 1 - Math.exp(-dt * 4);
    journey.p += (journey.target - journey.p) * k;
    journey.drag += (journey.dragTarget - journey.drag) * k;
    const p = THREE.MathUtils.clamp(journey.p, 0, 1);
    curveP.getPoint(p, tmpP);
    curveL.getPoint(p, tmpL);
    camera.position.copy(tmpP);
    dir.subVectors(tmpL, tmpP).applyAxisAngle(new THREE.Vector3(0, 1, 0), journey.drag);
    camera.lookAt(tmpP.clone().add(dir));
    const inside = THREE.MathUtils.smoothstep(p, 0.66, 0.82);
    const fog = scene.fog as THREE.Fog;
    fog.color.copy(FOG_OUT).lerp(FOG_IN, inside);
    fog.near = THREE.MathUtils.lerp(45, 8, inside);
    fog.far = THREE.MathUtils.lerp(300, 40, inside);
    if (sun.current) sun.current.intensity = THREE.MathUtils.lerp(2.6, 0.15, inside);
    if (hemi.current) hemi.current.intensity = THREE.MathUtils.lerp(1.15, 0.35, inside);
    warm.current?.children.forEach((c) => ((c as THREE.PointLight).intensity = (c.userData.base as number) * (0.25 + inside * 0.9)));
    gl.toneMappingExposure = THREE.MathUtils.lerp(1.05, 1.25, inside);
    onPhase?.(p);
  });
  return (
    <>
      <hemisphereLight ref={hemi} args={['#FFD7A8', '#6B3A2A', 1.15]} />
      <directionalLight ref={sun} position={[SUN.x * 100, 30, SUN.z * 100]} intensity={2.6} color="#FFB37A" />
      <ambientLight intensity={0.25} color="#ffcf99" />
      <group ref={warm}>
        {[
          [0, FLOOR_Y + 0.6, HAVELI_Z - 4.6, 14, 9],
          [-3.6, ROOM.y1 - 1.7, HAVELI_Z - 7, 10, 9],
          [3.6, ROOM.y1 - 1.7, HAVELI_Z - 7, 10, 9],
          [0, FLOOR_Y + 2.5, HAVELI_Z - 13, 8, 10],
          [-ROOM.x + 1.2, FLOOR_Y + 2, HAVELI_Z - 13, 6, 6],
        ].map(([x, y, z, i, d], n) => (
          <pointLight key={n} position={[x, y, z]} intensity={i} distance={d} decay={1.6} color="#FFA94D" userData={{ base: i }} />
        ))}
      </group>
    </>
  );
}

export default function World({ low }: { low: boolean }) {
  const city = useMemo(() => buildCity(low ? 1 : 2), [low]);
  const inside = useMemo(() => buildInterior(), []);
  const jhula = useMemo(() => buildJhula(), []);
  const rangoli = useMemo(() => rangoliTexture(), []);
  const jali = useMemo(() => jaliTexture(), []);
  return (
    <>
      <fog attach="fog" args={['#E99A6B', 45, 300]} />
      <Sky />
      <Rig />
      <mesh geometry={city.solid}><meshStandardMaterial vertexColors roughness={0.92} flatShading /></mesh>
      <mesh geometry={city.glow}><meshBasicMaterial vertexColors toneMapped={false} /></mesh>
      <mesh geometry={city.far}><meshBasicMaterial vertexColors fog={false} transparent opacity={0.92} /></mesh>
      <mesh geometry={inside.solid}><meshStandardMaterial vertexColors roughness={0.85} /></mesh>
      <mesh geometry={inside.glow}><meshBasicMaterial vertexColors toneMapped={false} /></mesh>
      <Jhula geo={jhula} />
      <Doors />
      <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, FLOOR_Y + 0.012, inside.rangoliZ]}>
        <circleGeometry args={[1.5, 64]} />
        <meshStandardMaterial map={rangoli} roughness={1} />
      </mesh>
      {/* jali window on the left wall, back-lit by the sunset */}
      <group position={[-ROOM.x + 0.02, FLOOR_Y + 2.25, (ROOM.z0 + ROOM.z1) / 2 + 0.8]} rotation={[0, Math.PI / 2, 0]}>
        <mesh position={[0, 0, -0.01]}><planeGeometry args={[2.4, 2.3]} /><meshBasicMaterial color="#FFB25A" toneMapped={false} /></mesh>
        <mesh position={[0, 0, 0.01]}><planeGeometry args={[2.4, 2.3]} /><meshStandardMaterial map={jali} transparent alphaTest={0.5} roughness={1} side={THREE.DoubleSide} /></mesh>
      </group>
      <Kites count={low ? 14 : 30} />
    </>
  );
}
