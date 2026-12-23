import * as THREE from 'three';

function makeCanvas(w: number, h: number): [HTMLCanvasElement, CanvasRenderingContext2D] {
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d')!;
  return [canvas, ctx];
}

function finalizeTexture(
  canvas: HTMLCanvasElement,
  isColor: boolean,
  repeatX = 1,
  repeatY = 1
): THREE.CanvasTexture {
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = isColor ? THREE.SRGBColorSpace : THREE.NoColorSpace;
  tex.anisotropy = 4;
  if (repeatX !== 1 || repeatY !== 1) {
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(repeatX, repeatY);
  }
  tex.needsUpdate = true;
  return tex;
}

export function createWoodTextures(): {
  map: THREE.CanvasTexture;
  roughnessMap: THREE.CanvasTexture;
} {
  const size = 512;
  const [cColor, ctx] = makeCanvas(size, size);
  const [cRough, rCtx] = makeCanvas(size, size);

  ctx.fillStyle = '#c89b6b';
  ctx.fillRect(0, 0, size, size);
  rCtx.fillStyle = '#8a8a8a';
  rCtx.fillRect(0, 0, size, size);

  // Subtle wood grain waves
  for (let y = 0; y < size; y++) {
    const wave = Math.sin(y * 0.045) * 8 + Math.sin(y * 0.13) * 3;
    const tone = Math.sin(y * 0.18 + wave * 0.1) * 14 + Math.cos(y * 0.07) * 8;
    const r = Math.min(255, Math.max(0, 198 + tone));
    const g = Math.min(255, Math.max(0, 152 + tone * 0.8));
    const b = Math.min(255, Math.max(0, 102 + tone * 0.6));
    ctx.fillStyle = `rgb(${r | 0},${g | 0},${b | 0})`;
    ctx.fillRect(0, y, size, 1);

    const rv = Math.min(255, Math.max(60, 145 - tone * 1.4));
    rCtx.fillStyle = `rgb(${rv | 0},${rv | 0},${rv | 0})`;
    rCtx.fillRect(0, y, size, 1);
  }

  // Fine fibers
  ctx.globalAlpha = 0.09;
  for (let i = 0; i < 180; i++) {
    const y = (i * 29) % size;
    const x = (i * 73) % size;
    const w = 90 + (i % 140);
    ctx.fillStyle = i % 2 === 0 ? '#5c3c1e' : '#ebd0ac';
    ctx.fillRect(x, y, w, 1.5);
  }
  ctx.globalAlpha = 1;

  return {
    map: finalizeTexture(cColor, true, 2, 1),
    roughnessMap: finalizeTexture(cRough, false, 2, 1),
  };
}

export function createCuttingMatTexture(): THREE.CanvasTexture {
  const w = 512;
  const h = 384;
  const [canvas, ctx] = makeCanvas(w, h);

  ctx.fillStyle = '#1b6a56';
  ctx.fillRect(0, 0, w, h);

  // Border
  ctx.strokeStyle = 'rgba(225, 248, 240, 0.72)';
  ctx.lineWidth = 3;
  ctx.strokeRect(16, 16, w - 32, h - 32);

  // Fine grid
  ctx.strokeStyle = 'rgba(225, 248, 240, 0.18)';
  ctx.lineWidth = 1;
  for (let x = 32; x < w - 16; x += 24) {
    ctx.beginPath();
    ctx.moveTo(x, 16);
    ctx.lineTo(x, h - 16);
    ctx.stroke();
  }
  for (let y = 32; y < h - 16; y += 24) {
    ctx.beginPath();
    ctx.moveTo(16, y);
    ctx.lineTo(w - 16, y);
    ctx.stroke();
  }

  // Major grid + ticks
  ctx.strokeStyle = 'rgba(225, 248, 240, 0.42)';
  ctx.lineWidth = 1.5;
  for (let x = 32; x < w - 16; x += 96) {
    ctx.beginPath();
    ctx.moveTo(x, 16);
    ctx.lineTo(x, h - 16);
    ctx.stroke();
  }

  // Zone outlines for placing assemblies
  ctx.setLineDash([6, 5]);
  ctx.strokeStyle = 'rgba(255, 232, 145, 0.55)';
  ctx.lineWidth = 2;
  ctx.strokeRect(56, 78, 175, 228);
  ctx.strokeRect(281, 78, 175, 228);
  ctx.setLineDash([]);

  ctx.fillStyle = 'rgba(240, 252, 246, 0.8)';
  ctx.font = 'bold 16px sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('VÙNG LẮP RÁP THỰC HÀNH', w / 2, 46);

  return finalizeTexture(canvas, true);
}

