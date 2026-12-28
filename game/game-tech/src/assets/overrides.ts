import * as THREE from 'three';
import { MeshoptDecoder } from 'three/examples/jsm/libs/meshopt_decoder.module.js';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const modelModules = import.meta.glob<string>('./models/*.glb', {
  eager: true,
  query: '?url',
  import: 'default',
});

const sfxModules = import.meta.glob<string>('./sfx/*.mp3', {
  eager: true,
  query: '?url',
  import: 'default',
});

const voiceModules = import.meta.glob<string>('./voice/*.{mp3,m4a}', {
  eager: true,
  query: '?url',
  import: 'default',
});

const vrmModules = import.meta.glob<string>('./vrm/*.vrm', {
  eager: true,
  query: '?url',
  import: 'default',
});

const loader = new GLTFLoader();
loader.setMeshoptDecoder(MeshoptDecoder);

const modelCache = new Map<string, THREE.Object3D>();

function findByStem(map: Record<string, string>, stem: string, exts: string[]): string | undefined {
  for (const ext of exts) {
    const suffix = `/${stem}.${ext}`;
    for (const [k, v] of Object.entries(map)) {
      if (k.endsWith(suffix)) return v;
    }
  }
  return undefined;
}

export function getSfxOverrideUrl(name: string): string | undefined {
  return findByStem(sfxModules, name, ['mp3']);
}

export function getVoiceOverrideUrl(key: string): string | undefined {
  return findByStem(voiceModules, key, ['m4a', 'mp3']);
}

export function getTeacherVrmUrl(): string | undefined {
  return findByStem(vrmModules, 'teacher', ['vrm']) ?? Object.values(vrmModules)[0];
}

export function hasModelOverride(partId: string): boolean {
  return Boolean(findByStem(modelModules, partId, ['glb']));
}

export async function preloadModelOverrides(partIds: string[]): Promise<void> {
  const tasks: Promise<void>[] = [];
  for (const id of partIds) {
    const url = findByStem(modelModules, id, ['glb']);
    if (!url || modelCache.has(id)) continue;
    tasks.push(
      new Promise<void>((resolve) => {
        loader.load(
          url,
          (gltf) => {
            gltf.scene.traverse((obj) => {
              if ((obj as THREE.Mesh).isMesh) {
                obj.castShadow = true;
                obj.receiveShadow = true;
              }
            });
            modelCache.set(id, gltf.scene);
            resolve();
          },
          undefined,
          () => resolve()
        );
      })
    );
  }
  await Promise.all(tasks);
}

export function buildWithOverride(
  partId: string,
  proceduralBuild: () => THREE.Object3D
): THREE.Object3D {
  const cached = modelCache.get(partId);
  if (cached) {
    return cached.clone(true);
  }
  return proceduralBuild();
}
