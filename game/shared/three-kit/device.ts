/**
 * Phát hiện thiết bị cảm ứng (chỉ dựa trên phần cứng/pointer coarse để tránh false positive trên desktop hẹp).
 */
export function isTouchDevice(): boolean {
  return (
    typeof navigator !== 'undefined' &&
    ((navigator.maxTouchPoints ?? 0) > 0 ||
      (typeof window !== 'undefined' &&
        Boolean(window.matchMedia?.('(pointer: coarse)').matches)))
  );
}

/**
 * Bước lưới SDF mặc định: 0.036 trên thiết bị cảm ứng để vào game nhanh, 0.024 trên desktop để da mịn hơn.
 */
export function getDefaultHandVoxelStep(): number {
  return isTouchDevice() ? 0.036 : 0.024;
}