export function createBlackboardTexture(): THREE.CanvasTexture {
  const w = 1024;
  const h = 512;
  const [canvas, ctx] = makeCanvas(w, h);

  const grad = ctx.createLinearGradient(0, 0, w, h);
  grad.addColorStop(0, '#1f4432');
  grad.addColorStop(0.5, '#1b3c2c');
  grad.addColorStop(1, '#163325');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, w, h);

  // Subtle chalk smudge
  ctx.fillStyle = 'rgba(255,255,255,0.03)';
  for (let i = 0; i < 35; i++) {
    ctx.beginPath();
    ctx.arc((i * 197) % w, (i * 89) % h, 45 + (i % 50), 0, Math.PI * 2);
    ctx.fill();
  }

  ctx.fillStyle = 'rgba(248, 250, 245, 0.9)';
  ctx.font = 'bold 54px sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('MÔN CÔNG NGHỆ', w / 2, 108);

  ctx.fillStyle = 'rgba(182, 235, 200, 0.85)';
  ctx.font = '600 32px sans-serif';
  ctx.fillText('Thực hành: Lắp mạch điện & Mô hình cơ khí', w / 2, 168);

  // Simple chalk circuit sketch on the left
  ctx.strokeStyle = 'rgba(255, 245, 210, 0.72)';
  ctx.lineWidth = 4;
  ctx.strokeRect(140, 240, 260, 170);
  // Bulb symbol on right edge
  ctx.fillStyle = '#1b3c2c';
  ctx.beginPath();
  ctx.arc(400, 325, 28, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();
  ctx.beginPath();
  ctx.moveTo(382, 307);
  ctx.lineTo(418, 343);
  ctx.moveTo(418, 307);
  ctx.lineTo(382, 343);
  ctx.stroke();

  // Simple chalk gear sketch on the right
  ctx.beginPath();
  ctx.arc(730, 325, 58, 0, Math.PI * 2);
  ctx.stroke();
  ctx.beginPath();
  ctx.arc(835, 325, 34, 0, Math.PI * 2);
  ctx.stroke();

  return finalizeTexture(canvas, true);
}

export function createFloorTileTexture(): THREE.CanvasTexture {
  const size = 512;
  const [canvas, ctx] = makeCanvas(size, size);
  ctx.fillStyle = '#d7d2c8';
  ctx.fillRect(0, 0, size, size);

  ctx.strokeStyle = '#bcb5a8';
  ctx.lineWidth = 3;
  ctx.strokeRect(0, 0, size / 2, size / 2);
  ctx.strokeRect(size / 2, 0, size / 2, size / 2);
  ctx.strokeRect(0, size / 2, size / 2, size / 2);
  ctx.strokeRect(size / 2, size / 2, size / 2, size / 2);

  return finalizeTexture(canvas, true, 6, 6);
}

export function createLcdTexture(text = '0.00 V'): THREE.CanvasTexture {
  const [canvas, ctx] = makeCanvas(256, 128);
  drawLcd(ctx, text);
  return finalizeTexture(canvas, true);
}

export function updateLcdTexture(tex: THREE.CanvasTexture, text: string): void {
  const canvas = tex.image as HTMLCanvasElement;
  const ctx = canvas.getContext('2d')!;
  drawLcd(ctx, text);
  tex.needsUpdate = true;
}

function drawLcd(ctx: CanvasRenderingContext2D, text: string): void {
  ctx.fillStyle = '#9db58d';
  ctx.fillRect(0, 0, 256, 128);
  ctx.strokeStyle = '#475942';
  ctx.lineWidth = 6;
  ctx.strokeRect(6, 6, 244, 116);
  ctx.fillStyle = '#182416';
  ctx.font = 'bold 48px monospace';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 128, 66);
}
