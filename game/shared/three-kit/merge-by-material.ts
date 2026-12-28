import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

/**
 * Merges static Mesh children sharing the exact same single Material into one
 * Mesh per material to cut WebGL draw calls on mobile.
 */
export function mergeStaticByMaterial(
  root: THREE.Object3D,
  skipNames: Set<string> = new Set()
): void {
  root.updateMatrixWorld(true);
  const rootInv = new THREE.Matrix4().copy(root.matrixWorld).invert();

  const buckets = new Map<
    THREE.Material,
    { geos: THREE.BufferGeometry[]; meshes: THREE.Mesh[]; castShadow: boolean; receiveShadow: boolean }
  >();

  const collect = (obj: THREE.Object3D) => {
    if (skipNames.has(obj.name)) return;
    if ((obj as THREE.InstancedMesh).isInstancedMesh) return;
    const mesh = obj as THREE.Mesh;
    if (mesh.isMesh && !Array.isArray(mesh.material) && mesh.geometry) {
      let bucket = buckets.get(mesh.material);
      if (!bucket) {
        bucket = {
          geos: [],
          meshes: [],
          castShadow: mesh.castShadow,
          receiveShadow: mesh.receiveShadow,
        };
        buckets.set(mesh.material, bucket);
      }
      bucket.castShadow = bucket.castShadow || mesh.castShadow;
      bucket.receiveShadow = bucket.receiveShadow || mesh.receiveShadow;

      const cloned = mesh.geometry.index ? mesh.geometry.toNonIndexed() : mesh.geometry.clone();
      // Ensure uniform attribute set (position, normal, uv)
      if (!cloned.attributes.uv) {
        const count = cloned.attributes.position.count;
        cloned.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(count * 2), 2));
      }
      if (!cloned.attributes.normal) {
        cloned.computeVertexNormals();
      }
      // Strip any extra attributes (e.g. tangent) that might differ across geometries
      for (const attr of Object.keys(cloned.attributes)) {
        if (attr !== 'position' && attr !== 'normal' && attr !== 'uv') {
          cloned.deleteAttribute(attr);
        }
      }
      const relMat = new THREE.Matrix4().multiplyMatrices(rootInv, mesh.matrixWorld);
      cloned.applyMatrix4(relMat);
      bucket.geos.push(cloned);
      bucket.meshes.push(mesh);
    }
    for (const child of obj.children) {
      collect(child);
    }
  };

  collect(root);

  for (const [mat, bucket] of buckets.entries()) {
    if (bucket.geos.length < 2) {
      for (const g of bucket.geos) g.dispose();
      continue;
    }
    const merged = mergeGeometries(bucket.geos, false);
    for (const g of bucket.geos) g.dispose();
    if (!merged) continue;

    for (const m of bucket.meshes) {
      m.parent?.remove(m);
      m.geometry.dispose();
    }

    const combined = new THREE.Mesh(merged, mat);
    combined.castShadow = bucket.castShadow;
    combined.receiveShadow = bucket.receiveShadow;
    root.add(combined);
  }
}
