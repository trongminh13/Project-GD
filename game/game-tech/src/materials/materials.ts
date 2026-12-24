import * as THREE from 'three';
import {
  createBlackboardTexture,
  createCuttingMatTexture,
  createFloorTileTexture,
  createWoodTextures,
} from './procedural-textures';

export interface MaterialBank {
  woodDesk: THREE.MeshStandardMaterial;
  cuttingMat: THREE.MeshStandardMaterial;
  blackboard: THREE.MeshStandardMaterial;
  floorTile: THREE.MeshStandardMaterial;
  wallUpper: THREE.MeshStandardMaterial;
  wallLower: THREE.MeshStandardMaterial;
  metalSteel: THREE.MeshStandardMaterial;
  metalBrass: THREE.MeshStandardMaterial;
  metalCopper: THREE.MeshStandardMaterial;
  metalDark: THREE.MeshStandardMaterial;
  plasticRed: THREE.MeshStandardMaterial;
  plasticYellow: THREE.MeshStandardMaterial;
  plasticBlue: THREE.MeshStandardMaterial;
  plasticBlack: THREE.MeshStandardMaterial;
  plasticWhite: THREE.MeshStandardMaterial;
  plasticGreen: THREE.MeshStandardMaterial;
  plasticOrange: THREE.MeshStandardMaterial;
  rubber: THREE.MeshStandardMaterial;
  pcbGreen: THREE.MeshStandardMaterial;
  skinPlayer: THREE.MeshPhysicalMaterial;
  skinTeacher: THREE.MeshPhysicalMaterial;
  nail: THREE.MeshStandardMaterial;
  sleeveUniform: THREE.MeshStandardMaterial;
  aoDaiBlue: THREE.MeshStandardMaterial;
  hairBlack: THREE.MeshStandardMaterial;
  bulbGlass: THREE.MeshPhysicalMaterial;
  highlightOutline: THREE.MeshBasicMaterial;
  setTransmission: (enabled: boolean) => void;
}

let cachedBank: MaterialBank | null = null;

export function getMaterials(): MaterialBank {
  if (cachedBank) return cachedBank;

  const wood = createWoodTextures();

  const bulbGlass = new THREE.MeshPhysicalMaterial({
    color: 0xffffff,
    roughness: 0.08,
    metalness: 0,
    transmission: 0.85,
    thickness: 0.02,
    ior: 1.48,
    transparent: true,
    opacity: 0.42,
  });

  cachedBank = {
    woodDesk: new THREE.MeshStandardMaterial({
      map: wood.map,
      roughnessMap: wood.roughnessMap,
      roughness: 0.65,
      metalness: 0.02,
    }),
    cuttingMat: new THREE.MeshStandardMaterial({
      map: createCuttingMatTexture(),
      roughness: 0.82,
      metalness: 0.0,
    }),
    blackboard: new THREE.MeshStandardMaterial({
      map: createBlackboardTexture(),
      roughness: 0.88,
      metalness: 0.02,
    }),
    floorTile: new THREE.MeshStandardMaterial({
      map: createFloorTileTexture(),
      roughness: 0.72,
      metalness: 0.05,
    }),
    wallUpper: new THREE.MeshStandardMaterial({
      color: 0xf4efe4,
      roughness: 0.92,
      metalness: 0.0,
    }),
    wallLower: new THREE.MeshStandardMaterial({
      color: 0xcfe2d8,
      roughness: 0.85,
      metalness: 0.0,
    }),
    metalSteel: new THREE.MeshStandardMaterial({
      color: 0xd0d7de,
      metalness: 0.92,
      roughness: 0.28,
    }),
    metalBrass: new THREE.MeshStandardMaterial({
      color: 0xe3b341,
      metalness: 0.88,
      roughness: 0.3,
    }),
    metalCopper: new THREE.MeshStandardMaterial({
      color: 0xd97a4a,
      metalness: 0.9,
      roughness: 0.26,
    }),
    metalDark: new THREE.MeshStandardMaterial({
      color: 0x3b424c,
      metalness: 0.85,
      roughness: 0.4,
    }),
    plasticRed: new THREE.MeshStandardMaterial({
      color: 0xd9383a,
      roughness: 0.38,
      metalness: 0.04,
    }),
    plasticYellow: new THREE.MeshStandardMaterial({
      color: 0xf2b705,
      roughness: 0.36,
      metalness: 0.04,
    }),
    plasticBlue: new THREE.MeshStandardMaterial({
      color: 0x2a7de1,
      roughness: 0.38,
      metalness: 0.04,
    }),
    plasticBlack: new THREE.MeshStandardMaterial({
      color: 0x22262e,
      roughness: 0.45,
      metalness: 0.05,
    }),
    plasticWhite: new THREE.MeshStandardMaterial({
      color: 0xf2f4f7,
      roughness: 0.4,
      metalness: 0.02,
    }),
    plasticGreen: new THREE.MeshStandardMaterial({
      color: 0x2ea062,
      roughness: 0.4,
      metalness: 0.04,
    }),
    plasticOrange: new THREE.MeshStandardMaterial({
      color: 0xe86f2c,
      roughness: 0.38,
      metalness: 0.04,
    }),
    rubber: new THREE.MeshStandardMaterial({
      color: 0x1e2024,
      roughness: 0.88,
      metalness: 0.02,
    }),
    pcbGreen: new THREE.MeshStandardMaterial({
      color: 0x146b3a,
      roughness: 0.32,
      metalness: 0.12,
    }),
    skinPlayer: new THREE.MeshPhysicalMaterial({
      color: 0xe8b896,
      roughness: 0.56,
      metalness: 0.0,
      sheen: 0.28,
      sheenRoughness: 0.7,
      sheenColor: new THREE.Color(0xffd7c2),
    }),
    skinTeacher: new THREE.MeshPhysicalMaterial({
      color: 0xefc2a2,
      roughness: 0.54,
      metalness: 0.0,
      sheen: 0.3,
      sheenRoughness: 0.7,
      sheenColor: new THREE.Color(0xffdfd0),
    }),
    nail: new THREE.MeshStandardMaterial({
      color: 0xf6d3c4,
      roughness: 0.35,
      metalness: 0.02,
    }),
    sleeveUniform: new THREE.MeshStandardMaterial({
      color: 0xf0f4fa,
      roughness: 0.82,
      metalness: 0.0,
    }),
    aoDaiBlue: new THREE.MeshStandardMaterial({
      color: 0x7cb5e8,
      roughness: 0.65,
      metalness: 0.04,
    }),
    hairBlack: new THREE.MeshStandardMaterial({
      color: 0x1a1412,
      roughness: 0.62,
      metalness: 0.05,
    }),
    bulbGlass,
    highlightOutline: new THREE.MeshBasicMaterial({
      color: 0xffd54a,
      side: THREE.BackSide,
      transparent: true,
      opacity: 0.85,
      depthWrite: false,
    }),
    setTransmission(enabled: boolean) {
      bulbGlass.transmission = enabled ? 0.85 : 0;
      bulbGlass.opacity = enabled ? 1.0 : 0.38;
      bulbGlass.needsUpdate = true;
    },
  };

  return cachedBank;
}
