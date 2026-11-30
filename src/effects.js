// Particles (dust, smoke, sparks, spray, flame) and the post-processing chain.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';

const P_VS = `
attribute vec4 aColor; attribute float aSize;
uniform float uScale;
varying vec4 vColor;
void main(){
  vColor = aColor;
  vec4 mv = modelViewMatrix * vec4(position, 1.0);
  gl_PointSize = min(aSize * uScale / max(-mv.z, 0.1), 220.0);
  gl_Position = projectionMatrix * mv;
}`;
const P_FS = `
varying vec4 vColor;
void main(){
  float d = length(gl_PointCoord - 0.5);
  float a = smoothstep(0.5, SOFT, d) * vColor.a;
  if (a < 0.004) discard;
  gl_FragColor = vec4(vColor.rgb, a);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}`;

class Pool {
  constructor(scene, max, additive) {
    this.max = max; this.n = 0; this.additive = additive;
    this.pos = new Float32Array(max * 3); this.col = new Float32Array(max * 4); this.size = new Float32Array(max);
    this.vel = new Float32Array(max * 3); this.life = new Float32Array(max); this.maxLife = new Float32Array(max);
    this.s0 = new Float32Array(max); this.s1 = new Float32Array(max); this.a0 = new Float32Array(max);
    this.grav = new Float32Array(max); this.drag = new Float32Array(max); this.rgb = new Float32Array(max * 3);
    const g = this.geo = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('aColor', new THREE.BufferAttribute(this.col, 4).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('aSize', new THREE.BufferAttribute(this.size, 1).setUsage(THREE.DynamicDrawUsage));
    this.mat = new THREE.ShaderMaterial({
      vertexShader: P_VS, fragmentShader: P_FS, transparent: true, depthWrite: false, fog: false,
      defines: { SOFT: additive ? '0.0' : '0.12' },
      blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending, uniforms: { uScale: { value: 600 } },
    });
    this.points = new THREE.Points(g, this.mat); this.points.frustumCulled = false; this.points.renderOrder = additive ? 7 : 6;
    scene.add(this.points);
  }
  emit(x, y, z, vx, vy, vz, life, s0, s1, r, g, b, a, grav, drag) {
    let i = this.n;
    if (i >= this.max) { i = (Math.random() * this.max) | 0; } else this.n++;
    this.pos[i * 3] = x; this.pos[i * 3 + 1] = y; this.pos[i * 3 + 2] = z;
    this.vel[i * 3] = vx; this.vel[i * 3 + 1] = vy; this.vel[i * 3 + 2] = vz;
    this.life[i] = life; this.maxLife[i] = life; this.s0[i] = s0; this.s1[i] = s1; this.a0[i] = a;
    this.rgb[i * 3] = r; this.rgb[i * 3 + 1] = g; this.rgb[i * 3 + 2] = b; this.grav[i] = grav; this.drag[i] = drag;
  }
  update(dt, groundFn) {
    let i = 0;
    const { pos, vel, life, maxLife, col, size, rgb } = this;
    while (i < this.n) {
      life[i] -= dt;
      if (life[i] <= 0) {
        const l = --this.n;
        if (i !== l) {
          for (let k = 0; k < 3; k++) { pos[i * 3 + k] = pos[l * 3 + k]; vel[i * 3 + k] = vel[l * 3 + k]; rgb[i * 3 + k] = rgb[l * 3 + k]; }
          life[i] = life[l]; maxLife[i] = maxLife[l]; this.s0[i] = this.s0[l]; this.s1[i] = this.s1[l]; this.a0[i] = this.a0[l]; this.grav[i] = this.grav[l]; this.drag[i] = this.drag[l];
        }
        continue;
      }
      const dr = Math.exp(-this.drag[i] * dt);
      vel[i * 3] *= dr; vel[i * 3 + 1] = vel[i * 3 + 1] * dr - this.grav[i] * dt; vel[i * 3 + 2] *= dr;
      pos[i * 3] += vel[i * 3] * dt; pos[i * 3 + 1] += vel[i * 3 + 1] * dt; pos[i * 3 + 2] += vel[i * 3 + 2] * dt;
      const t = 1 - life[i] / maxLife[i];
      size[i] = this.s0[i] + (this.s1[i] - this.s0[i]) * t;
      const fade = this.additive ? (1 - t) : Math.min(1, t * 8) * (1 - t) * (1 - t);
      col[i * 4] = rgb[i * 3]; col[i * 4 + 1] = rgb[i * 3 + 1]; col[i * 4 + 2] = rgb[i * 3 + 2]; col[i * 4 + 3] = this.a0[i] * fade;
      i++;
    }
    const g = this.geo;
    g.attributes.position.needsUpdate = true; g.attributes.aColor.needsUpdate = true; g.attributes.aSize.needsUpdate = true;
    g.setDrawRange(0, this.n);
  }
}

export class Particles {
  constructor(scene, quality, dustHex, night) {
    this.soft = new Pool(scene, quality.particles, false);
    this.add = new Pool(scene, quality.particles, true);
    const c = new THREE.Color(dustHex); this.dust = [c.r, c.g, c.b];
    this.k = night ? 0.22 : 1.0;   // unlit smoke is darker at night
  }
  setScale(h, fov) { const s = h / (2 * Math.tan(fov * Math.PI / 360)); this.soft.mat.uniforms.uScale.value = s; this.add.mat.uniforms.uScale.value = s; }
  update(dt) { this.soft.update(dt); this.add.update(dt); }
  clear() { this.soft.n = 0; this.add.n = 0; }

