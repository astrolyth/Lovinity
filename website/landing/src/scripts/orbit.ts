// Hero WebGL scene: the Lovinity two-ring mark as polished metal, with a glowing
// crescent in the overlap. Rings react to the pointer and split apart on scroll.
import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';

// Geometry ratios come from lovinity-mark.svg: ring r=56, centers 50 apart, crescent r=15 / 12.5.
const OFFSET = 25 / 56;

function crescentShape(): THREE.Shape {
  const r1 = 15 / 56, r2 = 12.5 / 56;
  const c2 = new THREE.Vector2(7 / 56, 5 / 56); // svg y-down → 3D y-up
  const d = c2.length();
  const a = (r1 * r1 - r2 * r2 + d * d) / (2 * d);
  const h = Math.sqrt(r1 * r1 - a * a);
  const dir = c2.clone().divideScalar(d);
  const p = dir.clone().multiplyScalar(a);
  const perp = new THREE.Vector2(-dir.y, dir.x);
  const i1 = p.clone().addScaledVector(perp, h);
  const i2 = p.clone().addScaledVector(perp, -h);
  const t1 = Math.atan2(i1.y, i1.x);
  let t2 = Math.atan2(i2.y, i2.x);
  if (t2 < t1) t2 += 2 * Math.PI;
  const s1 = Math.atan2(i1.y - c2.y, i1.x - c2.x);
  let s2 = Math.atan2(i2.y - c2.y, i2.x - c2.x);
  if (s2 < s1) s2 += 2 * Math.PI;
  const shape = new THREE.Shape();
  // outer arc: counter-clockwise from i1 to i2, the long way round, away from the cut-out
  shape.absarc(0, 0, r1, t1, t2, false);
  // inner arc: clockwise back from i2 to i1 along the cut-out circle (the side inside the outer circle)
  shape.absarc(c2.x, c2.y, r2, s2, s1, true);
  return shape;
}

function glowTexture(): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const g = c.getContext('2d')!;
  const grd = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  grd.addColorStop(0, 'rgba(255,255,255,1)');
  grd.addColorStop(0.35, 'rgba(255,255,255,.35)');
  grd.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grd;
  g.fillRect(0, 0, 128, 128);
  return new THREE.CanvasTexture(c);
}

const css = (name: string) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();

