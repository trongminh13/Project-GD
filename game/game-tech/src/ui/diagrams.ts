import type { KitId } from '../core/Bridge';

export function getDiagramSvg(kit: KitId): string {
  if (kit === 'circuit') {
    return `
      <svg viewBox="0 0 360 190" class="diagram-svg" aria-label="Sơ đồ mạch điện chiếu sáng">
        <rect x="8" y="8" width="344" height="174" rx="12" fill="#132238" stroke="#3b5b84" stroke-width="2"/>
        <!-- Loop -->
        <path d="M 70 55 L 155 55 M 205 55 L 290 55 L 290 135 L 205 135 M 155 135 L 70 135 L 70 106 M 70 84 L 70 55"
              fill="none" stroke="#60a5fa" stroke-width="3.5" stroke-linecap="round"/>
        <!-- Battery 2xAA (left) -->
        <line x1="52" y1="84" x2="88" y2="84" stroke="#f87171" stroke-width="4"/>
        <line x1="60" y1="106" x2="80" y2="106" stroke="#e2e8f0" stroke-width="4"/>
        <text x="26" y="99" fill="#fca5a5" font-size="13" font-weight="700">3V</text>
        <!-- Switch (top) -->
        <circle cx="155" cy="55" r="5" fill="#fbbf24"/>
        <circle cx="205" cy="55" r="5" fill="#fbbf24"/>
        <line x1="155" y1="55" x2="198" y2="38" stroke="#fbbf24" stroke-width="3.5" stroke-linecap="round"/>
        <text x="180" y="28" text-anchor="middle" fill="#fde68a" font-size="12" font-weight="600">Công tắc</text>
        <!-- Bulb (bottom) -->
        <circle cx="180" cy="135" r="20" fill="#1e293b" stroke="#facc15" stroke-width="3"/>
        <line x1="167" y1="122" x2="193" y2="148" stroke="#facc15" stroke-width="2.5"/>
        <line x1="193" y1="122" x2="167" y2="148" stroke="#facc15" stroke-width="2.5"/>
        <text x="180" y="172" text-anchor="middle" fill="#fef08a" font-size="12" font-weight="600">Đui + Bóng đèn (hoặc LED)</text>
        <!-- Wire hints -->
        <text x="314" y="98" text-anchor="middle" fill="#93c5fd" font-size="11">Dây</text>
      </svg>
      <ol class="diagram-steps">
        <li class="diagram-step"><span class="diagram-step-num">1</span>Lắp 2 viên Pin AA vào Đế pin</li>
        <li class="diagram-step"><span class="diagram-step-num">2</span>Nối Dây đỏ từ Đế pin sang Công tắc</li>
        <li class="diagram-step"><span class="diagram-step-num">3</span>Nối Dây vàng tới Đui + Bóng đèn</li>
        <li class="diagram-step"><span class="diagram-step-num">4</span>Nối Dây đen khép kín mạch về Đế pin</li>
      </ol>
    `;
  }

  return `
    <svg viewBox="0 0 360 190" class="diagram-svg" aria-label="Sơ đồ hộp số bánh răng">
      <rect x="8" y="8" width="344" height="174" rx="12" fill="#162332" stroke="#475569" stroke-width="2"/>
      <!-- Base plate -->
      <rect x="44" y="132" width="272" height="16" rx="4" fill="#94a3b8"/>
      <text x="180" y="166" text-anchor="middle" fill="#cbd5e1" font-size="12" font-weight="600">Tấm đế đục lỗ (siết chặt bằng Tua vít / Cờ lê)</text>
      <!-- Motor (left) -->
      <rect x="74" y="86" width="52" height="44" rx="6" fill="#f97316"/>
      <line x1="126" y1="108" x2="148" y2="108" stroke="#e2e8f0" stroke-width="5"/>
      <text x="100" y="77" text-anchor="middle" fill="#fdba74" font-size="11" font-weight="600">Động cơ</text>
      <!-- Small gear -->
      <circle cx="152" cy="102" r="20" fill="#cbd5e1" stroke="#475569" stroke-width="3" stroke-dasharray="5 3"/>
      <text x="152" y="55" text-anchor="middle" fill="#e2e8f0" font-size="11">20 răng</text>
      <!-- Big gear -->
      <circle cx="208" cy="102" r="34" fill="#eab308" stroke="#713f12" stroke-width="3" stroke-dasharray="6 3"/>
      <text x="208" y="55" text-anchor="middle" fill="#fde047" font-size="11">40 răng</text>
      <!-- Bracket & wheel -->
      <rect x="248" y="92" width="14" height="40" rx="3" fill="#3b82f6"/>
      <line x1="208" y1="102" x2="290" y2="102" stroke="#e2e8f0" stroke-width="5"/>
      <circle cx="292" cy="102" r="22" fill="#ef4444" stroke="#1e293b" stroke-width="6"/>
      <text x="292" y="70" text-anchor="middle" fill="#fca5a5" font-size="11" font-weight="600">Bánh xe</text>
    </svg>
    <ol class="diagram-steps">
      <li class="diagram-step"><span class="diagram-step-num">1</span>Gắn Động cơ &amp; Giá đỡ lên Tấm đế</li>
      <li class="diagram-step"><span class="diagram-step-num">2</span>Dùng Tua vít / Cờ lê siết chặt vít</li>
      <li class="diagram-step"><span class="diagram-step-num">3</span>Luồn Trục thép qua Giá đỡ</li>
      <li class="diagram-step"><span class="diagram-step-num">4</span>Lắp Bánh răng nhỏ, lớn &amp; Bánh xe</li>
    </ol>
  `;
}
