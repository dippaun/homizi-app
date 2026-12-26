'use client';
import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import { APP_URL } from '@/lib/site';

/** Giant editorial CTA headline rendered to a texture and pushed through a liquid displacement shader on crisp white canvas. */
export default function LiquidCTA() {
  const host = useRef<HTMLDivElement>(null);
  const [gl, setGl] = useState(false);
  const [near, setNear] = useState(false);

  useEffect(() => {
    const io = new IntersectionObserver(
      ([e]) => {
        if (e.isIntersecting) {
          setNear(true);
          io.disconnect();
        }
      },
      { rootMargin: '500px' }
    );
    if (host.current) io.observe(host.current);
    return () => io.disconnect();
  }, []);

  useEffect(() => {
    if (!near || !host.current) return;
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const el = host.current;
    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
    } catch {
      return;
    }
    let disposed = false;
    let raf = 0;
    let visible = false;
    const scene = new THREE.Scene();
    const cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    const canvas = document.createElement('canvas');
    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    const uni = {
      t: { value: tex },
      mouse: { value: new THREE.Vector2(0.5, 0.5) },
      time: { value: 0 },
      hover: { value: 0 },
      aspect: { value: 1 },
    };
    const mat = new THREE.ShaderMaterial({
      transparent: true,
      uniforms: uni,
      vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }',
      fragmentShader: [
        'uniform sampler2D t; uniform vec2 mouse; uniform float time; uniform float hover; uniform float aspect; varying vec2 vUv;',
        'void main(){',
        '  vec2 uv = vUv; vec2 d = uv - mouse; d.x *= aspect; float dist = length(d);',
        '  float r = sin(dist * 34. - time * 4.5) * 0.012 * smoothstep(0.42, 0., dist) * (0.28 + hover);',
        '  uv += normalize(d + 1e-5) * r;',
        '  uv.x += sin(uv.y * 8. + time * 1.1) * 0.0025;',
        '  uv.y += cos(uv.x * 6. + time * 1.0) * 0.004;',
        '  gl_FragColor = texture2D(t, uv);',
        '}',
      ].join('\n'),
    });
    scene.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), mat));
    el.appendChild(renderer.domElement);
    renderer.domElement.style.cssText = 'width:100%;height:100%;display:block';

    const css = getComputedStyle(document.documentElement);
    const fd = css.getPropertyValue('--f-display').trim() || 'sans-serif';
    const fs = css.getPropertyValue('--f-serif').trim() || 'serif';

    const draw = () => {
      const w = el.clientWidth;
      const h = el.clientHeight;
      if (!w || !h) return;
      const dpr = Math.min(devicePixelRatio, 2);
      renderer.setPixelRatio(dpr);
      renderer.setSize(w, h, false);
      canvas.width = w * dpr;
      canvas.height = h * dpr;
      uni.aspect.value = w / h;
      const g = canvas.getContext('2d')!;
      g.scale(dpr, dpr);
      g.clearRect(0, 0, w, h);
      const mobile = w < 700;
      const big = mobile ? w * 0.16 : Math.min(w * 0.13, h * 0.4);
      g.textAlign = 'center';
      g.textBaseline = 'alphabetic';
      g.fillStyle = '#172033';
      g.font = `900 ${big}px ${fd}`;
      g.fillText('SWIPE', w / 2, h * (mobile ? 0.42 : 0.48));
      g.fillStyle = '#F75620';
      g.font = `italic 400 ${big * 0.78}px ${fs}`;
      g.fillText('your next home.', w / 2, h * (mobile ? 0.42 : 0.48) + big * 0.84);
      tex.needsUpdate = true;
    };

    document.fonts.ready.then(() => {
      if (disposed) return;
      draw();
      setGl(true);
    });

    const io = new IntersectionObserver(([e]) => {
      visible = e.isIntersecting;
    }, { rootMargin: '200px' });
    io.observe(el);

    const target = new THREE.Vector2(0.5, 0.5);
    let hov = 0;
    const mv = (e: PointerEvent) => {
      const r = el.getBoundingClientRect();
      target.set((e.clientX - r.left) / r.width, 1 - (e.clientY - r.top) / r.height);
      hov = 1;
    };
    const lv = () => {
      hov = 0;
    };
    el.addEventListener('pointermove', mv);
    el.addEventListener('pointerleave', lv);
    const onR = () => draw();
    addEventListener('resize', onR);
    const clock = new THREE.Clock();

    const loop = () => {
      raf = requestAnimationFrame(loop);
      if (!visible) return;
      uni.time.value = clock.getElapsedTime();
      uni.mouse.value.lerp(target, 0.08);
      uni.hover.value += (hov - uni.hover.value) * 0.05;
      renderer.render(scene, cam);
    };
    loop();

    return () => {
      disposed = true;
      cancelAnimationFrame(raf);
      io.disconnect();
      removeEventListener('resize', onR);
      el.removeEventListener('pointermove', mv);
      el.removeEventListener('pointerleave', lv);
      renderer.dispose();
      renderer.domElement.remove();
    };
  }, [near]);

  return (
    <section className="relative overflow-hidden border-t border-ink/8 bg-white px-5 py-24 text-center md:px-10 md:py-32">
      <div className="mx-auto max-w-[1300px]">
        <p className="text-xs font-extrabold uppercase tracking-[0.26em] text-brand">Ready when you are</p>
        <div
          ref={host}
          data-cursor="RIPPLE"
          className="relative mx-auto mt-4 h-[210px] w-full sm:h-[280px] md:h-[340px]"
        >
          {!gl && (
            <div className="flex h-full flex-col items-center justify-center">
              <p className="display text-[15vw] text-ink md:text-[10vw]">SWIPE</p>
              <p className="serif-i -mt-2 text-[12vw] text-brand md:text-[7.5vw]">your next home.</p>
            </div>
          )}
        </div>
        <p className="mx-auto mt-4 max-w-lg text-base text-muted">
          Tenants, flatmates, owners, PG hosts, and property partners — all inside one verified platform.
        </p>
        <div className="mt-8 flex flex-wrap items-center justify-center gap-4">
          <a href={APP_URL} target="_blank" rel="noopener" className="pill pill-solid text-base">
            Open HOMIZI Web App ↗
          </a>
          <a href="#top" className="pill pill-outline text-base">
            Back to top ↑
          </a>
        </div>
      </div>
    </section>
  );
}
