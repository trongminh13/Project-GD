export type ChemicalCategory = 'Axit' | 'Axit yếu' | 'Bazơ' | 'Muối' | 'Trung tính';
export type LitmusColor = 'đỏ' | 'xanh' | 'không đổi';
export type ToolId = 'litmus' | 'ph' | 'conductivity';
export type SenseId = 'observe' | 'smell';
export type ConductivityLevel = 'high' | 'low' | 'none';

export interface ChemicalSample {
  id: string;
  name: string;
  shortName: string;
  formula: string;
  category: ChemicalCategory;
  ph: number;
  litmus: LitmusColor;
  conductivity: ConductivityLevel;
  conductivityText: string;
  observeText: string;
  smellText: string;
  color: string;
  explanation: string;
}

export interface ReagentBottle {
  id: string;
  name: string;
  formula: string;
  color: string;
  ph: number;
}

export type ReactionFxType = 'bubbles' | 'precipitate' | 'glow' | 'steam';

export interface ReactionMission {
  id: string;
  kind: 'reaction';
  title: string;
  goal: string;
  hint: string;
  equation: string;
  phenomenon: string;
  reagents: [string, string];
  needsHeat: boolean;
  resultColor: string;
  fx: ReactionFxType[];
  /** Hiệu ứng & màu ngay khi rót đủ thuốc thử (trước khi đun nóng, nếu có). */
  reagentFx?: ReactionFxType[];
  reagentResultColor?: string;
  /** Kết quả sau khi đun nóng (VD: Cu(OH)₂ xanh → CuO đen). */
  heatedResultColor?: string;
  heatFx?: ReactionFxType[];
  heatEquation?: string;
  heatPhenomenon?: string;
  maxScore: number;
}

export interface IdentifyMission {
  id: string;
  kind: 'identify';
  title: string;
  goal: string;
  hint: string;
  targetId: string;
  candidateIds: string[];
  requiredTools: ToolId[];
  maxScore: number;
}

export type LabMission = IdentifyMission | ReactionMission;

