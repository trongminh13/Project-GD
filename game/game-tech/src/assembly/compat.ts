import type { PortDef, PortKind } from '../parts/types';

export const COMPATIBLE_PAIRS: ReadonlyArray<[PortKind, PortKind]> = [
  ['cell', 'cell-slot'],
  ['clip', 'terminal'],
  ['bulb-base', 'socket'],
  ['plate-mount', 'mount-foot'],
  ['bearing', 'axle-mid'],
  ['axle-end', 'bore'],
];

const COMPAT_MAP = new Map<PortKind, Set<PortKind>>();
for (const [a, b] of COMPATIBLE_PAIRS) {
  if (!COMPAT_MAP.has(a)) COMPAT_MAP.set(a, new Set());
  if (!COMPAT_MAP.has(b)) COMPAT_MAP.set(b, new Set());
  COMPAT_MAP.get(a)!.add(b);
  COMPAT_MAP.get(b)!.add(a);
}

export function arePortKindsCompatible(a: PortKind, b: PortKind): boolean {
  return COMPAT_MAP.get(a)?.has(b) ?? false;
}

export interface CompatPortRef {
  partId: string;
  partTags: string[];
  port: PortDef;
}

export interface CompatMatch {
  a: CompatPortRef;
  b: CompatPortRef;
  looseDefault: boolean;
}

function matchesOnlyTags(onlyTags: string[] | undefined, targetTags: string[]): boolean {
  if (!onlyTags || onlyTags.length === 0) return true;
  return onlyTags.some((t) => targetTags.includes(t));
}

export function isPortPairCompatible(a: CompatPortRef, b: CompatPortRef): boolean {
  if (a.partId === b.partId) return false;
  if (!arePortKindsCompatible(a.port.kind, b.port.kind)) return false;
  if (!matchesOnlyTags(a.port.onlyTags, b.partTags)) return false;
  if (!matchesOnlyTags(b.port.onlyTags, a.partTags)) return false;
  return true;
}

export function findConnectionInFreePorts(
  freeA: CompatPortRef[],
  freeB: CompatPortRef[]
): CompatMatch | null {
  for (const pa of freeA) {
    for (const pb of freeB) {
      if (isPortPairCompatible(pa, pb)) {
        const looseDefault =
          (pa.port.kind === 'plate-mount' && pb.port.kind === 'mount-foot') ||
          (pa.port.kind === 'mount-foot' && pb.port.kind === 'plate-mount');
        return { a: pa, b: pb, looseDefault };
      }
    }
  }
  return null;
}
