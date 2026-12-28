import * as THREE from 'three';
import {
  findConnectionInFreePorts,
  type CompatPortRef,
} from './compat';
import type { PartRuntime, PortDef } from '../parts/types';

export interface PortRef {
  partId: string;
  portId: string;
}

export interface AssemblyLink {
  a: PortRef;
  b: PortRef;
  loose?: boolean;
}

export interface RichPortRef extends CompatPortRef {
  part: PartRuntime;
  node: THREE.Object3D;
}

export interface ConnectionResolution {
  a: RichPortRef;
  b: RichPortRef;
  looseDefault: boolean;
}

export type AssemblyLocation = 'home' | 'mat' | 'right' | 'left';

let nextAsmId = 1;

export class Assembly {
  public readonly id: string;
  public readonly root = new THREE.Group();
  public parts: PartRuntime[] = [];
  public links: AssemblyLink[] = [];
  public location: AssemblyLocation = 'home';
  public matSlot?: number;

  constructor(initialPart: PartRuntime) {
    this.id = `asm_${nextAsmId++}_${initialPart.def.id}`;
    this.root.name = this.id;
    this.parts.push(initialPart);
    this.root.add(initialPart.root);
  }

  public get primaryPart(): PartRuntime {
    return this.parts[0];
  }

  public get displayName(): string {
    if (this.parts.length === 1) return this.parts[0].def.name;
    return `${this.parts[0].def.name} (+${this.parts.length - 1})`;
  }

  public getHitboxes(): THREE.Object3D[] {
    const out: THREE.Object3D[] = [];
    for (const p of this.parts) {
      for (const hb of p.hitboxes) {
        hb.userData.assemblyId = this.id;
        out.push(hb);
      }
    }
    return out;
  }

  public isPortUsed(partId: string, portId: string): boolean {
    return this.links.some(
      (l) =>
        (l.a.partId === partId && l.a.portId === portId) ||
        (l.b.partId === partId && l.b.portId === portId)
    );
  }

  public freePorts(): RichPortRef[] {
    const out: RichPortRef[] = [];
    // Iterate newest-added parts first so chains (e.g. battery -> wire -> switch -> wire)
    // extend from the latest component instead of jumping back to earlier open terminals.
    for (let i = this.parts.length - 1; i >= 0; i--) {
      const part = this.parts[i];
      for (const port of part.def.ports) {
        if (!this.isPortUsed(part.def.id, port.id)) {
          const node = part.portNodes.get(port.id);
          if (node) {
            out.push({
              partId: part.def.id,
              partTags: part.def.tags,
              port,
              part,
              node,
            });
          }
        }
      }
    }
    return out;
  }

  public getPortDef(partId: string, portId: string): PortDef | undefined {
    const p = this.parts.find((x) => x.def.id === partId);
    return p?.def.ports.find((pt) => pt.id === portId);
  }

  public findConnection(other: Assembly): ConnectionResolution | null {
    if (other === this) return null;
    const freeA = this.freePorts();
    const freeB = other.freePorts();
    const match = findConnectionInFreePorts(freeA, freeB);
    if (!match) return null;
    return {
      a: match.a as RichPortRef,
      b: match.b as RichPortRef,
      looseDefault: match.looseDefault,
    };
  }

  public merge(other: Assembly, link: AssemblyLink): void {
    this.root.updateMatrixWorld(true);
    other.root.updateMatrixWorld(true);
    for (const part of other.parts) {
      this.root.attach(part.root);
      this.parts.push(part);
    }
    for (const l of other.links) {
      this.links.push(l);
    }
    this.links.push(link);
    other.parts = [];
    other.links = [];
  }

  public getLooseMountLinks(): AssemblyLink[] {
    return this.links.filter((l) => l.loose === true);
  }

  public tightenAllLooseLinks(): number {
    let count = 0;
    for (const l of this.links) {
      if (l.loose) {
        l.loose = false;
        count++;
      }
    }
    return count;
  }
}