  dustPuff(x, y, z, vx, vz, amt = 1) {
    const d = this.dust, k = this.k * (0.75 + Math.random() * 0.4);
    this.soft.emit(x + (Math.random() - 0.5) * 0.5, y + 0.15, z + (Math.random() - 0.5) * 0.5, vx * 0.25 + (Math.random() - 0.5) * 2, 1 + Math.random() * 1.8, vz * 0.25 + (Math.random() - 0.5) * 2,
      0.9 + Math.random() * 0.7, 0.5, 3.2 + Math.random() * 2, d[0] * k, d[1] * k, d[2] * k, 0.5 * amt, -0.4, 1.4);
  }
  smoke(x, y, z, vx, vz, g = 0.75, a = 0.35) {
    const k = this.k * g;
    this.soft.emit(x, y + 0.1, z, vx * 0.3 + (Math.random() - 0.5), 0.8 + Math.random(), vz * 0.3 + (Math.random() - 0.5), 0.8 + Math.random() * 0.5, 0.35, 2.4, k, k, k, a, -0.6, 1.2);
  }
  spray(x, y, z, vx, vz) {
    const k = this.k * 2.6;
    this.soft.emit(x + (Math.random() - 0.5) * 0.4, y + 0.1, z, vx * 0.45 + (Math.random() - 0.5) * 1.5, 1.2 + Math.random() * 2, vz * 0.45 + (Math.random() - 0.5) * 1.5,
      0.5 + Math.random() * 0.4, 0.3, 2.6, k * 0.8, k * 0.86, k, 0.2, 2, 1.6);
  }
  sparks(x, y, z, vx, vy, vz, n = 12, spread = 6) {
    for (let i = 0; i < n; i++) {
      const h = 2.2 + Math.random() * 3.5;
      this.add.emit(x, y, z, vx + (Math.random() - 0.5) * spread, vy + Math.random() * spread * 0.6, vz + (Math.random() - 0.5) * spread,
        0.25 + Math.random() * 0.55, 0.16, 0.05, h, h * (0.35 + Math.random() * 0.3), h * 0.08, 1, 14, 0.6);
    }
  }
  flash(x, y, z, size = 1.6, r = 3, g = 2.6, b = 2) {
    this.add.emit(x, y, z, 0, 0, 0, 0.11, size, size * 0.3, r, g, b, 0.9, 0, 0);
  }
  flame(x, y, z, vx, vy, vz) {
    this.add.emit(x, y, z, vx + (Math.random() - 0.5), vy + (Math.random() - 0.5), vz + (Math.random() - 0.5), 0.1 + Math.random() * 0.1, 0.42, 0.06, 1.2, 2.2, 6, 0.9, 0, 0);
    this.add.emit(x, y, z, vx, vy, vz, 0.07, 0.3, 0.1, 5, 2.6, 0.5, 0.8, 0, 0);
  }
  debris(x, y, z, vx, vz) {
    for (let i = 0; i < 6; i++) this.soft.emit(x, y + 0.3, z, vx * 0.5 + (Math.random() - 0.5) * 8, 2 + Math.random() * 5, vz * 0.5 + (Math.random() - 0.5) * 8, 0.8 + Math.random() * 0.6, 0.14, 0.1, 0.04, 0.04, 0.04, 1, 16, 0.2);
  }
}

// --------------------------------------------------------- post-processing
const FinalShader = {
  uniforms: {
    tDiffuse: { value: null }, uBlur: { value: 0 }, uAspect: { value: 1 }, uTime: { value: 0 }, uVignette: { value: 0.9 },
    uCA: { value: 0.0008 }, uGrain: { value: 0.035 }, uHit: { value: 0 }, uTint: { value: new THREE.Vector3(1, 1, 1) }, uSat: { value: 1 },
    uSun: { value: new THREE.Vector3(0.5, 0.5, 0) }, uSunCol: { value: new THREE.Vector3(1, 0.8, 0.6) }, uCenter: { value: new THREE.Vector2(0.5, 0.52) }, uFade: { value: 1 }, uLens: { value: 0 },
  },
  vertexShader: `varying vec2 vUv0; void main(){ vUv0 = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }`,
  fragmentShader: `
    uniform sampler2D tDiffuse; uniform float uBlur, uAspect, uTime, uVignette, uCA, uGrain, uHit, uSat, uFade, uLens;
    uniform vec3 uTint, uSun, uSunCol; uniform vec2 uCenter;
    varying vec2 vUv0;
    float hash(vec2 p){ p = fract(p * vec2(443.897, 441.423)); p += dot(p, p.yx + 19.19); return fract((p.x + p.y) * p.x); }
    // Raindrops on the lens: each cell of two grids may hold a drop that swells, slides and refracts the scene.
    vec2 lensRain(vec2 uv, out float hl) {
      vec2 off = vec2(0.0); hl = 0.0;
      for (int k = 0; k < 2; k++) {
        float sc = k == 0 ? 6.0 : 11.0;
        vec2 g = uv * vec2(sc * uAspect, sc) + float(k) * 3.7, id = floor(g), f = fract(g) - 0.5;
        float h1 = hash(id + float(k) * 17.0), h2 = hash(id * 1.7 + 3.1);
        float life = fract(uTime * (0.07 + h1 * 0.1) + h2);
        float r = (0.07 + 0.12 * h1) * smoothstep(0.0, 0.06, life) * (1.0 - smoothstep(0.7, 1.0, life)) * step(0.7, h2);
        vec2 c = vec2(h1 - 0.5, h2 - 0.5) * 0.5 - vec2(0.0, life * life * 0.3 * h1);
        vec2 d = f - c; float dist = length(d);
        if (dist < r) {
          float e = 1.0 - dist / r;
          off -= d * e * 0.5 / sc;
          hl += smoothstep(r * 0.45, r * 0.1, length(d - vec2(-0.3, 0.32) * r)) * 0.35;
        }
      }
      return off;
    }
    void main(){
      float lensHl = 0.0;
      vec2 vUv = vUv0;
      if (uLens > 0.0) vUv += lensRain(vUv0, lensHl) * uLens;
      vec2 dir = vUv - uCenter;
      float dist = length(dir * vec2(uAspect, 1.0));
      vec3 col = vec3(0.0);
      #if TAPS > 1
        float amt = uBlur * smoothstep(0.1, 0.85, dist);
        float jit = hash(vUv * 917.0 + uTime) / float(TAPS);
        float tw = 0.0;
        for (int i = 0; i < TAPS; i++) {
          float t = float(i) / float(TAPS) + jit;
          float w = 1.0 - t * 0.6;
          col += texture2D(tDiffuse, vUv - dir * amt * t).rgb * w; tw += w;
        }
        col /= tw;
      #else
        col = texture2D(tDiffuse, vUv).rgb;
      #endif
      float ca = uCA * dist * dist + uHit * 0.006;
      col.r = mix(col.r, texture2D(tDiffuse, vUv - dir * ca * 2.0).r, 0.6);
      col.b = mix(col.b, texture2D(tDiffuse, vUv + dir * ca * 2.0).b, 0.6);
      // sun glare with a cheap occlusion test: is the sun's own pixel bright?
      if (uSun.z > 0.001) {
        vec3 sc = texture2D(tDiffuse, clamp(uSun.xy, 0.002, 0.998)).rgb;
        float vis = smoothstep(1.5, 9.0, dot(sc, vec3(0.3333))) * uSun.z;
        vec2 sd = (vUv - uSun.xy) * vec2(uAspect, 1.0);
        float r2 = dot(sd, sd);
        float g = exp(-r2 * 5.0) * 0.5 + exp(-r2 * 60.0) * 0.9 + exp(-abs(sd.y) * 46.0 - abs(sd.x) * 2.2) * 0.45;
        col += uSunCol * g * vis;
      }
      col += lensHl * uLens * (dot(col, vec3(0.3333)) * 0.5 + 0.03);
      float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
      col = mix(vec3(l), col, uSat) * uTint;
      col *= mix(1.0, smoothstep(1.3, 0.3, dist), uVignette);
      col = mix(col, vec3(0.9, 0.03, 0.0) * (l * 1.5 + 0.25), uHit * 0.75 * smoothstep(0.45, 1.15, dist));
      col += (hash(vUv * 613.0 + fract(uTime) * 31.0) - 0.5) * uGrain * (l * 0.8 + 0.06);
      gl_FragColor = vec4(max(col, 0.0) * uFade, 1.0);
    }`,
};

export class PostFX {
  constructor(renderer, quality) {
    this.renderer = renderer; this.q = quality; this.enabled = quality.post;
    if (!this.enabled) return;
    const size = renderer.getDrawingBufferSize(new THREE.Vector2());
    // HDR buffers need a float colour-buffer extension; fall back to 8-bit where it is missing
    const hdr = renderer.extensions.has('EXT_color_buffer_half_float') || renderer.extensions.has('EXT_color_buffer_float');
    const rt = new THREE.WebGLRenderTarget(size.x, size.y, { type: hdr ? THREE.HalfFloatType : THREE.UnsignedByteType, samples: quality.msaa });
    this.composer = new EffectComposer(renderer, rt);
    this.renderPass = new RenderPass(new THREE.Scene(), new THREE.PerspectiveCamera());
    this.composer.addPass(this.renderPass);
    this.bloom = new UnrealBloomPass(new THREE.Vector2(size.x / 2, size.y / 2), 0.5, 0.6, 0.9);
    this.composer.addPass(this.bloom);
    this.final = new ShaderPass({ ...FinalShader, defines: { TAPS: quality.blurTaps } });
    this.composer.addPass(this.final);
    this.composer.addPass(new OutputPass());
    this.u = this.final.uniforms;
  }
  setScene(scene, camera, def) {
    if (!this.enabled) return;
    this.renderPass.scene = scene; this.renderPass.camera = camera;
    this.bloom.strength = def.bloom[0]; this.bloom.radius = def.bloom[1]; this.bloom.threshold = def.bloom[2];
    this.u.uTint.value.set(...def.grade.tint); this.u.uSat.value = def.grade.sat;
    const c = new THREE.Color(def.sun.color); this.u.uSunCol.value.set(c.r, c.g, c.b).multiplyScalar(def.glare);
    this.glare = def.glare; this.u.uLens.value = def.rain ? 1 : 0;
  }
  setSize(w, h, pr) {
    if (!this.enabled) return;
    this.composer.setPixelRatio(pr); this.composer.setSize(w, h);
    this.u.uAspect.value = w / h;
  }
  render(scene, camera) {
    if (this.enabled) this.composer.render(); else this.renderer.render(scene, camera);
  }
  dispose() { if (this.enabled) { this.composer.dispose(); this.bloom.dispose(); } }
}