/** 6 mẫu chất gốc được bảo toàn đầy đủ từ chemistry-mystery.html (pH phân biệt rõ) */
export const ORIGINAL_SAMPLES: readonly ChemicalSample[] = [
  {
    id: 'citric',
    name: 'Nước chanh mô phỏng',
    shortName: 'Nước chanh',
    formula: 'C₆H₈O₇',
    category: 'Axit',
    ph: 2.2,
    litmus: 'đỏ',
    conductivity: 'low',
    conductivityText: 'Dẫn điện yếu (axit hữu cơ mô phỏng).',
    observeText: 'Dung dịch vàng nhạt, hơi đục nhẹ.',
    smellText: 'Mùi thơm dịu đặc trưng của chanh tươi (mô phỏng an toàn).',
    color: '#ffc857',
    explanation:
      'Môi trường axit mạnh hơn giấm (pH ≈ 2.2) làm quỳ tím chuyển đỏ và có mùi chanh đặc trưng.',
  },
  {
    id: 'base',
    name: 'Dung dịch bazơ mô phỏng',
    shortName: 'Bazơ',
    formula: 'NaOH (mô phỏng)',
    category: 'Bazơ',
    ph: 12.5,
    litmus: 'xanh',
    conductivity: 'high',
    conductivityText: 'Dẫn điện khá tốt nhờ ion tự do.',
    observeText: 'Dung dịch trong suốt màu xanh nhạt.',
    smellText: 'Không mùi (chỉ mô phỏng, tuyệt đối không ngửi hóa chất thật).',
    color: '#7b9cff',
    explanation:
      'Bazơ mạnh (pH ≈ 12.5) làm quỳ tím chuyển xanh. Trong thực tế không chạm hoặc nếm hóa chất.',
  },
  {
    id: 'salt',
    name: 'Nước muối',
    shortName: 'Nước muối',
    formula: 'NaCl',
    category: 'Muối',
    ph: 7,
    litmus: 'không đổi',
    conductivity: 'high',
    conductivityText: 'Dung dịch dẫn điện tốt hơn nước tinh khiết.',
    observeText: 'Dung dịch trong suốt, không cặn, không bọt khí.',
    smellText: 'Không mùi.',
    color: '#b8e0d2',
    explanation:
      'Muối ăn tan tạo ion trong nước nên dung dịch có thể dẫn điện.',
  },
  {
    id: 'water',
    name: 'Nước tinh khiết',
    shortName: 'Nước',
    formula: 'H₂O',
    category: 'Trung tính',
    ph: 7,
    litmus: 'không đổi',
    conductivity: 'none',
    conductivityText: 'Độ dẫn điện rất thấp.',
    observeText: 'Chất lỏng hoàn toàn trong suốt, không màu.',
    smellText: 'Không mùi.',
    color: '#8bd3e6',
    explanation:
      'Nước tinh khiết gần trung tính và có độ dẫn điện rất thấp.',
  },
  {
    id: 'vinegar',
    name: 'Giấm ăn mô phỏng',
    shortName: 'Giấm ăn',
    formula: 'CH₃COOH',
    category: 'Axit',
    ph: 3.0,
    litmus: 'đỏ',
    conductivity: 'low',
    conductivityText: 'Dẫn điện yếu (axit axetic).',
    observeText: 'Dung dịch màu vàng hổ phách nhạt, trong.',
    smellText: 'Mùi chua gắt đặc trưng của giấm ăn (mô phỏng an toàn).',
    color: '#f4a261',
    explanation:
      'Axit axetic (pH ≈ 3.0) tạo vị chua và mùi chua gắt đặc trưng của giấm.',
  },
  {
    id: 'soda',
    name: 'Nước soda mô phỏng',
    shortName: 'Nước soda',
    formula: 'H₂CO₃',
    category: 'Axit yếu',
    ph: 4.2,
    litmus: 'đỏ',
    conductivity: 'low',
    conductivityText: 'Dẫn điện rất yếu.',
    observeText: 'Màu hồng nhạt, có vài bọt khí CO₂ li ti bám thành lọ.',
    smellText: 'Không mùi hoặc hơi cay nhẹ do khí CO₂.',
    color: '#f9a8d4',
    explanation:
      'Axit cacbonic yếu (pH ≈ 4.2) màu hồng nhạt mô phỏng, hình thành khi CO₂ hòa tan trong nước.',
  },
];

/** Thuốc thử cho các phản ứng hóa học trực quan trên cốc thủy tinh + đèn cồn */
export const REAGENT_BOTTLES: readonly ReagentBottle[] = [
  { id: 'vinegar_r', name: 'Giấm ăn', formula: 'CH₃COOH', color: '#f4a261', ph: 3 },
  { id: 'nahco3', name: 'Baking soda', formula: 'NaHCO₃', color: '#dbeafe', ph: 8.5 },
  { id: 'hcl', name: 'Axit loãng', formula: 'HCl', color: '#fde68a', ph: 1.5 },
  { id: 'naoh_ind', name: 'Bazơ + Phenolphtalein', formula: 'NaOH', color: '#f472b6', ph: 12 },
  { id: 'cuso4', name: 'Đồng(II) sunfat', formula: 'CuSO₄', color: '#38bdf8', ph: 5 },
  { id: 'naoh', name: 'Natri hiđroxit', formula: 'NaOH', color: '#cbd5e1', ph: 12.5 },
];

export const TOOL_LABELS: Record<ToolId, string> = {
  litmus: 'Giấy quỳ',
  ph: 'Đo pH',
  conductivity: 'Dẫn điện',
};

export function findSample(id: string): ChemicalSample {
  return ORIGINAL_SAMPLES.find((s) => s.id === id) ?? ORIGINAL_SAMPLES[0];
}

export function findReagent(id: string): ReagentBottle {
  return REAGENT_BOTTLES.find((r) => r.id === id) ?? REAGENT_BOTTLES[0];
}

