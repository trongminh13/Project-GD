import * as THREE from 'three';
import { getMaterials } from '../materials/materials';
import type { Assembly } from '../assembly/assembly';

export class InteractionManager {
  private raycaster = new THREE.Raycaster();
  private ndc = new THREE.Vector2();
  private highlightedAssembly: Assembly | null = null;
  private outlineMeshes: THREE.Mesh[] = [];

  public pickAssemblyAt(
    clientX: number,
    clientY: number,
    camera: THREE.Camera,
    assemblies: Assembly[],
    ignoredIds: Set<string>
  ): Assembly | null {
    const w = window.innerWidth || 1;
    const h = window.innerHeight || 1;
    this.ndc.set((clientX / w) * 2 - 1, -(clientY / h) * 2 + 1);
    this.raycaster.setFromCamera(this.ndc, camera);

    const hitboxes: THREE.Object3D[] = [];
    const byId = new Map<string, Assembly>();
    for (const asm of assemblies) {
      byId.set(asm.id, asm);
      if (ignoredIds.has(asm.id)) continue;
      hitboxes.push(...asm.getHitboxes());
    }

    const hits = this.raycaster.intersectObjects(hitboxes, false);
    if (hits.length === 0) return null;

    const asmId = hits[0].object.userData.assemblyId as string | undefined;
    return asmId ? byId.get(asmId) ?? null : null;
  }

  public setHighlight(assembly: Assembly | null): void {
    if (this.highlightedAssembly === assembly) return;
    this.clearHighlight();
    if (!assembly) return;

    this.highlightedAssembly = assembly;
    const outlineMat = getMaterials().highlightOutline;

    for (const part of assembly.parts) {
      part.root.traverse((obj) => {
        const mesh = obj as THREE.Mesh;
        if (!mesh.isMesh || !mesh.visible) return;
        if (mesh.name.startsWith('hitbox:') || mesh.userData.isOutline) return;
        const hull = new THREE.Mesh(mesh.geometry, outlineMat);
        hull.name = 'outline_hull';
        hull.userData.isOutline = true;
        hull.scale.setScalar(1.06);
        mesh.add(hull);
        this.outlineMeshes.push(hull);
      });
    }
  }

  public clearHighlight(): void {
    for (const hull of this.outlineMeshes) {
      hull.parent?.remove(hull);
    }
    this.outlineMeshes = [];
    this.highlightedAssembly = null;
  }
}
