import type { PartRuntime } from '../parts/types';

export interface SimpleAssemblyInfo {
  parts: Array<Pick<PartRuntime, 'def'> & { freePortKinds: string[] }>;
}

const SPECIFIC_REASONS: Record<string, string> = {
  'battery_aa+bulb':
    'Bóng đèn không gắn thẳng vào pin được. Em cần đui đèn và dây nối nhé!',
  'battery_aa+switch':
    'Pin không lắp trực tiếp vào công tắc được. Em đặt pin vào đế pin trước nhé!',
  'battery_aa+led_module':
    'Đèn LED cần nối qua dây từ đế pin, không gắn trực tiếp vào pin nhé!',
  'battery_aa+bulb_socket':
    'Pin cần đặt vào đế pin rồi nối dây sang đui đèn nhé!',
  'battery_holder+bulb':
    'Bóng đèn cần lắp vào đui đèn trước rồi mới nối dây vào đế pin!',
  'base_plate+gear_big':
    'Bánh răng phải lắp lên trục trước rồi mới gắn lên giá đỡ trên tấm đế.',
  'base_plate+gear_small':
    'Bánh răng nhỏ lắp trực tiếp lên trục động cơ hoặc trục quay, không gắn vào tấm đế.',
  'base_plate+wheel_1':
    'Bánh xe phải lắp lên trục quay trước nhé!',
  'gear_big+gear_small':
    'Hai bánh răng không tự dính vào nhau, em cần lắp chúng lên trục động cơ và trục giá đỡ.',
  'bracket_1+gear_big':
    'Bánh răng lớn lắp lên trục, còn trục mới xuyên qua ổ bi của giá đỡ nhé!',
  'bracket_1+gear_small':
    'Em hãy lắp trục vào giá đỡ trước, hoặc lắp bánh răng nhỏ vào trục động cơ.',
  'bracket_1+motor':
    'Động cơ gắn thẳng lên tấm đế đục lỗ, không gắn lên giá đỡ chữ L.',
};

function normalizeId(id: string): string {
  if (id === 'battery_aa_1' || id === 'battery_aa_2') return 'battery_aa';
  if (id.startsWith('wire_')) return 'wire';
  return id;
}

export function explainIncompatible(
  partsA: Array<{ id: string; name: string; isTool?: boolean; freeKinds: string[] }>,
  partsB: Array<{ id: string; name: string; isTool?: boolean; freeKinds: string[] }>
): string {
  const toolPart =
    partsA.find((p) => p.isTool) ?? partsB.find((p) => p.isTool);
  if (toolPart) {
    if (toolPart.id === 'screwdriver' || toolPart.id === 'wrench') {
      return `«${toolPart.name}» là dụng cụ cầm tay, dùng để siết chặt vít khi đã gắn giá đỡ hoặc động cơ lên tấm đế nhé.`;
    }
    if (toolPart.id === 'multimeter') {
      return '«Đồng hồ vạn năng» dùng để đo điện áp của đế pin (sau khi đã lắp pin).';
    }
    return `«${toolPart.name}» là dụng cụ hỗ trợ, không lắp trực tiếp vào mô hình được.`;
  }

  for (const pa of partsA) {
    for (const pb of partsB) {
      const pair = [normalizeId(pa.id), normalizeId(pb.id)].sort().join('+');
      if (SPECIFIC_REASONS[pair]) {
        return SPECIFIC_REASONS[pair];
      }
    }
  }

  const kindsA = new Set(partsA.flatMap((p) => p.freeKinds));
  const kindsB = new Set(partsB.flatMap((p) => p.freeKinds));
  if (kindsA.size === 0 || kindsB.size === 0) {
    return 'Các vị trí lắp đã dùng hết rồi, em thử món khác hoặc bấm Làm lại nhé.';
  }

  const labelA = partsA.length === 1 ? partsA[0].name : 'cụm linh kiện này';
  const labelB = partsB.length === 1 ? partsB[0].name : 'món đồ kia';
  return `«${labelA}» và «${labelB}» không lắp vừa với nhau. Em thử món khác nhé!`;
}
