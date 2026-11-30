// A field of grass tufts that follows the camera. Each tuft is placed in the
// vertex shader: it wraps around the rider, reads the terrain height from a
// data texture, and disappears on the road and under the sea.
import * as THREE from 'three';
import * as TX from './textures.js';
import { mulberry32 } from './util.js';

const TINT = { coast: [1.5, 1.36, 0.92], forest: [1.05, 1.22, 0.88], desert: [1.35, 1.14, 0.82] };
const DENSITY = { coast: 1, forest: 1, desert: 0.4 };
const SIZE = { coast: 0.8, forest: 0.95, desert: 0.5 };

export class Grass {
  constructor(track, atlas, count, timeU) {
    const def = track.def;
    this.patch = def.biome === 'desert' ? 110 : 84;
    const q = TX.VEG_CELLS[10], u0 = (q.x + 4) / 1024, u1 = (q.x + q.w - 4) / 1024, v1 = 1 - (q.y + 4) / 1024, v0 = 1 - (q.y + q.h - 4) / 1024;
    const pos = [], uv = [], idx = [];
    for (let k = 0; k < 2; k++) {
      const c = Math.cos(k * Math.PI / 2) * 0.5, s = Math.sin(k * Math.PI / 2) * 0.5, b = k * 4;
      pos.push(-c, 0, -s, c, 0, s, c, 1, s, -c, 1, -s); uv.push(u0, v0, u1, v0, u1, v1, u0, v1); idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
    }
    const g = this.geo = new THREE.InstancedBufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(new Array(24).fill(0).map((_, i) => (i % 3 === 1 ? 1 : 0)), 3));
    g.setIndex(idx);
    const seed = new Float32Array(count * 3), r = mulberry32(def.seed + 77);
    for (let i = 0; i < count * 3; i++) seed[i] = r();
    g.setAttribute('aSeed', new THREE.InstancedBufferAttribute(seed, 3));
    g.instanceCount = Math.round(count * (DENSITY[def.biome] || 1));

    this.tex = track.heightTexture();
    const U = this.u = {
      uTime: timeU, uCentre: { value: new THREE.Vector2() }, uH: { value: this.tex },
      uGrid: { value: new THREE.Vector4(track.gx0, track.gz0, track.cell, 0) }, uGridMax: { value: new THREE.Vector2(track.gw - 2, track.gh - 2) },
      uPatch: { value: this.patch }, uSize: { value: SIZE[def.biome] || 0.8 }, uSea: { value: def.sea ? 2.4 : -1e4 },
      uTint: { value: new THREE.Vector3(...(TINT[def.biome] || [1, 1, 1])) },
    };
    const m = this.mat = new THREE.MeshLambertMaterial({ map: atlas, alphaTest: 0.4, side: THREE.DoubleSide });
    m.onBeforeCompile = (sh) => {
      Object.assign(sh.uniforms, U);
      sh.vertexShader = `
        attribute vec3 aSeed;
        uniform float uTime, uPatch, uSize, uSea; uniform vec2 uCentre, uGridMax; uniform vec4 uGrid; uniform vec3 uTint; uniform sampler2D uH;
        varying vec3 vTint;
      ` + sh.vertexShader
        .replace('#include <beginnormal_vertex>', 'vec3 objectNormal = vec3(0.0, 1.0, 0.0);')
        .replace('#include <uv_vertex>', '#include <uv_vertex>\n vMapUv.x += step(0.5, fract(aSeed.z * 7.31)) * 0.25;')
        .replace('#include <begin_vertex>', `
          vec2 base = aSeed.xy * uPatch;
          vec2 wp = base + floor((uCentre - base) / uPatch + 0.5) * uPatch;
          vec2 gp = clamp((wp - uGrid.xy) / uGrid.z, vec2(0.0), uGridMax);
          ivec2 gi = ivec2(floor(gp)); vec2 gf = fract(gp);
          vec2 hA = texelFetch(uH, gi, 0).rg, hB = texelFetch(uH, gi + ivec2(1, 0), 0).rg;
          vec2 hC = texelFetch(uH, gi + ivec2(0, 1), 0).rg, hD = texelFetch(uH, gi + ivec2(1, 1), 0).rg;
          vec2 hd = mix(mix(hA, hB, gf.x), mix(hC, hD, gf.x), gf.y);
          float edge = smoothstep(uPatch * 0.5, uPatch * 0.34, length(wp - uCentre));
          float keep = smoothstep(10.4, 12.0, hd.y) * edge * step(uSea, hd.x);
          float sc = (0.35 + aSeed.z * aSeed.z * 1.25) * uSize * keep;
          float ang = aSeed.z * 31.4, ca = cos(ang), sa = sin(ang);
          vec3 lp = vec3(position.x * ca - position.z * sa, position.y, position.x * sa + position.z * ca) * vec3(sc * 1.5, sc, sc * 1.5);
          lp.x += sin(uTime * 2.1 + wp.x * 0.7 + wp.y * 0.45) * 0.14 * position.y * sc;
          lp.z += cos(uTime * 1.7 + wp.x * 0.4) * 0.08 * position.y * sc;
          vec3 transformed = vec3(wp.x, hd.x - 0.04, wp.y) + lp;
          vTint = uTint * (0.72 + 0.5 * fract(aSeed.z * 13.7));`);
      sh.fragmentShader = 'uniform vec3 uTint; varying vec3 vTint;\n' + sh.fragmentShader
        .replace('#include <map_fragment>', '#include <map_fragment>\n diffuseColor.rgb *= vTint;')
        .replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\n normal = normalize(vNormal);');
    };
    this.mesh = new THREE.Mesh(g, m);
    this.mesh.frustumCulled = false; this.mesh.receiveShadow = true;
  }

  // Centre the patch a little ahead of the camera, where it is actually seen.
  update(cam, fx, fz) {
    this.u.uCentre.value.set(cam.position.x + fx * this.patch * 0.3, cam.position.z + fz * this.patch * 0.3);
  }

  dispose() { this.geo.dispose(); this.mat.dispose(); this.tex.dispose(); }
}
