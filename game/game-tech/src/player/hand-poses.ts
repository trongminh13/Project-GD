export type HandPoseName =
  | 'open'
  | 'relaxed'
  | 'power'
  | 'pinch'
  | 'tripod'
  | 'point';

export interface FingerPose {
  spread: number; // Z-axis spread (radians)
  curl: [number, number, number]; // X-axis curl for proximal, middle, distal
}

export interface ThumbPose {
  abduct: number; // Z-axis abduction
  yaw: number; // Y-axis opposition rotation
  curl: [number, number, number];
}

export interface HandPoseData {
  thumb: ThumbPose;
  index: FingerPose;
  middle: FingerPose;
  ring: FingerPose;
  pinky: FingerPose;
}

export const HAND_POSES: Record<HandPoseName, HandPoseData> = {
  open: {
    thumb: { abduct: -0.58, yaw: 0.55, curl: [0.1, 0.12, 0.1] },
    index: { spread: 0.14, curl: [0.1, 0.12, 0.08] },
    middle: { spread: 0.03, curl: [0.08, 0.1, 0.06] },
    ring: { spread: -0.06, curl: [0.1, 0.12, 0.08] },
    pinky: { spread: -0.16, curl: [0.12, 0.14, 0.1] },
  },
  relaxed: {
    thumb: { abduct: -0.45, yaw: 0.65, curl: [0.22, 0.28, 0.2] },
    index: { spread: 0.06, curl: [0.28, 0.36, 0.24] },
    middle: { spread: 0.01, curl: [0.34, 0.42, 0.28] },
    ring: { spread: -0.03, curl: [0.4, 0.48, 0.32] },
    pinky: { spread: -0.08, curl: [0.46, 0.54, 0.36] },
  },
  power: {
    thumb: { abduct: -0.32, yaw: 0.95, curl: [0.48, 0.65, 0.55] },
    index: { spread: 0.03, curl: [0.85, 1.15, 0.85] },
    middle: { spread: 0.0, curl: [0.92, 1.22, 0.9] },
    ring: { spread: -0.02, curl: [0.95, 1.25, 0.92] },
    pinky: { spread: -0.05, curl: [0.98, 1.28, 0.95] },
  },
  pinch: {
    thumb: { abduct: -0.3, yaw: 1.08, curl: [0.38, 0.52, 0.42] },
    index: { spread: 0.04, curl: [0.68, 0.88, 0.65] },
    middle: { spread: -0.02, curl: [0.32, 0.4, 0.26] },
    ring: { spread: -0.04, curl: [0.48, 0.6, 0.4] },
    pinky: { spread: -0.07, curl: [0.58, 0.7, 0.48] },
  },
  tripod: {
    thumb: { abduct: -0.32, yaw: 1.02, curl: [0.36, 0.5, 0.42] },
    index: { spread: 0.04, curl: [0.64, 0.85, 0.6] },
    middle: { spread: 0.0, curl: [0.66, 0.88, 0.62] },
    ring: { spread: -0.04, curl: [0.88, 1.12, 0.8] },
    pinky: { spread: -0.07, curl: [0.92, 1.16, 0.84] },
  },
  point: {
    thumb: { abduct: -0.25, yaw: 0.95, curl: [0.45, 0.6, 0.45] },
    index: { spread: 0.03, curl: [0.06, 0.08, 0.05] },
    middle: { spread: -0.02, curl: [1.05, 1.25, 0.95] },
    ring: { spread: -0.04, curl: [1.1, 1.3, 0.98] },
    pinky: { spread: -0.07, curl: [1.12, 1.32, 1.0] },
  },
};
