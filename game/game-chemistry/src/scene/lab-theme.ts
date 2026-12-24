/**
 * Bảng màu 3D của phòng thí nghiệm sáng Cobalt.
 * Đồng nhất với `src/ui/tokens.css`; brand Cobalt #2457C5 theo `design.md`.
 * Chỉ màu/ánh sáng — không đổi hình học, vị trí hay chất lượng render.
 */
export const LAB_PALETTE = {
  background: '#e6edf8',
  fog: '#e6edf8',
  fogNear: 2.8,
  fogFar: 7.5,

  tableTop: '#d7e2f4',
  siliconeMat: '#c4d2e9',
  backPanel: '#f2f6fd',
  ledStrip: '#2457c5',
  shelf: '#c8d6ee',
  decoGlass: '#f8fbff',

  hemiSky: '#f4f8ff',
  hemiGround: '#b9c8e3',
  hemiIntensity: 1.15,
  keyLight: '#fff8ef',
  keyIntensity: 1.9,
  fillLight: '#bcd6ff',
  fillIntensity: 0.75,
  rimLight: '#2457c5',
  rimIntensity: 0.65,
  glowLight: '#2457c5',

  decoColors: ['#2457c5', '#0e8f7d', '#cf7a08', '#b9385a', '#4338ca'],
  toneMappingExposure: 1.02,
  environmentIntensity: 0.55,
} as const;
