import type { Assembly } from '../assembly/assembly';
import type { KitId } from '../core/bridge';
import { simulateCircuit, type CircuitSimResult } from './circuit-sim';

export interface ChecklistItem {
  label: string;
  done: boolean;
}

export interface RecipeEvaluation {
  completedRecipe: string | null;
  checklist: ChecklistItem[];
  circuitSim?: CircuitSimResult;
  mechanicSpinning?: boolean;
}

export function evaluateCircuitAssembly(asm: Assembly): CircuitSimResult {
  return simulateCircuit(
    asm.parts.map((p) => ({ id: p.def.id, state: p.state })),
    asm.links.map((l) => ({
      partA: l.a.partId,
      portA: l.a.portId,
      partB: l.b.partId,
      portB: l.b.portId,
    }))
  );
}

export function evaluateKitProgress(
  kit: KitId,
  assemblies: Assembly[]
): RecipeEvaluation {
  if (kit === 'circuit') {
    let bestSim: CircuitSimResult = {
      status: 'open',
      litParts: [],
      hasPowerSource: false,
    };
    let bestAsm: Assembly | null = null;
    let bestCount = -1;

    for (const asm of assemblies) {
      const sim = evaluateCircuitAssembly(asm);
      if (sim.status === 'lit') {
        bestSim = sim;
        bestAsm = asm;
        break;
      }
      if (sim.status === 'short') {
        bestSim = sim;
        bestAsm = asm;
      }
      if (asm.parts.length > bestCount) {
        bestCount = asm.parts.length;
        if (bestSim.status === 'open') {
          bestSim = sim;
          bestAsm = asm;
        }
      }
    }

    const ids = new Set(bestAsm?.parts.map((p) => p.def.id) ?? []);
    const hasBothCells =
      ids.has('battery_holder') &&
      (ids.has('battery_aa_1') || ids.has('battery_aa_2'));
    const hasSwitch = ids.has('switch');
    const hasLamp =
      (ids.has('bulb_socket') && ids.has('bulb')) || ids.has('led_module');

    const checklist: ChecklistItem[] = [
      { label: 'Lắp 2 pin vào đế pin', done: bestSim.hasPowerSource || hasBothCells },
      { label: 'Nối dây qua công tắc gạt', done: hasSwitch && (bestAsm?.links.length ?? 0) >= 3 },
      { label: 'Lắp bóng đèn vào đui / LED', done: hasLamp },
      { label: 'Đóng kín mạch cho đèn sáng', done: bestSim.status === 'lit' },
    ];

    let completedRecipe: string | null = null;
    if (bestSim.litParts.includes('bulb')) {
      completedRecipe = 'Thắp sáng bóng đèn';
    } else if (bestSim.litParts.includes('led_module')) {
      completedRecipe = 'Thắp sáng đèn LED';
    }

    return {
      completedRecipe,
      checklist,
      circuitSim: bestSim,
    };
  }

  // Mechanic kit
  let bestMech: Assembly | null = null;
  for (const asm of assemblies) {
    if (!bestMech || asm.parts.length > bestMech.parts.length) {
      bestMech = asm;
    }
  }

  const ids = new Set(bestMech?.parts.map((p) => p.def.id) ?? []);
  const hasBaseAndMotor = ids.has('base_plate') && ids.has('motor');
  const hasBracketAxle = ids.has('bracket_1') && ids.has('axle');
  const hasGears = ids.has('gear_small') && ids.has('gear_big');
  const hasWheel = ids.has('wheel_1');
  const allTight = (bestMech?.getLooseMountLinks().length ?? 1) === 0;

  const complete =
    hasBaseAndMotor && hasBracketAxle && hasGears && hasWheel && allTight;

  const checklist: ChecklistItem[] = [
    { label: 'Gắn động cơ & giá đỡ lên tấm đế', done: hasBaseAndMotor && ids.has('bracket_1') },
    { label: 'Siết chặt vít bằng tua vít / cờ lê', done: hasBaseAndMotor && ids.has('bracket_1') && allTight },
    { label: 'Lắp trục thép và bánh xe', done: hasBracketAxle && hasWheel },
    { label: 'Lắp cặp bánh răng nhỏ & lớn ăn khớp', done: hasGears },
  ];

  return {
    completedRecipe: complete ? 'Hộp số bánh răng 1:2' : null,
    checklist,
    mechanicSpinning: complete,
  };
}

export function getNextHintPartId(kit: KitId, assemblies: Assembly[]): string | null {
  const ordered =
    kit === 'circuit'
      ? [
          'battery_holder',
          'battery_aa_1',
          'battery_aa_2',
          'wire_red',
          'switch',
          'wire_yellow',
          'bulb_socket',
          'bulb',
          'wire_black',
        ]
      : [
          'base_plate',
          'motor',
          'bracket_1',
          'screwdriver',
          'axle',
          'gear_small',
          'gear_big',
          'wheel_1',
        ];

  let mainAsm: Assembly | null = null;
  for (const asm of assemblies) {
    if (!mainAsm || asm.parts.length > mainAsm.parts.length) {
      mainAsm = asm;
    }
  }
  const present = new Set(mainAsm?.parts.map((p) => p.def.id) ?? []);

  for (const id of ordered) {
    if (id === 'screwdriver') {
      if ((mainAsm?.getLooseMountLinks().length ?? 0) > 0) return 'screwdriver';
      continue;
    }
    if (!present.has(id)) return id;
  }
  return null;
}
