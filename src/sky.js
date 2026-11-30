// Sky, sun, clouds, image-based lighting, rain and lightning.
import * as THREE from 'three';
import { Sky } from 'three/addons/objects/Sky.js';
import * as TX from './textures.js';
import { mulberry32, damp } from './util.js';

// Height-aware fog: mist pools below eye level and thins out above it, so
// tree tops and ridge lines stand clear of the haze. Applies to all built-in materials.
THREE.ShaderChunk.fog_pars_vertex = '#ifdef USE_FOG\n varying float vFogDepth; varying float vFogH;\n#endif';
THREE.ShaderChunk.fog_vertex = '#ifdef USE_FOG\n vFogDepth = - mvPosition.z; vFogH = (modelMatrix * vec4(transformed, 1.0)).y - cameraPosition.y;\n#endif';
THREE.ShaderChunk.fog_pars_fragment = '#ifdef USE_FOG\n uniform vec3 fogColor; varying float vFogDepth; varying float vFogH;\n #ifdef FOG_EXP2\n uniform float fogDensity;\n #else\n uniform float fogNear; uniform float fogFar;\n #endif\n#endif';
THREE.ShaderChunk.fog_fragment = `#ifdef USE_FOG
  #ifdef FOG_EXP2
    float fogFactor = 1.0 - exp(-fogDensity * fogDensity * vFogDepth * vFogDepth);
  #else
    float fogFactor = smoothstep(fogNear, fogFar, vFogDepth);
  #endif
  fogFactor = 1.0 - pow(1.0 - fogFactor, clamp(exp(-vFogH * 0.03), 0.3, 2.6));
  gl_FragColor.rgb = mix(gl_FragColor.rgb, fogColor, fogFactor);
#endif`;

const CLOUD_VS = `
varying vec3 vDir;
void main(){
  vDir = position;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  gl_Position.z = gl_Position.w * 0.99995;
}`;

const CLOUD_FS = `
varying vec3 vDir;
uniform vec3 uSunDir, uSunCol, uLit, uDark;
uniform float uCover, uSharp, uAlpha, uTime, uScale, uFlash;
uniform vec2 uOffset;
float hash(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p){ float a = 0.5, s = 0.0; for (int i = 0; i < OCT; i++){ s += a * vnoise(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
void main(){
  vec3 d = normalize(vDir);
  if (d.y < 0.012) discard;
  vec2 p = d.xz / (d.y + 0.09) * uScale + uOffset + vec2(uTime * 0.006, uTime * 0.0025);
  float n = fbm(p);
  float dens = smoothstep(uCover + 0.5, uCover + 0.5 + uSharp, n);
  vec2 sd = normalize(uSunDir.xz + vec2(1e-4)) * 0.16;
  float n2 = fbm(p + sd);
  float shade = clamp((n - n2) * 3.2 + 0.55, 0.0, 1.0);
  vec3 col = mix(uDark, uLit, shade);
  float sunAmt = pow(max(dot(d, uSunDir), 0.0), 10.0);
  col += uSunCol * sunAmt * (1.0 - dens * 0.55);
  col += vec3(0.7, 0.8, 1.0) * uFlash * (0.4 + 0.6 * n);
  float a = dens * uAlpha * smoothstep(0.012, 0.2, d.y);
  gl_FragColor = vec4(col, a);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}`;

const NIGHT_FS = `
varying vec3 vDir;
uniform vec3 uZenith, uHorizon, uGlow; uniform float uFlash;
void main(){
  vec3 d = normalize(vDir);
  float h = max(d.y, 0.0);
  vec3 col = mix(uHorizon, uZenith, smoothstep(0.0, 0.55, h));
  col += uGlow * exp(-h * 7.0);
  col += vec3(0.5, 0.6, 0.9) * uFlash * 0.5;
  gl_FragColor = vec4(col, 1.0);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}`;

const RAIN_VS = `
attribute vec3 aSeed; attribute float aEnd;
uniform vec3 uCam, uVel; uniform float uTime;
varying float vA;
void main(){
  vec3 B = vec3(46.0, 26.0, 70.0);
  vec3 p = aSeed * B + vec3(0.0, -uTime * 24.0, 0.0);
  p = mod(p - uCam, B) - B * 0.5 + uCam;
  vec3 streak = (vec3(1.6, -24.0, 0.0) - uVel) * 0.022;
  p -= streak * aEnd;
  vec4 mv = modelViewMatrix * vec4(p, 1.0);
  vA = (1.0 - aEnd) * smoothstep(34.0, 6.0, -mv.z) * 0.9 + 0.08;
  gl_Position = projectionMatrix * mv;
}`;
const RAIN_FS = `
varying float vA; uniform vec3 uColor;
void main(){ gl_FragColor = vec4(uColor * vA, vA); }`;

export class Atmosphere {
  constructor(def, renderer, scene, quality, groundColor) {
    this.def = def; this.scene = scene;
    this.group = new THREE.Group(); scene.add(this.group);
    const el = def.sky.elev * Math.PI / 180, az = def.sky.azim * Math.PI / 180;
    this.sunDir = new THREE.Vector3(Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el));
    this.flash = 0; this.nextFlash = 6 + Math.random() * 8; this.onThunder = null;
    this.owned = [];