export function formatToolResult(sample: ChemicalSample, tool: ToolId): string {
  switch (tool) {
    case 'litmus':
      return `Quỳ tím chuyển ${sample.litmus.toUpperCase()}.`;
    case 'ph':
      return `pH ≈ ${sample.ph.toFixed(1)} (${
        sample.ph < 7 ? 'tính axit' : sample.ph > 7 ? 'tính bazơ' : 'trung tính'
      }).`;
    case 'conductivity':
      return sample.conductivityText;
  }
}

export function createDefaultMissions(): LabMission[] {
  return [
    {
      id: 'm1_identify_acid',
      kind: 'identify',
      title: 'Nhận diện mẫu axit',
      goal: 'Thử lọ mẫu bằng dụng cụ 3D để tìm chất.',
      hint: 'Chạm lọ mẫu để Quan sát/Ngửi, rồi thử Đo pH để phân biệt với giấm.',
      targetId: 'citric',
      candidateIds: ['citric', 'vinegar', 'base'],
      requiredTools: ['litmus', 'ph'],
      maxScore: 100,
    },
    {
      id: 'm2_identify_salt',
      kind: 'identify',
      title: 'Phân biệt muối và nước',
      goal: 'Dùng đầu đo Dẫn điện để xác định mẫu.',
      hint: 'Cả NaCl và H₂O đều trung tính — hãy thử Dẫn điện!',
      targetId: 'salt',
      candidateIds: ['water', 'salt', 'vinegar'],
      requiredTools: ['conductivity'],
      maxScore: 100,
    },
    {
      id: 'm3_rx_bubbles',
      kind: 'reaction',
      title: 'Tạo khí CO₂',
      goal: 'Rót CH₃COOH và NaHCO₃ vào cốc thủy tinh.',
      hint: 'Chạm lọ CH₃COOH → chạm cốc đích; làm tương tự với NaHCO₃.',
      equation: 'CH₃COOH + NaHCO₃ → CH₃COONa + H₂O + CO₂↑',
      phenomenon: 'Sủi bọt khí CO₂ không màu mạnh trong dung dịch.',
      reagents: ['vinegar_r', 'nahco3'],
      needsHeat: false,
      resultColor: '#e0f2fe',
      fx: ['bubbles', 'steam'],
      maxScore: 120,
    },
    {
      id: 'm4_rx_neutralize',
      kind: 'reaction',
      title: 'Trung hòa đổi màu',
      goal: 'Rót NaOH (hồng) và HCl vào cốc đích.',
      hint: 'Chạm lọ hồng NaOH → chạm cốc; rồi rót thêm HCl để mất màu.',
      equation: 'HCl + NaOH → NaCl + H₂O',
      phenomenon: 'Dung dịch từ hồng nhạt dần về trong suốt và ấm nhẹ.',
      reagents: ['naoh_ind', 'hcl'],
      needsHeat: false,
      resultColor: '#e2e8f0',
      fx: ['glow'],
      maxScore: 120,
    },
    {
      id: 'm5_rx_precipitate',
      kind: 'reaction',
      title: 'Tạo kết tủa xanh',
      goal: 'Rót CuSO₄ và NaOH vào cốc, sau đó bật đèn cồn.',
      hint: 'Rót đủ CuSO₄ và NaOH vào cốc → chạm đèn cồn để đun nhẹ.',
      equation: 'CuSO₄ + 2NaOH → Cu(OH)₂↓ + Na₂SO₄',
      phenomenon: 'Xuất hiện kết tủa xanh lam Cu(OH)₂ lắng xuống đáy cốc.',
      reagents: ['cuso4', 'naoh'],
      needsHeat: true,
      resultColor: '#0284c7',
      fx: ['precipitate', 'steam'],
      reagentFx: ['precipitate'],
      reagentResultColor: '#0284c7',
      heatedResultColor: '#111827',
      heatFx: ['precipitate', 'steam'],
      heatEquation: 'Cu(OH)₂ —(t°)→ CuO↓ + H₂O',
      heatPhenomenon: 'Khi đun nóng, kết tủa xanh lam Cu(OH)₂ chuyển dần sang màu đen CuO↓.',
      maxScore: 140,
    },
  ];
}
