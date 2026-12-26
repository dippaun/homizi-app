'use client';
import { Canvas } from '@react-three/fiber';
import * as THREE from 'three';
import World from './World';

export default function Scene({ low }: { low: boolean }) {
  return (
    <Canvas
      dpr={low ? [1, 1.25] : [1, 1.75]}
      gl={{ antialias: !low, powerPreference: 'high-performance', preserveDrawingBuffer: true, toneMapping: THREE.ACESFilmicToneMapping }}
      camera={{ fov: typeof window !== 'undefined' && innerWidth < innerHeight ? 64 : 52, near: 0.1, far: 1400, position: [0, 36, 78] }}
      onCreated={({ gl }) => {
        gl.toneMappingExposure = 1.05;
        // if the GPU drops the context, hide the canvas so the pre-rendered stills show through
        gl.domElement.addEventListener('webglcontextlost', () => { gl.domElement.style.opacity = '0'; });
      }}
    >
      <World low={low} />
    </Canvas>
  );
}
