/* Homi House cutaway viewer.
   Draws the rooms the app already loaded: beds, people, and open beds.
   Three.js (MIT) is loaded beside this file. Inspired by the architectural
   dollhouse look of an orbitable room: dark studio, cutaway walls, wood
   floors, furniture, and soft shadows. No scan data and no invented people. */
(function () {
  'use strict';

  var THREE = window.THREE;
  if (!THREE) {
    window.homiziHouseApi = {
      mount: function (el, json, onBed, onAddBed, onStatus) {
        notify(onStatus, 'fallback');
      }
    };
    return;
  }

  var WORLD_W = 10;
  var WORLD_D = 8;
  var WALL_H = 2.52;
  var LOW_H = 1.02;
  var PONY_H = 0.4;
  var THICK = 0.1;
  var EYE = 1.55;
  var BODY = 0.2;

  function notify(fn, value) {
    if (typeof fn !== 'function') {
      return;
    }
    try {
      fn(value);
    } catch (err) {
      /* Flutter reports its own failure. */
    }
  }

  function clamp(value, min, max) {
    return Math.max(min, Math.min(max, value));
  }

  function q(value) {
    return Math.round(value * 1000) / 1000;
  }

  function hasWebGL() {
    try {
      var canvas = document.createElement('canvas');
      return !!(canvas.getContext('webgl2') || canvas.getContext('webgl'));
    } catch (err) {
      return false;
    }
  }

  function paintCanvas(width, height, draw) {
    var canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    draw(canvas.getContext('2d'), width, height);
    var texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.wrapS = THREE.RepeatWrapping;
    texture.wrapT = THREE.RepeatWrapping;
    texture.anisotropy = 8;
    return texture;
  }

  function woodTexture() {
    return paintCanvas(512, 512, function (g, w, h) {
      g.fillStyle = '#8a6244';
      g.fillRect(0, 0, w, h);
      var plank = 64;
      var x;
      var y;
      var i;
      for (y = 0; y < h; y += plank) {
        var tone = 118 + ((y / plank) % 3) * 14;
        g.fillStyle = 'rgb(' + (tone + 28) + ',' + (tone - 8) + ',' + (tone - 42) + ')';
        g.fillRect(0, y + 1, w, plank - 3);
        g.strokeStyle = 'rgba(70,42,24,0.35)';
        g.lineWidth = 1;
        for (i = 0; i < 5; i++) {
          var yy = y + 8 + i * 11;
          g.beginPath();
          g.moveTo(0, yy);
          g.bezierCurveTo(140, yy + 3, 280, yy - 4, w, yy + 1);
          g.stroke();
        }
        g.fillStyle = 'rgba(48,28,16,0.45)';
        g.fillRect(0, y + plank - 3, w, 3);
      }
      g.fillStyle = 'rgba(40,24,14,0.35)';
      for (x = 40; x < w; x += 168) {
        var shift = (Math.floor(x / 168) % 2) * 32;
        for (y = shift; y < h; y += plank * 2) {
          g.fillRect(x, y, 3, plank - 4);
        }
      }
    });
  }

  function tileTexture() {
    return paintCanvas(256, 256, function (g, w, h) {
      g.fillStyle = '#cfc8bc';
      g.fillRect(0, 0, w, h);
      var step = 64;
      var x;
      var y;
      for (y = 0; y < h; y += step) {
        for (x = 0; x < w; x += step) {
          var alt = (x / step + y / step) % 2 === 0;
          g.fillStyle = alt ? '#f3f0ea' : '#e6e1d8';
          g.fillRect(x + 2, y + 2, step - 4, step - 4);
        }
      }
    });
  }

  function rugTexture(field, line) {
    return paintCanvas(256, 256, function (g, w, h) {
      g.fillStyle = field;
      g.fillRect(0, 0, w, h);
      g.strokeStyle = line;
      g.lineWidth = 14;
      g.strokeRect(18, 18, w - 36, h - 36);
      g.lineWidth = 2;
      var i;
      var j;
      for (i = 0; i < 4; i++) {
        for (j = 0; j < 4; j++) {
          g.strokeRect(48 + i * 42, 48 + j * 42, 22, 22);
        }
      }
    });
  }

  function studioTexture() {
    return paintCanvas(256, 256, function (g, w, h) {
      var glow = g.createRadialGradient(w / 2, h / 2, 16, w / 2, h / 2, w / 2);
      glow.addColorStop(0, '#2c303a');
      glow.addColorStop(0.45, '#1a1d26');
      glow.addColorStop(1, '#101114');
      g.fillStyle = glow;
      g.fillRect(0, 0, w, h);
    });
  }

  function makePin(opts, image) {
    var canvas = document.createElement('canvas');
    canvas.width = 256;
    canvas.height = 320;
    var g = canvas.getContext('2d');
    var label = opts.label || '';
    g.font = '700 28px Inter, system-ui, sans-serif';
    var textW = Math.min(220, g.measureText(label).width + 28);
    var pillX = 128 - textW / 2;
    g.fillStyle = opts.open ? '#D63E12' : 'rgba(23,26,33,0.92)';
    roundRect(g, pillX, 10, textW, 40, 20);
    g.fill();
    g.fillStyle = '#ffffff';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillText(label, 128, 31);

    g.beginPath();
    g.arc(128, 148, 74, 0, Math.PI * 2);
    g.fillStyle = opts.open ? '#D63E12' : opts.invited ? '#5B3CC4' : opts.color;
    g.fill();
    if (opts.mine || opts.open) {
      g.lineWidth = 8;
      g.strokeStyle = '#D63E12';
      g.stroke();
    }
    if (image) {
      g.save();
      g.beginPath();
      g.arc(128, 148, 66, 0, Math.PI * 2);
      g.clip();
      g.drawImage(image, 62, 82, 132, 132);
      g.restore();
    } else if (opts.open) {
      g.strokeStyle = '#ffffff';
      g.lineWidth = 12;
      g.lineCap = 'round';
      g.beginPath();
      g.moveTo(128, 116);
      g.lineTo(128, 180);
      g.moveTo(96, 148);
      g.lineTo(160, 148);
      g.stroke();
    } else {
      g.fillStyle = '#ffffff';
      g.font = '700 64px Inter, system-ui, sans-serif';
      g.fillText(opts.initials || '?', 128, 154);
    }
    g.fillStyle = opts.open ? '#D63E12' : opts.invited ? '#5B3CC4' : '#f7f4ef';
    g.beginPath();
    g.moveTo(108, 214);
    g.lineTo(148, 214);
    g.lineTo(128, 308);
    g.closePath();
    g.fill();
    return canvas;
  }

  function roundRect(g, x, y, w, h, r) {
    g.beginPath();
    g.moveTo(x + r, y);
    g.arcTo(x + w, y, x + w, y + h, r);
    g.arcTo(x + w, y + h, x, y + h, r);
    g.arcTo(x, y + h, x, y, r);
    g.arcTo(x, y, x + w, y, r);
    g.closePath();
  }

  function makeChip(text) {
    var canvas = document.createElement('canvas');
    canvas.width = 256;
    canvas.height = 96;
    var g = canvas.getContext('2d');
    g.fillStyle = '#D63E12';
    roundRect(g, 8, 16, 240, 64, 32);
    g.fill();
    g.fillStyle = '#ffffff';
    g.font = '700 32px Inter, system-ui, sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillText(text, 128, 50);
    return canvas;
  }

  function makeRoomLabel(text) {
    var canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 96;
    var g = canvas.getContext('2d');
    g.fillStyle = 'rgba(247,244,239,0.92)';
    roundRect(g, 8, 16, 496, 64, 18);
    g.fill();
    g.fillStyle = '#3a342c';
    g.font = '700 36px Inter, system-ui, sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    var shown = text.length > 22 ? text.slice(0, 21) + '…' : text;
    g.fillText(shown, 256, 50);
    return canvas;
  }

  function spriteFrom(canvas, w, h) {
    var texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    var material = new THREE.SpriteMaterial({
      map: texture,
      transparent: true,
      depthWrite: false
    });
    var sprite = new THREE.Sprite(material);
    sprite.scale.set(w, h, 1);
    sprite.center.set(0.5, 0);
    return sprite;
  }

  function personColor(id) {
    var palette = [0x3a6ea5, 0x2f6f4e, 0x8a5a44, 0x5b3cc4, 0x9a3412, 0x1f6f78];
    var hash = 0;
    var text = String(id || '');
    var i;
    for (i = 0; i < text.length; i++) {
      hash = (hash * 33 + text.charCodeAt(i)) >>> 0;
    }
    return palette[hash % palette.length];
  }

  function createViewer(el, hooks) {
    var mobile = window.matchMedia('(pointer: coarse)').matches || window.innerWidth < 800;
    var renderer;
    try {
      renderer = new THREE.WebGLRenderer({
        antialias: !mobile,
        alpha: false,
        powerPreference: mobile ? 'low-power' : 'high-performance'
      });
    } catch (err) {
      notify(hooks.onStatus, 'fallback');
      return null;
    }
    var gl = renderer.getContext();
    if (!gl) {
      notify(hooks.onStatus, 'fallback');
      return null;
    }

    var scene = new THREE.Scene();
    scene.background = new THREE.Color(0x101114);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, mobile ? 1.5 : 2));
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.08;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    var canvas = renderer.domElement;
    canvas.style.width = '100%';
    canvas.style.height = '100%';
    canvas.style.display = 'block';
    canvas.style.touchAction = 'none';

    var stage = document.createElement('div');
    stage.className = 'homi-stage';
    el.innerHTML = '';
    el.appendChild(stage);
    var style = document.createElement('style');
    style.textContent = [
      '.homi-stage{position:absolute;inset:0;display:flex;flex-direction:column;overflow:hidden;background:#101114;font-family:Inter,system-ui,sans-serif;color:#f7f4ef;user-select:none;-webkit-user-select:none;}',
      '.homi-view{position:relative;flex:1;min-height:0;}',
      '.homi-stage canvas{position:absolute;inset:0;width:100%;height:100%;display:block;}',
      '.homi-bar{position:relative;display:flex;flex-wrap:wrap;gap:6px;justify-content:center;z-index:3;padding:8px 8px 0;flex:none;}',
      '.homi-bar button,.homi-pad button{border:0;border-radius:999px;background:rgba(255,255,255,0.14);color:#f7f4ef;font:700 12px/1 Inter,system-ui,sans-serif;padding:9px 12px;box-shadow:0 6px 18px rgba(0,0,0,0.28);}',
      '.homi-bar button[aria-pressed="true"]{background:#D63E12;color:#fff;}',
      '.homi-bar button:focus-visible,.homi-pad button:focus-visible{outline:2px solid #fff;outline-offset:2px;}',
      '.homi-hint{position:absolute;left:12px;bottom:12px;z-index:2;color:rgba(247,244,239,0.78);font:600 11px/1.3 Inter,system-ui,sans-serif;pointer-events:none;text-shadow:0 1px 2px rgba(0,0,0,0.6);}',
      '.homi-pad{display:none;position:absolute;right:10px;bottom:10px;z-index:3;grid-template-columns:40px 40px 40px;gap:4px;}',
      '.homi-stage.is-walk .homi-pad{display:grid;}',
      '.homi-pad button{width:40px;height:40px;padding:0;font-size:16px;}',
      '.homi-pad .gap{visibility:hidden;}',
      '.homi-sr{position:absolute;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip:rect(0,0,0,0);white-space:nowrap;border:0;}'
    ].join('');
    var view = document.createElement('div');
    view.className = 'homi-view';
    stage.appendChild(style);
    stage.appendChild(view);
    view.appendChild(canvas);

    var bar = document.createElement('div');
    bar.className = 'homi-bar';
    var modes = [
      ['dollhouse', 'Dollhouse'],
      ['walk', 'Walk through'],
      ['overhead', 'Overhead']
    ];
    modes.forEach(function (item) {
      var button = document.createElement('button');
      button.type = 'button';
      button.dataset.mode = item[0];
      button.textContent = item[1];
      button.addEventListener('click', function (event) {
        event.stopPropagation();
        setMode(item[0]);
      });
      bar.appendChild(button);
    });
    stage.insertBefore(bar, view);

    var hint = document.createElement('div');
    hint.className = 'homi-hint';
    view.appendChild(hint);

    var pad = document.createElement('div');
    pad.className = 'homi-pad';
    var padState = { forward: false, back: false, left: false, right: false };
    [
      ['', 'gap'],
      ['forward', '▲', 'Move forward'],
      ['', 'gap'],
      ['left', '◀', 'Move left'],
      ['back', '▼', 'Move back'],
      ['right', '▶', 'Move right']
    ].forEach(function (item) {
      var button = document.createElement('button');
      button.type = 'button';
      if (!item[0]) {
        button.className = 'gap';
        button.tabIndex = -1;
        button.setAttribute('aria-hidden', 'true');
        pad.appendChild(button);
        return;
      }
      button.textContent = item[1];
      button.setAttribute('aria-label', item[2]);
      var prop = item[0];
      var end = function () {
        padState[prop] = false;
      };
      button.addEventListener('pointerdown', function (event) {
        event.preventDefault();
        event.stopPropagation();
        padState[prop] = true;
        if (button.setPointerCapture) {
          button.setPointerCapture(event.pointerId);
        }
      });
      button.addEventListener('pointerup', end);
      button.addEventListener('pointercancel', end);
      pad.appendChild(button);
    });
    view.appendChild(pad);

    var sr = document.createElement('div');
    sr.className = 'homi-sr';
    stage.appendChild(sr);

    var content = new THREE.Group();
    scene.add(content);
    var solids = [];
    var shared = new Set();
    var texWood = woodTexture();
    var texTile = tileTexture();
    var texRug = rugTexture('#31445c', '#e6d3b4');
    var texBedRug = rugTexture('#c4b49a', '#8d5e3c');
    var texStudio = studioTexture();
    [texWood, texTile, texRug, texBedRug, texStudio].forEach(function (tex) {
      tex.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
      shared.add(tex);
    });

    function kept(color, rough, extra) {
      var params = { color: color, roughness: rough == null ? 0.86 : rough, metalness: 0 };
      if (extra) {
        Object.keys(extra).forEach(function (key) {
          params[key] = extra[key];
        });
      }
      var material = new THREE.MeshStandardMaterial(params);
      material.userData.keep = true;
      return material;
    }

    var mats = {
      plaster: kept(0xe7e1d6, 0.9),
      shell: kept(0xd5cec2, 0.9),
      accent: [
        kept(0x8ea3ba, 0.88),
        kept(0xc4a48a, 0.88),
        kept(0x9aaf9a, 0.88),
        kept(0xb0a2c0, 0.88)
      ],
      base: kept(0xf7f5f1, 0.72),
      trim: kept(0xf7f4ef, 0.55),
      ceiling: kept(0xf4f0e8, 0.92),
      door: kept(0xf4f1ec, 0.6),
      wood: kept(0x8d5e3c, 0.62),
      woodDark: kept(0x5c3d28, 0.58),
      linen: kept(0xf3efe8, 0.84),
      duvetOpen: kept(0xe7e2da, 0.86),
      duvetTaken: kept(0x6d7d8f, 0.84),
      pillow: kept(0xfffdfb, 0.8),
      orange: kept(0xd63e12, 0.7),
      leaf: kept(0x3f6d45, 0.8),
      leaf2: kept(0x6e9a62, 0.78),
      pot: kept(0xc17b58, 0.7),
      metal: kept(0xc5c9ce, 0.35, { metalness: 0.55 }),
      ink: kept(0x1c1f27, 0.5),
      screen: kept(0x152033, 0.28, { emissive: 0x7eb0d4, emissiveIntensity: 0.7 }),
      sofa: kept(0x4e5968, 0.82),
      cushion: kept(0x6a7686, 0.84),
      shade: kept(0xffe1b8, 0.5, { emissive: 0xffc98a, emissiveIntensity: 0.85 }),
      plinth: kept(0x3a2a22, 0.7),
      art: kept(0x6e8ea8, 0.7),
      cabinet: kept(0xe4dfd6, 0.7),
      counter: kept(0xf7f4ef, 0.45),
      stove: kept(0x1a1c20, 0.35, { metalness: 0.2 }),
      ceramic: kept(0xf7f7f5, 0.4),
      glass: new THREE.MeshStandardMaterial({
        color: 0xd5e6ef,
        roughness: 0.08,
        metalness: 0,
        transparent: true,
        opacity: 0.28,
        depthWrite: false,
        side: THREE.DoubleSide,
        emissive: 0xc5d7e6,
        emissiveIntensity: 0.18
      }),
      sky: new THREE.MeshBasicMaterial({ color: 0xd5e2ee }),
      openRing: new THREE.MeshBasicMaterial({
        color: 0xd63e12,
        side: THREE.DoubleSide
      }),
      inviteRing: new THREE.MeshBasicMaterial({
        color: 0x5b3cc4,
        side: THREE.DoubleSide
      })
    };
    mats.glass.userData.keep = true;
    mats.sky.userData.keep = true;
    mats.openRing.userData.keep = true;
    mats.inviteRing.userData.keep = true;

    var hemi = new THREE.HemisphereLight(0xfff4e6, 0x222833, 0.72);
    scene.add(hemi);
    var ambient = new THREE.AmbientLight(0xffffff, 0.16);
    scene.add(ambient);
    var sun = new THREE.DirectionalLight(0xfff6ea, Math.PI * 1.35);
    sun.castShadow = true;
    sun.shadow.mapSize.set(mobile ? 1024 : 2048, mobile ? 1024 : 2048);
    sun.shadow.bias = -0.00035;
    sun.shadow.normalBias = 0.045;
    scene.add(sun);
    scene.add(sun.target);
    var fill = new THREE.DirectionalLight(0xd5e2ff, 0.55);
    scene.add(fill);

    var cam = new THREE.PerspectiveCamera(34, 1, 0.06, 80);
    var ortho = new THREE.OrthographicCamera(-6, 6, 6, -6, 0.1, 80);
    ortho.up.set(0, 0, -1);
    var mode = 'dollhouse';
    var orbit = {
      ready: false,
      theta: 0.66,
      phi: 0.62,
      radius: 15,
      min: 6,
      max: 28,
      target: new THREE.Vector3()
    };
    var over = { x: 0, z: 0, span: 6, min: 2.2, max: 14 };
    var walk = { x: 0, z: 0, yaw: 0, pitch: -0.08, placed: false };
    var keys = { forward: false, back: false, left: false, right: false };
    var spec = null;
    var alive = true;
    var raycaster = new THREE.Raycaster();
    var pointer = new THREE.Vector2();
    var pointers = new Map();
    var drag = null;
    var lastPinch = 0;
    var moved = false;
    var raf = 0;
    var last = 0;
    var bounds = null;

    function resize() {
      var width = view.clientWidth || el.clientWidth || stage.clientWidth || 1;
      var height = view.clientHeight || el.clientHeight || stage.clientHeight || 1;
      renderer.setSize(width, height, false);
      cam.aspect = width / Math.max(1, height);
      cam.updateProjectionMatrix();
      var span = over.span;
      var aspect = width / Math.max(1, height);
      ortho.left = -span * aspect;
      ortho.right = span * aspect;
      ortho.top = span;
      ortho.bottom = -span;
      ortho.updateProjectionMatrix();
    }

    var observer = new ResizeObserver(resize);
    observer.observe(view);
    resize();

    function disposeObj(obj) {
      obj.traverse(function (child) {
        if (child.geometry) {
          child.geometry.dispose();
        }
        if (!child.material) {
          return;
        }
        var list = Array.isArray(child.material) ? child.material : [child.material];
        list.forEach(function (material) {
          if (material.userData && material.userData.keep) {
            return;
          }
          if (material.map && !shared.has(material.map)) {
            material.map.dispose();
          }
          material.dispose();
        });
      });
    }

    function clearContent() {
      var i;
      for (i = content.children.length - 1; i >= 0; i--) {
        var child = content.children[i];
        content.remove(child);
        disposeObj(child);
      }
      solids = [];
    }

    function addMesh(mesh, cast, receive) {
      mesh.castShadow = cast !== false;
      mesh.receiveShadow = receive !== false;
      content.add(mesh);
      return mesh;
    }

    function addBox(w, h, d, x, y, z, material, cast, receive) {
      if (w < 0.015 || h < 0.015 || d < 0.015) {
        return null;
      }
      var mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), material);
      mesh.position.set(x, y, z);
      return addMesh(mesh, cast, receive);
    }

    function addSolid(x0, x1, z0, z1) {
      solids.push({
        minX: Math.min(x0, x1),
        maxX: Math.max(x0, x1),
        minZ: Math.min(z0, z1),
        maxZ: Math.max(z0, z1)
      });
    }

    function tag(obj, pick) {
      obj.traverse(function (child) {
        child.userData.pick = pick;
      });
    }

    function rectsOf(data) {
      var rooms = [];
      (data.rooms || []).forEach(function (room) {
        var w = Number(room.w) || 0;
        var h = Number(room.h) || 0;
        if (w <= 0 || h <= 0) {
          return;
        }
        var x = (Number(room.x) || 0) / 100 * WORLD_W - WORLD_W / 2;
        var z = (Number(room.y) || 0) / 100 * WORLD_D - WORLD_D / 2;
        var rw = w / 100 * WORLD_W;
        var rd = h / 100 * WORLD_D;
        rooms.push({
          id: String(room.id || ''),
          kind: String(room.kind || 'bedroom'),
          label: String(room.label || ''),
          canAdd: !!room.canAdd,
          beds: Array.isArray(room.beds) ? room.beds : [],
          x: x,
          z: z,
          w: rw,
          d: rd,
          cx: x + rw / 2,
          cz: z + rd / 2
        });
      });
      return rooms;
    }

    function collectAtoms(rooms) {
      var horizontal = [];
      var vertical = [];
      rooms.forEach(function (room) {
        horizontal.push({
          z: q(room.z),
          a: q(room.x),
          b: q(room.x + room.w),
          side: 's',
          room: room
        });
        horizontal.push({
          z: q(room.z + room.d),
          a: q(room.x),
          b: q(room.x + room.w),
          side: 'n',
          room: room
        });
        vertical.push({
          x: q(room.x),
          a: q(room.z),
          b: q(room.z + room.d),
          side: 'w',
          room: room
        });
        vertical.push({
          x: q(room.x + room.w),
          a: q(room.z),
          b: q(room.z + room.d),
          side: 'e',
          room: room
        });
      });
      function atoms(lines, key) {
        var groups = new Map();
        lines.forEach(function (line) {
          var id = line[key];
          if (!groups.has(id)) {
            groups.set(id, []);
          }
          groups.get(id).push(line);
        });
        var found = [];
        groups.forEach(function (list, at) {
          var points = [];
          list.forEach(function (line) {
            points.push(q(line.a), q(line.b));
          });
          points = Array.from(new Set(points)).sort(function (a, b) {
            return a - b;
          });
          var i;
          for (i = 0; i < points.length - 1; i++) {
            var a = points[i];
            var b = points[i + 1];
            if (b - a < 0.05) {
              continue;
            }
            var mid = (a + b) / 2;
            var owners = [];
            list.forEach(function (line) {
              if (mid > line.a + 0.01 && mid < line.b - 0.01) {
                owners.push(line);
              }
            });
            if (!owners.length) {
              continue;
            }
            found.push({
              axis: key === 'z' ? 'x' : 'z',
              at: at,
              a: a,
              b: b,
              side: owners[0].side,
              owners: owners.map(function (line) {
                return line.room;
              })
            });
          }
        });
        return found;
      }
      return atoms(horizontal, 'z').concat(atoms(vertical, 'x'));
    }

    function wallMaterial(atom, accentFor) {
      if (atom.owners.length === 1 && atom.side === 's' && atom.owners[0].kind === 'bedroom') {
        var index = accentFor[atom.owners[0].id] || 0;
        return mats.accent[index % mats.accent.length];
      }
      if (atom.owners.length === 1 && atom.side !== 'n') {
        return mats.shell;
      }
      return mats.plaster;
    }

    function buildSpan(atom, height, holes, material, cap) {
      var axis = atom.axis;
      var a0 = atom.a;
      var b0 = atom.b;
      var cuts = [a0, b0];
      holes.forEach(function (hole) {
        cuts.push(clamp(hole.a, a0, b0), clamp(hole.b, a0, b0));
      });
      cuts = Array.from(new Set(cuts.map(q))).sort(function (a, b) {
        return a - b;
      });
      var i;
      for (i = 0; i < cuts.length - 1; i++) {
        var a = cuts[i];
        var b = cuts[i + 1];
        if (b - a < 0.02) {
          continue;
        }
        var mid = (a + b) / 2;
        var hole = null;
        holes.forEach(function (item) {
          if (mid > item.a && mid < item.b) {
            hole = item;
          }
        });
        var y0 = 0;
        var y1 = height;
        if (hole) {
          y0 = Math.min(height, Math.max(0, hole.bottom));
          y1 = Math.min(height, Math.max(y0, hole.top));
        }
        function column(yStart, yEnd) {
          if (yEnd - yStart < 0.03) {
            return;
          }
          var cy = (yStart + yEnd) / 2;
          var ch = yEnd - yStart;
          if (axis === 'x') {
            addBox(b - a, ch, THICK, mid, cy, atom.at, material);
          } else {
            addBox(THICK, ch, b - a, atom.at, cy, mid, material);
          }
        }
        if (!hole) {
          column(0, height);
        } else {
          column(0, y0);
          column(y1, height);
          if (hole.kind === 'window') {
            addWindowDress(atom, a, b, hole.bottom, Math.min(hole.top, height));
          }
        }
        var blocks = !hole || hole.kind !== 'door';
        if (blocks) {
          if (axis === 'x') {
            addSolid(a, b, atom.at - THICK / 2, atom.at + THICK / 2);
          } else {
            addSolid(atom.at - THICK / 2, atom.at + THICK / 2, a, b);
          }
        }
        if (!hole || hole.kind !== 'door') {
          addBase(axis, a, b, atom.at);
        }
      }
      if (cap) {
        if (axis === 'x') {
          addBox(b0 - a0, 0.03, THICK + 0.025, (a0 + b0) / 2, height + 0.012, atom.at, mats.trim, false, false);
        } else {
          addBox(THICK + 0.025, 0.03, b0 - a0, atom.at, height + 0.012, (a0 + b0) / 2, mats.trim, false, false);
        }
      }
    }

    function addBase(axis, a, b, at) {
      var h = 0.1;
      var t = 0.025;
      var y = 0.05;
      var offset = THICK / 2 + t / 2 + 0.001;
      if (axis === 'x') {
        addBox(b - a, h, t, (a + b) / 2, y, at + offset, mats.base, false, true);
        addBox(b - a, h, t, (a + b) / 2, y, at - offset, mats.base, false, true);
      } else {
        addBox(t, h, b - a, at + offset, y, (a + b) / 2, mats.base, false, true);
        addBox(t, h, b - a, at - offset, y, (a + b) / 2, mats.base, false, true);
      }
    }

    function addWindowDress(atom, a, b, bottom, top) {
      var frame = 0.045;
      var mid = (a + b) / 2;
      var width = b - a;
      var height = top - bottom;
      var cy = (bottom + top) / 2;
      function piece(w, h, d, x, y, z) {
        addBox(w, h, d, x, y, z, mats.trim, false, false);
      }
      if (atom.axis === 'x') {
        piece(width, frame, THICK + 0.03, mid, top - frame / 2, atom.at);
        piece(width, frame, THICK + 0.03, mid, bottom + frame / 2, atom.at);
        piece(frame, height, THICK + 0.03, a, cy, atom.at);
        piece(frame, height, THICK + 0.03, b, cy, atom.at);
        var glass = new THREE.Mesh(new THREE.PlaneGeometry(width - 0.08, height - 0.08), mats.glass);
        glass.position.set(mid, cy, atom.at);
        content.add(glass);
        var sky = new THREE.Mesh(new THREE.PlaneGeometry(width - 0.12, height - 0.12), mats.sky);
        sky.position.set(mid, cy, atom.at + (atom.side === 'n' ? 0.07 : -0.07));
        content.add(sky);
      } else {
        piece(THICK + 0.03, frame, width, atom.at, top - frame / 2, mid);
        piece(THICK + 0.03, frame, width, atom.at, bottom + frame / 2, mid);
        piece(THICK + 0.03, height, frame, atom.at, cy, a);
        piece(THICK + 0.03, height, frame, atom.at, cy, b);
        var pane = new THREE.Mesh(new THREE.PlaneGeometry(width - 0.08, height - 0.08), mats.glass);
        pane.rotation.y = Math.PI / 2;
        pane.position.set(atom.at, cy, mid);
        content.add(pane);
        var glow = new THREE.Mesh(new THREE.PlaneGeometry(width - 0.12, height - 0.12), mats.sky);
        glow.rotation.y = Math.PI / 2;
        glow.position.set(atom.at + (atom.side === 'e' ? 0.07 : -0.07), cy, mid);
        content.add(glow);
      }
    }

    function addDoorFrame(atom, a, b, withSlab) {
      var header = 2.08;
      var jamb = 0.055;
      var mid = (a + b) / 2;
      var width = b - a;
      if (atom.axis === 'x') {
        addBox(jamb, header, THICK + 0.04, a, header / 2, atom.at, mats.trim, true, false);
        addBox(jamb, header, THICK + 0.04, b, header / 2, atom.at, mats.trim, true, false);
        addBox(width, jamb, THICK + 0.04, mid, header - jamb / 2, atom.at, mats.trim, true, false);
      } else {
        addBox(THICK + 0.04, header, jamb, atom.at, header / 2, a, mats.trim, true, false);
        addBox(THICK + 0.04, header, jamb, atom.at, header / 2, b, mats.trim, true, false);
        addBox(THICK + 0.04, jamb, width, atom.at, header - jamb / 2, mid, mats.trim, true, false);
      }
      if (!withSlab) {
        return;
      }
      var pivot = new THREE.Group();
      var slabW = Math.max(0.3, width - jamb * 2);
      var slab = new THREE.Mesh(new THREE.BoxGeometry(slabW, header - 0.06, 0.035), mats.door);
      slab.castShadow = true;
      slab.position.set(slabW / 2, (header - 0.06) / 2, 0);
      pivot.add(slab);
      if (atom.axis === 'x') {
        pivot.position.set(a + jamb, 0, atom.at);
        pivot.rotation.y = atom.side === 'n' ? -0.7 : 0.7;
      } else {
        pivot.position.set(atom.at, 0, a + jamb);
        pivot.rotation.y = Math.PI / 2 + (atom.side === 'e' ? -0.7 : 0.7);
      }
      content.add(pivot);
    }

    function addRail(atom) {
      var posts = Math.max(2, Math.round((atom.b - atom.a) / 0.42));
      var i;
      for (i = 0; i <= posts; i++) {
        var t = atom.a + ((atom.b - atom.a) * i) / posts;
        if (atom.axis === 'x') {
          addBox(0.035, 1.02, 0.035, t, 0.51, atom.at, mats.trim, true, false);
        } else {
          addBox(0.035, 1.02, 0.035, atom.at, 0.51, t, mats.trim, true, false);
        }
      }
      if (atom.axis === 'x') {
        addBox(atom.b - atom.a, 0.04, 0.04, (atom.a + atom.b) / 2, 1.02, atom.at, mats.trim);
        addBox(atom.b - atom.a, 0.03, 0.03, (atom.a + atom.b) / 2, 0.16, atom.at, mats.trim);
        addSolid(atom.a, atom.b, atom.at - 0.08, atom.at + 0.08);
      } else {
        addBox(0.04, 0.04, atom.b - atom.a, atom.at, 1.02, (atom.a + atom.b) / 2, mats.trim);
        addBox(0.03, 0.03, atom.b - atom.a, atom.at, 0.16, (atom.a + atom.b) / 2, mats.trim);
        addSolid(atom.at - 0.08, atom.at + 0.08, atom.a, atom.b);
      }
    }

    function doorHole(atom) {
      var len = atom.b - atom.a;
      var width = Math.min(1.02, len - 0.42);
      if (width < 0.75) {
        return null;
      }
      var mid = (atom.a + atom.b) / 2;
      return {
        a: mid - width / 2,
        b: mid + width / 2,
        bottom: 0,
        top: 2.08,
        kind: 'door'
      };
    }

    function windowHoles(atom) {
      var len = atom.b - atom.a;
      var kind = atom.owners[0] ? atom.owners[0].kind : '';
      var sill = kind === 'bathroom' ? 1.4 : 0.92;
      var top = kind === 'bathroom' ? 2.05 : 2.18;
      var holes = [];
      function push(center, width) {
        holes.push({
          a: center - width / 2,
          b: center + width / 2,
          bottom: sill,
          top: top,
          kind: 'window'
        });
      }
      if (len > 3.4) {
        push(atom.a + len * 0.32, Math.min(1.05, len * 0.24));
        push(atom.a + len * 0.68, Math.min(1.05, len * 0.24));
      } else if (len > 1.65) {
        push((atom.a + atom.b) / 2, Math.min(1.3, len * 0.48));
      }
      return holes;
    }

    function furnish(rooms) {
      var accentFor = {};
      var accentIndex = 0;
      rooms.forEach(function (room) {
        if (room.kind === 'bedroom') {
          accentFor[room.id] = accentIndex;
          accentIndex += 1;
        }
        addFloor(room);
        addRoomLabel(room);
        if (room.canAdd) {
          addAddChip(room);
        }
        if (room.kind === 'kitchen') {
          addKitchen(room);
        } else if (room.kind === 'bathroom') {
          addBathroom(room);
        } else if (room.kind === 'balcony') {
          addPlant(room.cx, room.cz, 1);
          addChair(room.cx + room.w * 0.2, room.cz, 0);
        } else if (room.beds.length) {
          addSleeping(room);
        } else if (room.kind === 'hall') {
          addLiving(room);
        } else {
          addPlant(room.cx, room.z + room.d * 0.7, 0.9);
        }
      });
      return accentFor;
    }

    function addCeilings(rooms) {
      rooms.forEach(function (room) {
        addBox(
          Math.max(0.2, room.w - 0.06),
          0.06,
          Math.max(0.2, room.d - 0.06),
          room.cx,
          WALL_H - 0.02,
          room.cz,
          mats.ceiling,
          false,
          true
        );
      });
    }

    function addRoomLight(x, z) {
      var light = new THREE.PointLight(0xfff1dd, 10, 7, 2);
      light.position.set(x, 2.05, z);
      content.add(light);
    }

    function addFloor(room) {
      var tiled = room.kind === 'kitchen' || room.kind === 'bathroom' || room.kind === 'balcony';
      var tex = (tiled ? texTile : texWood).clone();
      tex.wrapS = THREE.RepeatWrapping;
      tex.wrapT = THREE.RepeatWrapping;
      tex.repeat.set(
        Math.max(1, room.w / (tiled ? 0.55 : 1.2)),
        Math.max(1, room.d / (tiled ? 0.55 : 0.22))
      );
      tex.needsUpdate = true;
      tex.colorSpace = THREE.SRGBColorSpace;
      var tint = room.kind === 'bathroom' ? 0xd7e6ea : room.kind === 'kitchen' ? 0xf1ece4 : 0xffffff;
      var mat = new THREE.MeshStandardMaterial({
        map: tex,
        color: tint,
        roughness: tiled ? 0.82 : 0.68,
        metalness: 0
      });
      addBox(Math.max(0.2, room.w - 0.04), 0.05, Math.max(0.2, room.d - 0.04), room.cx, 0.025, room.cz, mat, false, true);
    }

    function addRoomLabel(room) {
      if (!room.label) {
        return;
      }
      var sprite = spriteFrom(makeRoomLabel(room.label), Math.min(1.5, room.w * 0.55), 0.28);
      sprite.position.set(room.x + Math.min(0.85, room.w * 0.28), 0.16, room.z + room.d - 0.22);
      content.add(sprite);
    }

    function addAddChip(room) {
      var sprite = spriteFrom(makeChip('Add bed'), 0.92, 0.34);
      sprite.position.set(room.cx, 1.2, room.z + room.d - 0.35);
      tag(sprite, { type: 'add', id: room.id });
      content.add(sprite);
    }

    function addSleeping(room) {
      var beds = room.beds;
      var n = Math.max(1, beds.length);
      var wardrobe = room.w >= 3.05 && room.d >= 2.5;
      var right = wardrobe ? 0.72 : 0.22;
      var left = room.x + 0.22;
      var span = room.x + room.w - right - left;
      var gap = 0.16;
      var bedW = clamp((span - gap * (n - 1)) / n, 0.68, 0.98);
      var bedL = clamp(room.d - 0.85, 1.25, 1.92);
      var total = n * bedW + (n - 1) * gap;
      var start = left + Math.max(0, (span - total) / 2) + bedW / 2;
      var zc = room.z + 0.22 + bedL / 2;
      var i;
      for (i = 0; i < n; i++) {
        addBed(start + i * (bedW + gap), zc, bedW, bedL, beds[i] || {}, room.label);
      }
      if (wardrobe) {
        addWardrobe(room.x + room.w - 0.3, room.z + Math.min(room.d * 0.42, bedL * 0.55), -Math.PI / 2);
      }
      var foot = zc + bedL / 2;
      var front = room.z + room.d - foot;
      if (front > 1.15 && room.w > 2.4) {
        addDesk(room.x + 0.78, room.z + room.d - 0.72, 0);
      }
      addPlant(room.x + room.w - (wardrobe ? 0.95 : 0.35), room.z + room.d - 0.4, room.w > 3 ? 1 : 0.75);
      addRoomLight(room.cx, room.cz);
      if (room.d > 4.2 && room.w > 4.5 && front > 1.7) {
        addSofa(room.cx, room.z + room.d - 1.15, 0, Math.min(1.8, room.w * 0.34));
      }
      addPicture(room.cx, room.z);
    }

    function addPicture(x, z) {
      addBox(0.78, 0.52, 0.03, x, 1.7, z + 0.08, mats.woodDark, true, false);
      addBox(0.64, 0.38, 0.012, x, 1.7, z + 0.1, mats.art, false, false);
    }

    function addBed(x, z, w, len, bed, roomLabel) {
      var group = new THREE.Group();
      group.position.set(x, 0, z);
      function part(ww, hh, dd, px, py, pz, material) {
        var mesh = new THREE.Mesh(new THREE.BoxGeometry(ww, hh, dd), material);
        mesh.position.set(px, py, pz);
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        group.add(mesh);
      }
      var taken = !bed.open;
      part(w + 0.06, 0.1, len + 0.05, 0, 0.16, 0, mats.wood);
      part(0.06, 0.16, 0.06, -w / 2, 0.08, -len / 2, mats.woodDark);
      part(0.06, 0.16, 0.06, w / 2, 0.08, -len / 2, mats.woodDark);
      part(0.06, 0.16, 0.06, -w / 2, 0.08, len / 2, mats.woodDark);
      part(0.06, 0.16, 0.06, w / 2, 0.08, len / 2, mats.woodDark);
      part(w, 0.14, len, 0, 0.28, 0, mats.linen);
      part(w - 0.04, 0.07, len * 0.62, 0, 0.38, len * 0.16, taken ? mats.duvetTaken : mats.duvetOpen);
      part(w * 0.38, 0.07, 0.32, -w * 0.2, 0.4, -len * 0.34, mats.pillow);
      part(w * 0.38, 0.07, 0.32, w * 0.2, 0.4, -len * 0.34, mats.pillow);
      part(w + 0.02, 0.46, 0.06, 0, 0.52, -len / 2, mats.woodDark);
      if (bed.open) {
        part(0.36, 0.04, 0.28, w * 0.12, 0.44, len * 0.12, mats.orange);
      }
      var rug = new THREE.Mesh(new THREE.PlaneGeometry(w + 0.55, len + 0.4), rugMat(texBedRug));
      rug.rotation.x = -Math.PI / 2;
      rug.position.y = 0.052;
      rug.receiveShadow = true;
      group.add(rug);
      var ringMat = bed.open ? mats.openRing : bed.invited ? mats.inviteRing : null;
      if (ringMat) {
        var ring = new THREE.Mesh(new THREE.RingGeometry(0.32, 0.44, 28), ringMat);
        ring.rotation.x = -Math.PI / 2;
        ring.position.y = 0.06;
        group.add(ring);
      }
      if (!bed.open || bedsNeedStand(w)) {
        part(0.36, 0.32, 0.36, w / 2 + 0.24, 0.2, -len * 0.28, mats.wood);
        var shade = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.11, 0.12, 12), mats.shade);
        shade.position.set(w / 2 + 0.24, 0.52, -len * 0.28);
        group.add(shade);
      }
      var pin = bedPin(bed);
      pin.position.set(0, 0.62, 0);
      group.add(pin);
      tag(group, { type: 'bed', id: String(bed.id || '') });
      var who = bed.name || bed.label || 'Bed';
      group.traverse(function (child) {
        if (child !== pin) {
          return;
        }
        child.name = who + (roomLabel ? ', ' + roomLabel : '');
      });
      content.add(group);
    }

    function bedsNeedStand(w) {
      return w >= 0.8;
    }

    function bedPin(bed) {
      var opts = {
        label: String(bed.label || (bed.open ? 'Open' : 'Bed')),
        initials: String(bed.initials || ''),
        open: !!bed.open,
        invited: !!bed.invited,
        mine: !!bed.mine,
        color: '#' + personColor(bed.userId).toString(16).padStart(6, '0')
      };
      var sprite = spriteFrom(makePin(opts, null), 0.62, 0.78);
      var url = bed.avatarUrl;
      if (typeof url === 'string' && /^https?:\/\//i.test(url) && url.length < 2000) {
        var img = new Image();
        img.crossOrigin = 'anonymous';
        img.onload = function () {
          if (!alive || !sprite.material) {
            return;
          }
          var next = new THREE.CanvasTexture(makePin(opts, img));
          next.colorSpace = THREE.SRGBColorSpace;
          sprite.material.map.dispose();
          sprite.material.map = next;
          sprite.material.needsUpdate = true;
        };
        img.src = url;
      }
      return sprite;
    }

    function rugMat(tex) {
      var map = tex.clone();
      map.colorSpace = THREE.SRGBColorSpace;
      map.needsUpdate = true;
      return new THREE.MeshStandardMaterial({ map: map, roughness: 0.95, metalness: 0 });
    }

    function addWardrobe(x, z, rot) {
      var group = new THREE.Group();
      group.position.set(x, 0, z);
      group.rotation.y = rot;
      var body = new THREE.Mesh(new THREE.BoxGeometry(0.9, 1.9, 0.48), mats.wood);
      body.position.y = 0.95;
      body.castShadow = true;
      body.receiveShadow = true;
      group.add(body);
      var seam = new THREE.Mesh(new THREE.BoxGeometry(0.012, 1.7, 0.012), mats.woodDark);
      seam.position.set(0, 0.98, 0.24);
      group.add(seam);
      var handleL = new THREE.Mesh(new THREE.BoxGeometry(0.02, 0.14, 0.03), mats.metal);
      handleL.position.set(-0.12, 1.0, 0.26);
      var handleR = handleL.clone();
      handleR.position.x = 0.12;
      group.add(handleL);
      group.add(handleR);
      content.add(group);
    }

    function addDesk(x, z, rot) {
      var group = new THREE.Group();
      group.position.set(x, 0, z);
      group.rotation.y = rot;
      function part(w, h, d, px, py, pz, material) {
        var mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), material);
        mesh.position.set(px, py, pz);
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        group.add(mesh);
        return mesh;
      }
      part(1.2, 0.045, 0.58, 0, 0.74, 0, mats.wood);
      part(0.05, 0.7, 0.5, -0.54, 0.36, 0, mats.woodDark);
      part(0.05, 0.7, 0.5, 0.54, 0.36, 0, mats.woodDark);
      addMonitor(group, -0.24, -0.16, 0.46, 0.3);
      addMonitor(group, 0.26, -0.16, 0.42, 0.28);
      part(0.34, 0.015, 0.12, 0, 0.77, 0.12, mats.ink);
      content.add(group);
      addChair(x, z + 0.62, rot);
    }

    function addMonitor(group, x, z, w, h) {
      var frame = new THREE.Mesh(new THREE.BoxGeometry(w + 0.04, h + 0.04, 0.03), mats.ink);
      frame.position.set(x, 0.76 + 0.08 + h / 2, z);
      frame.castShadow = true;
      group.add(frame);
      var screen = new THREE.Mesh(new THREE.BoxGeometry(w, h, 0.012), mats.screen);
      screen.position.set(x, 0.76 + 0.08 + h / 2, z + 0.02);
      group.add(screen);
      var stand = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.1, 0.05), mats.metal);
      stand.position.set(x, 0.81, z);
      group.add(stand);
    }

    function addChair(x, z, rot) {
      var group = new THREE.Group();
      group.position.set(x, 0, z);
      group.rotation.y = rot || 0;
      var base = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.2, 0.04, 14), mats.metal);
      base.position.y = 0.08;
      base.castShadow = true;
      group.add(base);
      var pole = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.26, 8), mats.metal);
      pole.position.y = 0.22;
      group.add(pole);
      var seat = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.06, 0.42), mats.ink);
      seat.position.y = 0.4;
      seat.castShadow = true;
      group.add(seat);
      var back = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.36, 0.05), mats.ink);
      back.position.set(0, 0.64, -0.18);
      back.castShadow = true;
      group.add(back);
      content.add(group);
    }

    function addPlant(x, z, scale) {
      var group = new THREE.Group();
      group.position.set(x, 0, z);
      group.scale.setScalar(scale || 1);
      var pot = new THREE.Mesh(new THREE.CylinderGeometry(0.13, 0.1, 0.16, 14), mats.pot);
      pot.position.y = 0.08;
      pot.castShadow = true;
      group.add(pot);
      var spots = [
        [0, 0.36, 0, 0.13],
        [0.1, 0.46, 0.05, 0.11],
        [-0.09, 0.44, 0.04, 0.1],
        [0.03, 0.54, -0.05, 0.09],
        [-0.02, 0.32, -0.08, 0.08]
      ];
      spots.forEach(function (spot, index) {
        var leaf = new THREE.Mesh(
          new THREE.SphereGeometry(spot[3], 10, 8),
          index % 2 ? mats.leaf2 : mats.leaf
        );
        leaf.position.set(spot[0], spot[1], spot[2]);
        leaf.castShadow = true;
        group.add(leaf);
      });
      content.add(group);
    }

    function addSofa(x, z, rot, width) {
      var group = new THREE.Group();
      group.position.set(x, 0, z);
      group.rotation.y = rot;
      var w = width || 1.7;
      function part(ww, hh, dd, px, py, pz, material) {
        var mesh = new THREE.Mesh(new THREE.BoxGeometry(ww, hh, dd), material);
        mesh.position.set(px, py, pz);
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        group.add(mesh);
      }
      part(w, 0.28, 0.72, 0, 0.28, 0, mats.sofa);
      part(w, 0.42, 0.12, 0, 0.52, -0.3, mats.sofa);
      part(0.1, 0.28, 0.72, -w / 2, 0.42, 0, mats.sofa);
      part(0.1, 0.28, 0.72, w / 2, 0.42, 0, mats.sofa);
      part(w * 0.42, 0.1, 0.48, -w * 0.22, 0.46, 0.04, mats.cushion);
      part(w * 0.42, 0.1, 0.48, w * 0.22, 0.46, 0.04, mats.cushion);
      content.add(group);
    }

    function addLiving(room) {
      var rug = new THREE.Mesh(
        new THREE.PlaneGeometry(Math.min(room.w - 0.8, 3.4), Math.min(room.d - 0.8, 2.4)),
        rugMat(texRug)
      );
      rug.rotation.x = -Math.PI / 2;
      rug.position.set(room.cx, 0.055, room.cz);
      rug.receiveShadow = true;
      content.add(rug);
      addSofa(room.cx, room.z + room.d * 0.62, 0, Math.min(2.1, room.w * 0.55));
      addBox(0.9, 0.28, 0.5, room.cx, 0.2, room.cz - 0.05, mats.wood, true, true);
      addPlant(room.x + 0.4, room.z + 0.45, 1.15);
      addRoomLight(room.cx, room.cz);
      var lamp = new THREE.Group();
      lamp.position.set(room.x + room.w - 0.4, 0, room.z + room.d - 0.45);
      var pole = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 1.35, 8), mats.metal);
      pole.position.y = 0.7;
      pole.castShadow = true;
      lamp.add(pole);
      var shade = new THREE.Mesh(new THREE.CylinderGeometry(0.16, 0.2, 0.16, 14), mats.shade);
      shade.position.y = 1.42;
      lamp.add(shade);
      content.add(lamp);
      var light = new THREE.PointLight(0xffc090, 6, 5.5, 2);
      light.position.set(room.x + room.w - 0.4, 1.3, room.z + room.d - 0.45);
      content.add(light);
    }

    function addKitchen(room) {
      var depth = Math.min(0.62, room.d * 0.38);
      var z = room.z + depth / 2 + 0.04;
      addBox(room.w - 0.2, 0.78, depth, room.cx, 0.39, z, mats.cabinet);
      addBox(room.w - 0.16, 0.045, depth + 0.04, room.cx, 0.8, z, mats.counter, false, true);
      addBox(0.7, 0.02, 0.5, room.x + 0.7, 0.83, z, mats.stove, false, true);
      addBox(0.5, 0.08, 0.38, room.cx + 0.2, 0.78, z, mats.metal, false, true);
      if (room.w > 2.2) {
        addBox(0.62, 1.7, 0.6, room.x + room.w - 0.42, 0.85, room.z + 0.4, mats.cabinet);
      }
      addBox(room.w - 0.5, 0.5, 0.32, room.cx - 0.1, 1.55, room.z + 0.2, mats.cabinet);
      addPlant(room.x + room.w - 0.35, room.z + room.d - 0.35, 0.7);
      addRoomLight(room.cx, room.cz);
    }

    function addBathroom(room) {
      addBox(0.48, 0.4, 0.7, room.x + 0.4, 0.28, room.z + 0.5, mats.ceramic);
      addBox(0.42, 0.28, 0.2, room.x + 0.4, 0.55, room.z + 0.22, mats.ceramic);
      addBox(0.7, 0.2, 0.42, room.x + room.w - 0.55, 0.4, room.z + 0.36, mats.cabinet);
      addBox(0.72, 0.04, 0.44, room.x + room.w - 0.55, 0.52, room.z + 0.36, mats.counter);
      addBox(0.4, 0.08, 0.28, room.x + room.w - 0.55, 0.56, room.z + 0.36, mats.ceramic);
      addBox(0.5, 0.6, 0.02, room.x + room.w - 0.55, 1.15, room.z + 0.12, mats.sky);
      addRoomLight(room.cx, room.cz);
      if (room.w > 1.8 && room.d > 1.6) {
        var tray = addBox(0.85, 0.08, 0.85, room.x + room.w - 0.55, 0.06, room.z + room.d - 0.55, mats.ceramic, false, true);
        if (tray) {
          tray.position.y = 0.08;
        }
        addBox(0.85, 1.7, 0.02, room.x + room.w - 0.55, 0.9, room.z + room.d - 0.96, mats.glass, false, false);
      }
    }

    function buildShell(rooms, accentFor, style) {
      var atoms = collectAtoms(rooms);
      var entry = null;
      var best = 0;
      atoms.forEach(function (atom) {
        if (atom.owners.length !== 1 || atom.side !== 'n') {
          return;
        }
        if (atom.owners[0].kind === 'bathroom') {
          return;
        }
        var score = atom.b - atom.a + (atom.owners[0].kind === 'hall' ? 10 : 0);
        if (score > best) {
          best = score;
          entry = atom;
        }
      });
      if (entry) {
        entry.entry = true;
      }
      atoms.forEach(function (atom) {
        var balcony = atom.owners.length === 1 && atom.owners[0].kind === 'balcony' && atom.side !== 's';
        if (balcony && atom.owners.length === 1) {
          var sharedWithHouse = false;
          atoms.forEach(function (other) {
            if (other !== atom && other.axis === atom.axis && other.at === atom.at) {
              sharedWithHouse = true;
            }
          });
          if (!sharedWithHouse && atom.side !== 's') {
            addRail(atom);
            return;
          }
        }
        var interior = atom.owners.length >= 2;
        var holes = [];
        var height = WALL_H;
        var cap = false;
        var slab = false;
        if (atom.owners.length === 1 && atom.owners[0].kind === 'balcony' && !interior) {
          addRail(atom);
          return;
        }
        if (interior) {
          height = style === 'walk' ? WALL_H : LOW_H;
          cap = style !== 'walk';
          var door = doorHole(atom);
          if (door) {
            holes = [door];
            slab = style === 'walk';
          }
        } else if (atom.side === 'n' && style !== 'walk') {
          height = PONY_H;
          cap = true;
          if (atom.entry) {
            var frontDoor = doorHole(atom);
            if (frontDoor) {
              holes = [frontDoor];
            }
          }
        } else {
          height = WALL_H;
          if (atom.entry && style === 'walk') {
            var entryDoor = doorHole(atom);
            if (entryDoor) {
              holes = [entryDoor];
              slab = true;
            }
          } else if (atom.side !== 'n' || style === 'walk') {
            holes = windowHoles(atom);
          }
        }
        buildSpan(atom, height, holes, wallMaterial(atom, accentFor), cap);
        holes.forEach(function (hole) {
          if (hole.kind === 'door') {
            addDoorFrame(atom, hole.a, hole.b, slab);
          }
        });
      });
    }

    function measure(rooms) {
      var minX = Infinity;
      var maxX = -Infinity;
      var minZ = Infinity;
      var maxZ = -Infinity;
      rooms.forEach(function (room) {
        minX = Math.min(minX, room.x);
        maxX = Math.max(maxX, room.x + room.w);
        minZ = Math.min(minZ, room.z);
        maxZ = Math.max(maxZ, room.z + room.d);
      });
      if (!isFinite(minX)) {
        minX = -1;
        maxX = 1;
        minZ = -1;
        maxZ = 1;
      }
      return {
        minX: minX,
        maxX: maxX,
        minZ: minZ,
        maxZ: maxZ,
        w: maxX - minX,
        d: maxZ - minZ,
        cx: (minX + maxX) / 2,
        cz: (minZ + maxZ) / 2
      };
    }

    function blocked(x, z) {
      if (!bounds) {
        return false;
      }
      if (x < bounds.minX + 0.18 || x > bounds.maxX - 0.18 || z < bounds.minZ + 0.18 || z > bounds.maxZ - 0.18) {
        return true;
      }
      var i;
      for (i = 0; i < solids.length; i++) {
        var solid = solids[i];
        var cx = clamp(x, solid.minX, solid.maxX);
        var cz = clamp(z, solid.minZ, solid.maxZ);
        var dx = x - cx;
        var dz = z - cz;
        if (dx * dx + dz * dz < BODY * BODY) {
          return true;
        }
      }
      return false;
    }

    function findStart(rooms) {
      var room = null;
      rooms.forEach(function (item) {
        if (item.kind === 'hall') {
          room = item;
        }
      });
      if (!room) {
        room = rooms[0];
      }
      if (!room) {
        return { x: 0, z: 0 };
      }
      // Toward the open side of the room, looking back through the home.
      var x = room.cx;
      var z = room.z + room.d * 0.78;
      if (!blocked(x, z)) {
        return { x: x, z: z };
      }
      x = room.cx;
      z = room.cz;
      if (!blocked(x, z)) {
        return { x: x, z: z };
      }
      var ring;
      var step;
      for (ring = 0.25; ring < 2.2; ring += 0.25) {
        for (step = 0; step < 8; step++) {
          var a = (Math.PI * 2 * step) / 8;
          var nx = x + Math.cos(a) * ring;
          var nz = z + Math.sin(a) * ring;
          if (!blocked(nx, nz)) {
            return { x: nx, z: nz };
          }
        }
      }
      return { x: x, z: z };
    }

    function applyLights() {
      if (!bounds) {
        return;
      }
      var walkMode = mode === 'walk';
      hemi.intensity = walkMode ? 1.15 : 0.72;
      ambient.intensity = walkMode ? 0.38 : 0.16;
      sun.intensity = walkMode ? Math.PI * 0.7 : Math.PI * 1.35;
      sun.castShadow = !walkMode;
      sun.position.set(bounds.cx - bounds.w * 0.35, 8.2, bounds.cz + bounds.d * 0.85);
      sun.target.position.set(bounds.cx, 0.4, bounds.cz);
      fill.position.set(bounds.cx + bounds.w * 0.4, 3.2, bounds.cz - bounds.d);
      var span = Math.max(bounds.w, bounds.d);
      sun.shadow.camera.left = -span;
      sun.shadow.camera.right = span;
      sun.shadow.camera.top = span;
      sun.shadow.camera.bottom = -span;
      sun.shadow.camera.near = 0.5;
      sun.shadow.camera.far = 28;
      sun.shadow.camera.updateProjectionMatrix();
    }

    function placeStudio() {
      if (!bounds) {
        return;
      }
      var discMap = texStudio.clone();
      discMap.colorSpace = THREE.SRGBColorSpace;
      var disc = new THREE.Mesh(
        new THREE.CircleGeometry(Math.max(12, Math.max(bounds.w, bounds.d) * 1.6), 48),
        new THREE.MeshStandardMaterial({ map: discMap, roughness: 1, metalness: 0 })
      );
      disc.rotation.x = -Math.PI / 2;
      disc.position.set(bounds.cx, -0.17, bounds.cz);
      disc.receiveShadow = true;
      content.add(disc);
      addBox(
        bounds.w + 0.36,
        0.16,
        bounds.d + 0.36,
        bounds.cx,
        -0.08,
        bounds.cz,
        mats.plinth,
        true,
        true
      );
    }

    function refreshSr(data) {
      while (sr.firstChild) {
        sr.removeChild(sr.firstChild);
      }
      (data.rooms || []).forEach(function (room) {
        var roomLabel = String(room.label || 'Room');
        (room.beds || []).forEach(function (bed) {
          var button = document.createElement('button');
          button.type = 'button';
          var who = bed.open ? (bed.invited ? 'Invited bed' : 'Open bed') : (bed.name || bed.label || 'Bed');
          button.textContent = who + ', ' + roomLabel;
          button.addEventListener('click', function () {
            notify(hooks.onBed, String(bed.id || ''));
          });
          sr.appendChild(button);
        });
        if (room.canAdd) {
          var add = document.createElement('button');
          add.type = 'button';
          add.textContent = 'Add a bed in ' + roomLabel;
          add.addEventListener('click', function () {
            notify(hooks.onAddBed, String(room.id || ''));
          });
          sr.appendChild(add);
        }
      });
    }

    function rebuild() {
      if (!spec) {
        return;
      }
      clearContent();
      var rooms = rectsOf(spec);
      bounds = measure(rooms);
      placeStudio();
      var accentFor = furnish(rooms);
      buildShell(rooms, accentFor, mode === 'walk' ? 'walk' : 'doll');
      if (mode === 'walk') {
        addCeilings(rooms);
      }
      refreshSr(spec);
      if (!orbit.ready) {
        orbit.target.set(bounds.cx, 0.45, bounds.cz);
        orbit.radius = clamp(Math.max(bounds.w, bounds.d) * 1.42, 8, 26);
        orbit.min = Math.max(4, orbit.radius * 0.38);
        orbit.max = orbit.radius * 2.1;
        over.x = bounds.cx;
        over.z = bounds.cz;
        over.span = clamp(Math.max(bounds.w, bounds.d) * 0.62, 3, 12);
        orbit.ready = true;
      } else {
        orbit.target.set(bounds.cx, 0.45, bounds.cz);
      }
      if (mode === 'walk' && (!walk.placed || blocked(walk.x, walk.z))) {
        var start = findStart(rooms);
        walk.x = start.x;
        walk.z = start.z;
        walk.placed = true;
      }
      applyLights();
      resize();
      canvas.setAttribute('aria-label', (spec.name || 'Homi House') + '. 3D cutaway of the home.');
    }

    function applyDoll() {
      if (cam.fov !== 34) {
        cam.fov = 34;
        cam.updateProjectionMatrix();
      }
      var t = orbit.target;
      cam.position.set(
        t.x + orbit.radius * Math.sin(orbit.phi) * Math.sin(orbit.theta),
        t.y + orbit.radius * Math.cos(orbit.phi),
        t.z + orbit.radius * Math.sin(orbit.phi) * Math.cos(orbit.theta)
      );
      cam.lookAt(t);
    }

    function applyWalk() {
      if (cam.fov !== 68) {
        cam.fov = 68;
        cam.updateProjectionMatrix();
      }
      cam.position.set(walk.x, EYE, walk.z);
      cam.rotation.order = 'YXZ';
      cam.rotation.y = walk.yaw;
      cam.rotation.x = walk.pitch;
      cam.rotation.z = 0;
    }

    function applyOver() {
      ortho.position.set(over.x, 30, over.z);
      ortho.lookAt(over.x, 0, over.z);
      ortho.up.set(0, 0, -1);
    }

    function activeCamera() {
      return mode === 'overhead' ? ortho : cam;
    }

    function setMode(next) {
      if (next !== 'dollhouse' && next !== 'walk' && next !== 'overhead') {
        return;
      }
      var wasWalk = mode === 'walk';
      mode = next;
      if (wasWalk !== (mode === 'walk') && spec) {
        rebuild();
      }
      stage.classList.toggle('is-walk', mode === 'walk');
      var labels = {
        dollhouse: 'Drag to orbit · scroll to zoom',
        walk: 'Drag to look · arrows to move',
        overhead: 'Drag to pan · scroll to zoom'
      };
      hint.textContent = labels[mode];
      Array.prototype.forEach.call(bar.querySelectorAll('button'), function (button) {
        var on = button.dataset.mode === mode;
        button.setAttribute('aria-pressed', on ? 'true' : 'false');
      });
      if (mode === 'walk' && spec && !walk.placed) {
        var start = findStart(rectsOf(spec));
        walk.x = start.x;
        walk.z = start.z;
        walk.yaw = 0;
        walk.pitch = -0.08;
        walk.placed = true;
      }
    }

    function ndc(event) {
      var rect = canvas.getBoundingClientRect();
      pointer.x = ((event.clientX - rect.left) / Math.max(1, rect.width)) * 2 - 1;
      pointer.y = -((event.clientY - rect.top) / Math.max(1, rect.height)) * 2 + 1;
    }

    function closestPick(event) {
      ndc(event);
      raycaster.setFromCamera(pointer, activeCamera());
      var hits = raycaster.intersectObjects(content.children, true);
      var i;
      for (i = 0; i < hits.length; i++) {
        var obj = hits[i].object;
        if (obj.material && obj.material.transparent && obj.material.opacity < 0.5) {
          continue;
        }
        while (obj) {
          if (obj.userData && obj.userData.pick) {
            return obj.userData.pick;
          }
          obj = obj.parent;
        }
        return null;
      }
      return null;
    }

    function typingTarget(event) {
      var target = event.target;
      if (!target || !target.tagName) {
        return false;
      }
      var tag = target.tagName;
      return tag === 'INPUT' || tag === 'TEXTAREA' || target.isContentEditable;
    }

    function onKey(event, down) {
      if (!el.isConnected || mode !== 'walk' || typingTarget(event)) {
        return;
      }
      var key = String(event.key || '').toLowerCase();
      var handled = true;
      if (key === 'w' || key === 'arrowup') {
        keys.forward = down;
      } else if (key === 's' || key === 'arrowdown') {
        keys.back = down;
      } else if (key === 'a' || key === 'arrowleft') {
        keys.left = down;
      } else if (key === 'd' || key === 'arrowright') {
        keys.right = down;
      } else {
        handled = false;
      }
      if (handled && down) {
        event.preventDefault();
      }
    }

    function tryMove(dx, dz) {
      if (!blocked(walk.x + dx, walk.z)) {
        walk.x += dx;
      }
      if (!blocked(walk.x, walk.z + dz)) {
        walk.z += dz;
      }
    }

    function stepWalk(dt) {
      var forward = (keys.forward || padState.forward ? 1 : 0) - (keys.back || padState.back ? 1 : 0);
      var strafe = (keys.right || padState.right ? 1 : 0) - (keys.left || padState.left ? 1 : 0);
      if (!forward && !strafe) {
        return;
      }
      var fx = -Math.sin(walk.yaw);
      var fz = -Math.cos(walk.yaw);
      var rx = -fz;
      var rz = fx;
      var mx = forward * fx + strafe * rx;
      var mz = forward * fz + strafe * rz;
      var len = Math.hypot(mx, mz) || 1;
      var speed = 1.45 * dt;
      tryMove((mx / len) * speed, (mz / len) * speed);
    }

    function pinchDistance() {
      var pts = Array.from(pointers.values());
      if (pts.length < 2) {
        return 0;
      }
      return Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
    }

    canvas.addEventListener('pointerdown', function (event) {
      if (event.button != null && event.button !== 0) {
        return;
      }
      canvas.setPointerCapture(event.pointerId);
      pointers.set(event.pointerId, { x: event.clientX, y: event.clientY });
      drag = {
        x: event.clientX,
        y: event.clientY,
        sx: event.clientX,
        sy: event.clientY
      };
      moved = false;
      lastPinch = pinchDistance();
      event.preventDefault();
    });
    canvas.addEventListener('pointermove', function (event) {
      if (pointers.has(event.pointerId)) {
        pointers.set(event.pointerId, { x: event.clientX, y: event.clientY });
      }
      var pick = closestPick(event);
      canvas.style.cursor = pick ? 'pointer' : 'grab';
      if (!drag) {
        return;
      }
      var dx = event.clientX - drag.x;
      var dy = event.clientY - drag.y;
      if (Math.hypot(event.clientX - drag.sx, event.clientY - drag.sy) > 6) {
        moved = true;
      }
      if (pointers.size >= 2) {
        var dist = pinchDistance();
        if (lastPinch && dist) {
          var scale = dist / lastPinch;
          if (mode === 'overhead') {
            over.span = clamp(over.span / scale, over.min, over.max);
            resize();
          } else if (mode === 'dollhouse') {
            orbit.radius = clamp(orbit.radius / scale, orbit.min, orbit.max);
          }
        }
        lastPinch = dist;
      } else if (mode === 'dollhouse') {
        orbit.theta -= dx * 0.0055;
        orbit.phi = clamp(orbit.phi - dy * 0.004, 0.28, 1.22);
      } else if (mode === 'walk') {
        walk.yaw -= dx * 0.005;
        walk.pitch = clamp(walk.pitch - dy * 0.004, -1.05, 1.05);
      } else {
        var wppX = (ortho.right - ortho.left) / Math.max(1, canvas.clientWidth);
        var wppY = (ortho.top - ortho.bottom) / Math.max(1, canvas.clientHeight);
        over.x -= dx * wppX;
        over.z += dy * wppY;
      }
      drag.x = event.clientX;
      drag.y = event.clientY;
    });
    function endPointer(event) {
      var wasDrag = drag;
      pointers.delete(event.pointerId);
      if (pointers.size < 2) {
        lastPinch = 0;
      }
      if (pointers.size === 0) {
        drag = null;
      }
      if (!wasDrag || moved || pointers.size) {
        return;
      }
      var pick = closestPick(event);
      if (!pick || !pick.id) {
        return;
      }
      if (pick.type === 'bed') {
        notify(hooks.onBed, pick.id);
      } else if (pick.type === 'add') {
        notify(hooks.onAddBed, pick.id);
      }
    }
    canvas.addEventListener('pointerup', endPointer);
    canvas.addEventListener('pointercancel', endPointer);
    canvas.addEventListener('wheel', function (event) {
      event.preventDefault();
      var delta = clamp(event.deltaY / 100, -1.4, 1.4);
      if (mode === 'overhead') {
        over.span = clamp(over.span * (1 + delta * 0.12), over.min, over.max);
        resize();
      } else if (mode === 'walk') {
        var fx = -Math.sin(walk.yaw);
        var fz = -Math.cos(walk.yaw);
        tryMove(-fx * delta * 0.35, -fz * delta * 0.35);
      } else {
        orbit.radius = clamp(orbit.radius * (1 + delta * 0.12), orbit.min, orbit.max);
      }
    }, { passive: false });
    canvas.addEventListener('webglcontextlost', function (event) {
      event.preventDefault();
      notify(hooks.onStatus, 'fallback');
    });
    function keyDown(event) {
      onKey(event, true);
    }
    function keyUp(event) {
      onKey(event, false);
    }
    window.addEventListener('keydown', keyDown);
    window.addEventListener('keyup', keyUp);

    function frame(now) {
      if (!alive) {
        return;
      }
      raf = window.requestAnimationFrame(frame);
      if (document.hidden || !el.isConnected) {
        last = now;
        return;
      }
      var dt = Math.min(0.05, last ? (now - last) / 1000 : 0.016);
      last = now;
      if (mode === 'walk') {
        stepWalk(dt);
        applyWalk();
      } else if (mode === 'overhead') {
        applyOver();
      } else {
        applyDoll();
      }
      renderer.render(scene, activeCamera());
    }

    var api = {
      setMode: function (next) {
        setMode(next);
      },
      update: function (json) {
        var next = null;
        try {
          next = typeof json === 'string' ? JSON.parse(json) : json;
        } catch (err) {
          next = null;
        }
        if (!next || !Array.isArray(next.rooms)) {
          notify(hooks.onStatus, 'fallback');
          return;
        }
        spec = next;
        try {
          rebuild();
        } catch (err) {
          notify(hooks.onStatus, 'fallback');
          return;
        }
        notify(hooks.onStatus, 'ready');
      },
      setHooks: function (next) {
        hooks = next;
      },
      dispose: function () {
        alive = false;
        window.cancelAnimationFrame(raf);
        window.removeEventListener('keydown', keyDown);
        window.removeEventListener('keyup', keyUp);
        observer.disconnect();
        clearContent();
        renderer.dispose();
        Object.keys(mats).forEach(function (key) {
          var value = mats[key];
          if (Array.isArray(value)) {
            value.forEach(function (material) {
              material.dispose();
            });
          } else if (value && value.dispose) {
            value.dispose();
          }
        });
        [texWood, texTile, texRug, texBedRug, texStudio].forEach(function (tex) {
          tex.dispose();
        });
        if (stage.parentNode) {
          stage.parentNode.removeChild(stage);
        }
      }
    };

    setMode('dollhouse');
    raf = window.requestAnimationFrame(frame);
    var initial = el._homiPendingJson || null;
    if (el._homiPendingJson) {
      delete el._homiPendingJson;
    }
    return {
      api: api,
      initial: initial
    };
  }

  window.homiziHouseApi = {
    mount: function (el, json, onBed, onAddBed, onStatus) {
      if (!el || el._homiDisposed) {
        return;
      }
      if (!hasWebGL()) {
        notify(onStatus, 'fallback');
        return;
      }
      if (el._homi) {
        el._homi.setHooks({ onBed: onBed, onAddBed: onAddBed, onStatus: onStatus });
        el._homi.update(el._homiPendingJson || json);
        if (el._homiPendingJson) {
          delete el._homiPendingJson;
        }
        return;
      }
      var created;
      try {
        created = createViewer(el, { onBed: onBed, onAddBed: onAddBed, onStatus: onStatus });
      } catch (err) {
        notify(onStatus, 'fallback');
        return;
      }
      if (!created) {
        return;
      }
      el._homi = created.api;
      created.api.update(created.initial || el._homiPendingJson || json);
      if (el._homiPendingJson) {
        delete el._homiPendingJson;
      }
    }
  };
})();