export function initOrbit(canvas: HTMLCanvasElement, getProgress: () => number) {
  let renderer: THREE.WebGLRenderer;
  try {
    renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'high-performance' });
  } catch {
    document.documentElement.classList.add('no-webgl');
    return { setTheme() {} };
  }
  const mobile = matchMedia('(max-width: 720px)').matches;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  renderer.setPixelRatio(Math.min(devicePixelRatio, mobile ? 1.5 : 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.outputColorSpace = THREE.SRGBColorSpace;

  const scene = new THREE.Scene();
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;

  const camera = new THREE.PerspectiveCamera(35, 1, 0.1, 100);
  camera.position.set(0, 0, 6.2);

  const root = new THREE.Group();
  scene.add(root);

  const ringGeo = new THREE.TorusGeometry(1, 0.062, 96, 320);
  const goldMat = new THREE.MeshPhysicalMaterial({ metalness: 1, roughness: 0.18, clearcoat: 1, clearcoatRoughness: 0.1, iridescence: 0.25 });
  const roseMat = goldMat.clone();
  // His: a plain, heavier band. Hers: a finer band carrying a solitaire.
  const BAND = 0.044;
  const you = new THREE.Mesh(ringGeo, goldMat);
  const spouse = new THREE.Mesh(new THREE.TorusGeometry(1, BAND, 64, 320), roseMat);
  root.add(you, spouse);

  // Solitaire, modelled on a real cathedral setting. The stone's axis is +Y (up, out of the band);
  // the band lies in the XY plane, so from the front we see the stone in profile, as on a hand.
  const head = new THREE.Group();
  head.position.y = 1 + BAND;
  spouse.add(head);

  // Round brilliant to standard proportions: table 57% of diameter, crown 15%, girdle 2%, pavilion 43%.
  const D = 0.5, R = D / 2, culet = 0.03;
  const girdle = culet + 0.43 * D;
  const brilliant = [
    [0.001, culet], [R * 0.52, culet + 0.43 * D * 0.5], [R, girdle], [R, girdle + 0.02 * D],
    [R * 0.8, girdle + 0.02 * D + 0.15 * D * 0.5], [R * 0.57, girdle + 0.02 * D + 0.15 * D], [0.001, girdle + 0.02 * D + 0.15 * D],
  ].map(([x, y]) => new THREE.Vector2(x, y));
  const tableY = brilliant[brilliant.length - 1].y;
  const gemMat = new THREE.MeshPhysicalMaterial({ color: 0xf4f8ff, metalness: 0, roughness: 0, transmission: 1, thickness: 0.6, ior: 2.42, dispersion: 5, specularIntensity: 1, clearcoat: 1, flatShading: true, envMapIntensity: 3 });
  const stone = new THREE.Mesh(new THREE.LatheGeometry(brilliant, 16), gemMat);
  head.add(stone);

  // Six claw prongs: rise from the basket, hug the pavilion, bend over the girdle, end in a rounded tip.
  const prongR = 0.014;
  for (let i = 0; i < 6; i++) {
    const a = (i / 6) * Math.PI * 2 + Math.PI / 6;
    const c = Math.cos(a), s = Math.sin(a);
    const at = (r: number, y: number) => new THREE.Vector3(c * r, y, s * r);
    const path = new THREE.CatmullRomCurve3([at(0.05, 0), at(R * 0.62, girdle * 0.55), at(R + prongR * 0.8, girdle + 0.005), at(R * 0.86, girdle + 0.05)]);
    head.add(new THREE.Mesh(new THREE.TubeGeometry(path, 24, prongR, 10), roseMat));
    const tip = new THREE.Mesh(new THREE.SphereGeometry(prongR * 1.45, 16, 12), roseMat);
    tip.position.copy(path.getPoint(1));
    head.add(tip);
  }

  // Basket: two gallery rails tying the prongs together under the stone.
  for (const [r, y] of [[R * 0.6, girdle * 0.55], [R * 0.25, girdle * 0.15]]) {
    const rail = new THREE.Mesh(new THREE.TorusGeometry(r, prongR * 0.85, 10, 48), roseMat);
    rail.rotation.x = Math.PI / 2;
    rail.position.y = y;
    head.add(rail);
  }

  // Cathedral shoulders: the band sweeps up on both sides into the basket.
  for (const side of [-1, 1]) {
    const t0 = 0.42; // where the shoulder leaves the band (radians from the top)
    const shoulder = new THREE.CatmullRomCurve3([
      new THREE.Vector3(side * Math.sin(t0), Math.cos(t0), 0),
      new THREE.Vector3(side * 0.24, 1.03, 0),
      new THREE.Vector3(side * 0.12, 1 + BAND + girdle * 0.35, 0),
      new THREE.Vector3(side * 0.05, 1 + BAND + 0.01, 0),
    ]);
    spouse.add(new THREE.Mesh(new THREE.TubeGeometry(shoulder, 40, BAND * 0.75, 12), roseMat));
  }

  const cresMat = new THREE.MeshPhysicalMaterial({ metalness: 0.9, roughness: 0.2, emissiveIntensity: 0.55 });
  const cres = new THREE.Mesh(
    new THREE.ExtrudeGeometry(crescentShape(), { depth: 0.05, bevelEnabled: true, bevelSize: 0.012, bevelThickness: 0.012, bevelSegments: 4, curveSegments: 48 }),
    cresMat,
  );
  cres.geometry.center();
  root.add(cres);

  const tex = glowTexture();
  const glowMat = new THREE.SpriteMaterial({ map: tex, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0.55 });
  const glow = new THREE.Sprite(glowMat);
  glow.scale.set(2.2, 2.2, 1);
  root.add(glow);

  const sparkMat = new THREE.SpriteMaterial({ map: tex, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0 });
  const spark = new THREE.Sprite(sparkMat);
  spark.position.set(0.06, tableY - 0.01, 0.1);
  head.add(spark);

  // dust: soft points orbiting the mark
  const N = mobile ? 380 : 900;
  const pos = new Float32Array(N * 3);
  for (let i = 0; i < N; i++) {
    const r = 1.6 + Math.random() * 3.2, th = Math.random() * Math.PI * 2, y = (Math.random() - 0.5) * 2.6;
    pos.set([Math.cos(th) * r, y, Math.sin(th) * r - 1], i * 3);
  }
  const dustGeo = new THREE.BufferGeometry();
  dustGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const dustMat = new THREE.PointsMaterial({ size: 0.035, map: tex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, opacity: 0.8 });
  const dust = new THREE.Points(dustGeo, dustMat);
  scene.add(dust);

  // colours follow the page theme; lerp towards targets so theme switches glide
  const target = { gold: new THREE.Color(), rose: new THREE.Color() };
  function setTheme() {
    target.gold.set(css('--accent') || '#F2C14E');
    target.rose.set(css('--partner') || '#E9A6A0');
  }
  setTheme();
  goldMat.color.copy(target.gold);
  roseMat.color.copy(target.rose);

  const pointer = { x: 0, y: 0, sx: 0, sy: 0 };
  addEventListener('pointermove', (e) => {
    pointer.x = (e.clientX / innerWidth) * 2 - 1;
    pointer.y = (e.clientY / innerHeight) * 2 - 1;
  }, { passive: true });

  function resize() {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    // pull back on narrow screens so both rings (~3.4 units wide) stay in frame
    // fit both rings across (~3.4 units) and the crowned ring's full height (~4.6 units incl. offset) so the stone stays in view
    const tanHalf = Math.tan((camera.fov * Math.PI) / 360);
    camera.position.z = Math.max(6.2, 3.4 / (2 * tanHalf * camera.aspect), 4.6 / (2 * tanHalf));
    camera.updateProjectionMatrix();
  }
  new ResizeObserver(resize).observe(canvas);
  resize();

  let visible = true;
  new IntersectionObserver(([e]) => (visible = e.isIntersecting)).observe(canvas);

  const clock = new THREE.Clock();
  let intro = reduce ? 1 : 0;
  function frame() {
    requestAnimationFrame(frame);
    if (!visible) return;
    const t = clock.getElapsedTime();
    intro = Math.min(1, intro + 0.006);
    const ease = 1 - Math.pow(1 - intro, 4);
    const p = getProgress(); // 0 → 1 across the pinned hero

    pointer.sx += (pointer.x - pointer.sx) * 0.05;
    pointer.sy += (pointer.y - pointer.sy) * 0.05;

    // intro: rings fly in from far apart and lock into the overlap; scroll pulls them apart again
    const split = (1 - ease) * 2.4 + p * 0.8;
    you.position.x = -OFFSET - split;
    spouse.position.x = OFFSET + split;
    you.rotation.set(Math.sin(t * 0.5) * 0.12 + (1 - ease) * 1.8, (1 - ease) * -2 + p * 0.9, 0);
    spouse.rotation.set(Math.cos(t * 0.45) * -0.12 - (1 - ease) * 1.8, (1 - ease) * 2 - p * 0.9, 0);
    cres.scale.setScalar(ease * (1 - p * 0.6) + 0.0001);
    cres.rotation.y = Math.sin(t * 0.8) * 0.35;
    // a short glint every few seconds, like light catching the stone
    const glint = Math.max(0, Math.sin(t * 1.7) ** 24);
    sparkMat.opacity = ease * (0.25 + glint * 0.75);
    spark.scale.setScalar(0.18 + glint * 0.22);    glowMat.opacity = Math.max(0, 0.5 * ease * (1 - p) + 0.08 * Math.sin(t * 2) * ease);

    root.rotation.y = pointer.sx * 0.45;
    root.rotation.x = pointer.sy * 0.3;
    root.position.y = 0.35 + p * 0.6;
    root.scale.setScalar(1 + p * 0.25);

    dust.rotation.y = t * 0.03 + pointer.sx * 0.1;
    dustMat.opacity = 0.7 * ease;

    goldMat.color.lerp(target.gold, 0.06);
    roseMat.color.lerp(target.rose, 0.06);
    cresMat.color.copy(goldMat.color);
    cresMat.emissive.copy(goldMat.color);
    glowMat.color.copy(goldMat.color);
    dustMat.color.copy(roseMat.color).lerp(goldMat.color, 0.5);
    renderer.render(scene, camera);
  }
  frame();
  return { setTheme };
}
