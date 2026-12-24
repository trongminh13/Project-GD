export interface LayerGains {
  drums: number;
  bass: number;
  harmony: number;
}

/**
 * Điều khiển độ lớn 3 lớp nhạc nền theo combo của học sinh:
 * - Trống (drums): luôn giữ để học sinh nghe rõ phách nền.
 * - Bass: vào khi combo >= 3.
 * - Hòa âm (harmony): vào khi combo >= 7.
 * Khi trượt nhiều (consecutiveMisses >= 2), bass & hòa âm giảm nhỏ lại (không ngắt đột ngột).
 */
export function computeLayerGains(combo: number, consecutiveMisses: number): LayerGains {
  if (consecutiveMisses >= 2) {
    return { drums: 0.78, bass: 0.08, harmony: 0.0 };
  }
  const bass = combo >= 3 ? Math.min(1, 0.45 + (combo - 3) * 0.1) : 0.18;
  const harmony = combo >= 7 ? Math.min(1, 0.4 + (combo - 7) * 0.1) : 0.0;
  return {
    drums: 1.0,
    bass: Math.round(bass * 100) / 100,
    harmony: Math.round(harmony * 100) / 100,
  };
}