    const envScene = new THREE.Scene();
    if (def.sky.type === 'day') {
      const sky = this.sky = new Sky(); sky.scale.setScalar(5000);
      const u = sky.material.uniforms;
      u.turbidity.value = def.sky.turbidity; u.rayleigh.value = def.sky.rayleigh;
      u.mieCoefficient.value = def.sky.mie; u.mieDirectionalG.value = def.sky.mieG;
      u.sunPosition.value.copy(this.sunDir);
      sky.material.fog = false; sky.renderOrder = -10; sky.frustumCulled = false;
      this.group.add(sky);
      const s2 = new Sky(); s2.scale.setScalar(900);
      for (const k of ['turbidity', 'rayleigh', 'mieCoefficient', 'mieDirectionalG']) s2.material.uniforms[k].value = u[k].value;
      s2.material.uniforms.sunPosition.value.copy(this.sunDir);
      envScene.add(s2); this.owned.push(sky.material, sky.geometry, s2.material, s2.geometry);
    } else {
      const mat = new THREE.ShaderMaterial({
        vertexShader: CLOUD_VS, fragmentShader: NIGHT_FS, side: THREE.BackSide, depthWrite: false, fog: false,
        uniforms: { uZenith: { value: new THREE.Color(def.sky.zenith) }, uHorizon: { value: new THREE.Color(def.sky.horizon) }, uGlow: { value: new THREE.Color(def.sky.glow) }, uFlash: { value: 0 } },
      });
      const dome = this.sky = new THREE.Mesh(new THREE.SphereGeometry(3000, 24, 12), mat);
      dome.renderOrder = -10; dome.frustumCulled = false; this.group.add(dome);
      const d2 = new THREE.Mesh(dome.geometry, mat); d2.scale.setScalar(0.3); envScene.add(d2);
      // neon panels so wet asphalt and paint have something colourful to reflect
      const r = mulberry32(def.seed), cols = [0xff2d95, 0x22e6ff, 0xffb020, 0x9b5cff, 0x3dff7a, 0xff4b2b, 0xffd9a0];
      for (let i = 0; i < 46; i++) {
        const a = r() * 6.283, y = 6 + r() * 120, w = 30 + r() * 90, m = new THREE.MeshBasicMaterial({ color: cols[(r() * cols.length) | 0], side: THREE.DoubleSide });
        m.color.multiplyScalar(1.5 + r() * 3.5);
        const q = new THREE.Mesh(new THREE.PlaneGeometry(w, 8 + r() * 26), m);
        q.position.set(Math.sin(a) * 500, y, Math.cos(a) * 500); q.lookAt(0, y, 0); envScene.add(q); this.owned.push(m, q.geometry);
      }
      this.owned.push(mat, dome.geometry);
    }
    const gm = new THREE.MeshBasicMaterial({ color: groundColor });
    const ground = new THREE.Mesh(new THREE.CircleGeometry(880, 24), gm); ground.rotation.x = -Math.PI / 2; ground.position.y = -6;
    envScene.add(ground);
    const pm = new THREE.PMREMGenerator(renderer);
    this.env = pm.fromScene(envScene, 0.015, 0.5, 3000);
    pm.dispose(); gm.dispose(); ground.geometry.dispose();
    scene.environment = this.env.texture; scene.environmentIntensity = def.envI;
    scene.fog = new THREE.Fog(new THREE.Color(def.fog.color), def.fog.near, def.fog.far);
    scene.background = null;

    // clouds
    const c = def.clouds;
    this.cloudMat = new THREE.ShaderMaterial({
      vertexShader: CLOUD_VS, fragmentShader: CLOUD_FS, defines: { OCT: quality.cloudOct }, transparent: true, depthWrite: false, side: THREE.BackSide, fog: false,
      uniforms: {
        uSunDir: { value: this.sunDir }, uSunCol: { value: new THREE.Color(def.sun.color).multiplyScalar(def.night ? 0 : 1.6) },
        uLit: { value: new THREE.Color(c.lit).multiplyScalar(def.night ? 1 : 1.9) }, uDark: { value: new THREE.Color(c.dark).multiplyScalar(def.night ? 1 : 1.2) },
        uCover: { value: c.cover }, uSharp: { value: c.sharp }, uAlpha: { value: c.alpha }, uTime: { value: 0 }, uScale: { value: c.scale }, uFlash: { value: 0 }, uOffset: { value: new THREE.Vector2() },
      },
    });
    const cd = this.clouds = new THREE.Mesh(new THREE.SphereGeometry(3000, 32, 12, 0, Math.PI * 2, 0, Math.PI / 2), this.cloudMat);
    cd.renderOrder = -9; cd.frustumCulled = false; this.group.add(cd);
    this.owned.push(this.cloudMat, cd.geometry);

