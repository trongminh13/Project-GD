/**
 * Bảng màu 3D của phòng thí nghiệm sáng Cobalt dịu (chống cháy trắng tường hậu).
 * Đồng nhất với `src/ui/tokens.css`; brand Cobalt #2457C5 theo `design.md`.
 * Chỉ màu/ánh sáng — không đổi hình học, vị trí hay chất lượng render.
 */
export const LAB_PALETTE = {
  background: '#7ea2cf',
  fog: '#98b6db',
  fogNear: 2.8,
  fogFar: 7.5,

  tableTop: '#a9c1dc',
  siliconeMat: '#7f9bbd',
  backPanel: '#9db8db',
  ledStrip: '#839ec2',
  shelf: '#9eb7d6',
  decoGlass: '#e6f0fc',

  hemiSky: '#dceaff',
  hemiGround: '#6f87a8',
  hemiIntensity: 0.72,
  keyLight: '#fff3e2',
  keyIntensity: 1.25,
  fillLight: '#8ab0e6',
  fillIntensity: 0.45,
  rimLight: '#2457c5',
  rimIntensity: 0.65,
  glowLight: '#2457c5',

  decoColors: ['#2457c5', '#0e8f7d', '#cf7a08', '#b9385a', '#4338ca'],
  toneMappingExposure: 0.94,
  environmentIntensity: 0.35,
} as const;
