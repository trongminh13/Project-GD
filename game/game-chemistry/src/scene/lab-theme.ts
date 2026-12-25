/**
 * Bảng màu 3D của phòng thí nghiệm sáng Cobalt.
 * Đồng nhất với `src/ui/tokens.css`; brand Cobalt #2457C5 theo `design.md`.
 * Chỉ màu/ánh sáng — không đổi hình học, vị trí hay chất lượng render.
 */
export const LAB_PALETTE = {
  background: '#afc8e8',
  fog: '#c8d9ef',
  fogNear: 2.8,
  fogFar: 7.5,

  tableTop: '#c4d5ea',
  siliconeMat: '#95aecb',
  backPanel: '#dce9f8',
  ledStrip: '#2457c5',
  shelf: '#bfd2e8',
  decoGlass: '#edf4ff',

  hemiSky: '#edf5ff',
  hemiGround: '#8ea6c8',
  hemiIntensity: 1.1,
  keyLight: '#fff6e8',
  keyIntensity: 1.85,
  fillLight: '#9ec2f5',
  fillIntensity: 0.85,
  rimLight: '#2457c5',
  rimIntensity: 0.7,
  glowLight: '#2457c5',

  decoColors: ['#2457c5', '#0e8f7d', '#cf7a08', '#b9385a', '#4338ca'],
  toneMappingExposure: 1.0,
  environmentIntensity: 0.5,
} as const;