    // horizon backdrop
    if (def.backdrop || def.city) {
      const t = def.city ? TX.skyline(def.seed) : TX.backdrop(def.backdrop, def.seed, def.biome === 'desert' ? 'mesa' : 'ridge');
      t.repeat.x = def.city ? 3 : 2;
      const m = new THREE.MeshBasicMaterial({ map: t, transparent: true, depthWrite: false, fog: false, side: THREE.BackSide });
      if (def.city) m.color.setRGB(0.9, 0.9, 0.9);
      const hgt = def.city ? 520 : 760;
      const b = this.backdrop = new THREE.Mesh(new THREE.CylinderGeometry(4200, 4200, hgt, 64, 1, true), m);
      b.renderOrder = -8; b.frustumCulled = false; this.backH = hgt; this.group.add(b);
      this.owned.push(t, m, b.geometry);
    }

    // lights
    const sun = this.sun = new THREE.DirectionalLight(new THREE.Color(def.sun.color), def.sun.intensity);
    scene.add(sun, sun.target);
    if (quality.shadow && !def.night) {
      sun.castShadow = true;
      const sc = sun.shadow.camera; sc.left = -75; sc.right = 75; sc.top = 75; sc.bottom = -75; sc.near = 1; sc.far = 520;
      sun.shadow.mapSize.set(quality.shadow, quality.shadow); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.06;
    }
    if (def.night) {
      this.hemi = new THREE.HemisphereLight(0x8a7ab8, 0x4a3a30, 1.1); scene.add(this.hemi);
      this.bolt = new THREE.DirectionalLight(0xcfd8ff, 0); this.bolt.position.set(0.3, 1, 0.2); scene.add(this.bolt);
    }

    // rain
    if (def.rain) {
      const N = quality.rain, seed = new Float32Array(N * 6), end = new Float32Array(N * 2), r = mulberry32(8);
      for (let i = 0; i < N; i++) { const a = r(), b = r(), cc = r(); seed.set([a, b, cc, a, b, cc], i * 6); end[i * 2] = 0; end[i * 2 + 1] = 1; }
      const g = new THREE.BufferGeometry();
      g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(N * 6), 3));
      g.setAttribute('aSeed', new THREE.BufferAttribute(seed, 3)); g.setAttribute('aEnd', new THREE.BufferAttribute(end, 1));
      this.rainMat = new THREE.ShaderMaterial({
        vertexShader: RAIN_VS, fragmentShader: RAIN_FS, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false,
        uniforms: { uCam: { value: new THREE.Vector3() }, uVel: { value: new THREE.Vector3() }, uTime: { value: 0 }, uColor: { value: new THREE.Color(0.55, 0.62, 0.78) } },
      });
      const rain = this.rain = new THREE.LineSegments(g, this.rainMat); rain.frustumCulled = false; rain.renderOrder = 5;
      this.group.add(rain); this.owned.push(g, this.rainMat);
    }
    this._prev = new THREE.Vector3(); this._vel = new THREE.Vector3(); this._first = true;
  }

  update(cam, dt, time, focus) {
    const p = cam.position;
    this.sky.position.copy(p); this.clouds.position.copy(p);
    this.cloudMat.uniforms.uTime.value = time;
    this.cloudMat.uniforms.uOffset.value.set(p.x / 9000, p.z / 9000);
    if (this.backdrop) this.backdrop.position.set(p.x, p.y + this.backH / 2 - (this.def.city ? 40 : 110), p.z);
    // keep the shadow frustum centred ahead of the rider, snapped to reduce shimmer
    const fx = Math.round(focus.x / 4) * 4, fy = Math.round(focus.y / 4) * 4, fz = Math.round(focus.z / 4) * 4;
    this.sun.target.position.set(fx, fy, fz);
    this.sun.position.set(fx + this.sunDir.x * 260, fy + this.sunDir.y * 260, fz + this.sunDir.z * 260);
    if (this.rain) {
      if (this._first) { this._prev.copy(p); this._first = false; }
      if (dt > 0) { this._vel.copy(p).sub(this._prev).divideScalar(dt); this._prev.copy(p); }
      const u = this.rainMat.uniforms; u.uCam.value.copy(p); u.uVel.value.copy(this._vel); u.uTime.value = time;
    }
    if (this.bolt) {
      this.nextFlash -= dt;
      if (this.nextFlash <= 0) { this.nextFlash = 7 + Math.random() * 14; this.flash = 1; this.flick = 0; if (this.onThunder) this.onThunder(); }
      if (this.flash > 0) {
        this.flick += dt;
        const f = this.flash * (0.55 + 0.45 * Math.sin(this.flick * 70)) * (this.flick < 0.12 || this.flick > 0.2 ? 1 : 0.2);
        this.flash = damp(this.flash, 0, 4.5, dt); if (this.flash < 0.01) this.flash = 0;
        this.bolt.intensity = f * 5; this.cloudMat.uniforms.uFlash.value = f * 2.2; this.sky.material.uniforms.uFlash.value = f * 0.4;
        this.scene.environmentIntensity = this.def.envI * (1 + f * 2);
      }
    }
  }

  dispose() {
    this.env.dispose();
    for (const o of this.owned) o.dispose();
    if (this.sun.shadow.map) this.sun.shadow.map.dispose();
  }
}
