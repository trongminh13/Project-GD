import * as THREE from 'three';
import type { Assembly } from '../assembly/assembly';
import { Sfx } from '../audio/sfx';
import { Easing, TweenManager } from '../core/tween';
import { updateLcdTexture } from '../materials/procedural-textures';

export interface ToolActionOutcome {
  handled: boolean;
  success: boolean;
  toolId?: string;
  targetId?: string;
  message: string;
}

export async function tryToolAction(
  asmA: Assembly,
  asmB: Assembly,
  tweens: TweenManager
): Promise<ToolActionOutcome> {
  const aIsTool = asmA.parts.length === 1 && asmA.primaryPart.def.isTool;
  const bIsTool = asmB.parts.length === 1 && asmB.primaryPart.def.isTool;

  if (!aIsTool && !bIsTool) {
    return { handled: false, success: false, message: '' };
  }

  if (aIsTool && bIsTool) {
    return {
      handled: true,
      success: false,
      message: 'Hai món này đều là dụng cụ cầm tay, hãy chọn một linh kiện để thao tác nhé.',
    };
  }

  const toolAsm = aIsTool ? asmA : asmB;
  const targetAsm = aIsTool ? asmB : asmA;
  const toolPart = toolAsm.primaryPart;
  const toolId = toolPart.def.id;

  if (toolId === 'multimeter') {
    const holder = targetAsm.parts.find((p) => p.def.id === 'battery_holder');
    if (!holder) {
      return {
        handled: true,
        success: false,
        toolId,
        targetId: targetAsm.primaryPart.def.id,
        message: 'Em hãy chạm đồng hồ vạn năng vào đế pin để đo hiệu điện thế nhé!',
      };
    }

    const cellLinks = targetAsm.links.filter(
      (l) =>
        (l.a.partId === 'battery_holder' &&
          (l.a.portId === 'cell_1' || l.a.portId === 'cell_2')) ||
        (l.b.partId === 'battery_holder' &&
          (l.b.portId === 'cell_1' || l.b.portId === 'cell_2'))
    );
    const volts = (cellLinks.length * 1.5).toFixed(2);
    const lcd = toolPart.root.getObjectByName('multimeter_lcd') as THREE.Mesh | undefined;
    if (lcd?.userData.lcdTex) {
      updateLcdTexture(lcd.userData.lcdTex as THREE.CanvasTexture, `${volts} V`);
    }
    Sfx.play('pop');
    await tweens.delay(0.35);

    const note =
      cellLinks.length === 2
        ? `Đồng hồ đo được ${volts} V — đủ nguồn 3V cho mạch đèn rồi!`
        : cellLinks.length === 1
          ? `Đồng hồ đo được ${volts} V. Em lắp thêm viên pin thứ hai để đủ 3V nhé!`
          : 'Đồng hồ đo được 0,00 V vì chưa có pin trong đế pin.';

    return {
      handled: true,
      success: cellLinks.length > 0,
      toolId,
      targetId: 'battery_holder',
      message: note,
    };
  }

  if (toolId === 'screwdriver' || toolId === 'wrench') {
    const loose = targetAsm.getLooseMountLinks();
    if (loose.length === 0) {
      return {
        handled: true,
        success: false,
        toolId,
        targetId: targetAsm.primaryPart.def.id,
        message: 'Cụm chi tiết này chưa có ốc vít nào cần siết. Em hãy gắn giá đỡ hoặc động cơ lên tấm đế trước nhé.',
      };
    }

    // Spin tool visually 3 turns & play ratchet sound
    Sfx.play('ratchet');
    const startRotZ = toolPart.root.rotation.z;
    await tweens.to(
      0.48,
      (t) => {
        toolPart.root.rotation.z = startRotZ + t * Math.PI * 6;
      },
      Easing.easeInOutSine
    );
    toolPart.root.rotation.z = startRotZ;

    targetAsm.tightenAllLooseLinks();
    for (const part of targetAsm.parts) {
      const screw = part.root.getObjectByName('mount_screw');
      if (screw) {
        screw.position.y = 0.0052;
      }
    }

    return {
      handled: true,
      success: true,
      toolId,
      targetId: targetAsm.primaryPart.def.id,
      message: `Đã dùng ${toolPart.def.name.toLowerCase()} siết chặt tất cả chân đế trên tấm đế!`,
    };
  }

  // Pliers
  return {
    handled: true,
    success: false,
    toolId,
    targetId: targetAsm.primaryPart.def.id,
    message: 'Kìm dùng để tuốt vỏ dây trần; các dây nối trong bộ đã gắn sẵn kẹp cá sấu tiện lợi rồi.',
  };
}
