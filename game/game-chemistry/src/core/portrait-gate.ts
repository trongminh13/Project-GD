/**
 * Cổng xoay màn hình ngang trên thiết bị cảm ứng cầm dọc.
 * Chỉ chặn khi `portrait` VÀ `pointer: coarse` để không ảnh hưởng trình duyệt desktop hẹp dọc.
 */
export const PORTRAIT_GATE_QUERY = '(orientation: portrait) and (pointer: coarse)';

export function createPortraitOverlay(): HTMLDivElement {
  const overlay = document.createElement('div');
  overlay.className = 'portrait-overlay';
  overlay.setAttribute('role', 'dialog');
  overlay.setAttribute('aria-live', 'polite');

  const phone = document.createElement('div');
  phone.className = 'phone-icon';

  const msg = document.createElement('p');
  msg.textContent = 'Hãy xoay ngang điện thoại để thực hành tốt nhất';

  overlay.append(phone, msg);
  return overlay;
}
