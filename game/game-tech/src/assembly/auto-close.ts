import * as THREE from 'three';
import { Easing, TweenManager } from '../core/tween';
import { rebuildWireTube } from '../parts/builders/circuit-builders';
import type { Assembly, RichPortRef } from './assembly';

export interface AutoCloseResult {
  wireId: string;
  clipPortId: string;
  targetPartId: string;
  targetPortId: string;
  worldPos: THREE.Vector3;
}

/**
 * Pure helper to determine whether an unambiguous auto-close clip->terminal
 * connection should happen.
 *
 * Rule: never auto-close a loop back onto `battery_holder` unless the assembly
 * already contains a load (`bulb_socket` or `led_module`) that has at least
 * one connected terminal, preventing premature short-circuiting.
 */
export function selectAutoCloseCandidate(
  parts: Array<{ id: string }>,
  links: Array<{ a: { partId: string; portId: string }; b: { partId: string; portId: string } }>,
  freeClips: Array<{ partId: string; portId: string }>,
  freeTerms: Array<{ partId: string; portId: string }>
): { clip: { partId: string; portId: string }; term: { partId: string; portId: string } } | null {
  if (freeClips.length === 0 || freeTerms.length === 0) return null;

  const hasConnectedLoad = parts.some((p) => {
    if (p.id !== 'bulb_socket' && p.id !== 'led_module') return false;
    return links.some(
      (l) =>
        (l.a.partId === p.id && (l.a.portId === 't1' || l.a.portId === 't2')) ||
        (l.b.partId === p.id && (l.b.portId === 't1' || l.b.portId === 't2'))
    );
  });

  const candidates: Array<{
    clip: { partId: string; portId: string };
    term: { partId: string; portId: string };
  }> = [];

  for (const clip of freeClips) {
    if (!clip.partId.startsWith('wire_')) continue;
    const otherClipId = clip.portId === 'end_a' ? 'end_b' : 'end_a';
    const otherLink = links.find(
      (l) =>
        (l.a.partId === clip.partId && l.a.portId === otherClipId) ||
        (l.b.partId === clip.partId && l.b.portId === otherClipId)
    );
    if (!otherLink) continue;

    const connectedOtherPartId =
      otherLink.a.partId === clip.partId ? otherLink.b.partId : otherLink.a.partId;

    for (const term of freeTerms) {
      if (term.partId === connectedOtherPartId) continue;
      if (term.partId === 'battery_holder' && !hasConnectedLoad) continue;
      candidates.push({ clip, term });
    }
  }

  if (candidates.length !== 1) return null;
  return candidates[0];
}

/**
 * Checks if any wire in `assembly` has one clip already connected and the other
 * clip free while there is exactly ONE valid free terminal on a different part.
 * If so, animates the free clip onto that terminal and links them.
 */
export async function tryAutoCloseCircuit(
  assembly: Assembly,
  tweens: TweenManager
): Promise<AutoCloseResult | null> {
  const free = assembly.freePorts();
  const freeClips = free.filter((p) => p.port.kind === 'clip');
  const freeTerms = free.filter((p) => p.port.kind === 'terminal');

  const chosen = selectAutoCloseCandidate(
    assembly.parts.map((p) => ({ id: p.def.id })),
    assembly.links,
    freeClips.map((c) => ({ partId: c.partId, portId: c.port.id })),
    freeTerms.map((t) => ({ partId: t.partId, portId: t.port.id }))
  );
  if (!chosen) return null;

  const clip = freeClips.find(
    (c) => c.partId === chosen.clip.partId && c.port.id === chosen.clip.portId
  ) as RichPortRef | undefined;
  const term = freeTerms.find(
    (t) => t.partId === chosen.term.partId && t.port.id === chosen.term.portId
  ) as RichPortRef | undefined;
  if (!clip || !term) return null;

  // Record link immediately
  assembly.links.push({
    a: { partId: clip.partId, portId: clip.port.id },
    b: { partId: term.partId, portId: term.port.id },
  });

  const clipObjName = clip.port.id === 'end_a' ? 'wire_clip_a' : 'wire_clip_b';
  const clipObj = clip.part.root.getObjectByName(clipObjName);
  if (!clipObj) return null;

  clip.part.root.updateMatrixWorld(true);
  term.node.updateMatrixWorld(true);

  const wireRootInv = new THREE.Matrix4().copy(clip.part.root.matrixWorld).invert();
  const termInWire = new THREE.Matrix4().multiplyMatrices(wireRootInv, term.node.matrixWorld);

  const termPos = new THREE.Vector3().setFromMatrixPosition(termInWire);
  const termNormal = new THREE.Vector3().setFromMatrixColumn(termInWire, 2).normalize();
  const termUp = new THREE.Vector3().setFromMatrixColumn(termInWire, 1).normalize();

  // Clip jaw faces +Z in clipObj local space, so we want clipObj +Z = -termNormal
  const zTarget = termNormal.clone().negate();
  const yTarget = termUp.clone().addScaledVector(zTarget, -termUp.dot(zTarget)).normalize();
  const xTarget = new THREE.Vector3().crossVectors(yTarget, zTarget).normalize();
  yTarget.crossVectors(zTarget, xTarget).normalize();

  const targetQuat = new THREE.Quaternion().setFromRotationMatrix(
    new THREE.Matrix4().makeBasis(xTarget, yTarget, zTarget)
  );
  const targetPos = termPos.clone().addScaledVector(zTarget, -0.006);

  const startPos = clipObj.position.clone();
  const startQuat = clipObj.quaternion.clone();

  await tweens.to(
    0.34,
    (t) => {
      clipObj.position.lerpVectors(startPos, targetPos, t);
      clipObj.quaternion.slerpQuaternions(startQuat, targetQuat, t);
      rebuildWireTube(clip.part.root);
    },
    Easing.easeOutCubic
  );

  const worldPos = new THREE.Vector3();
  term.node.getWorldPosition(worldPos);

  return {
    wireId: clip.partId,
    clipPortId: clip.port.id,
    targetPartId: term.partId,
    targetPortId: term.port.id,
    worldPos,
  };
}
