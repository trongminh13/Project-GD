import { describe, expect, it } from 'vitest';
import { computeCalibrationOffsetMs } from '../src/core/calibration';

describe('calibration', () => {
  it('tính độ lệch trung bình sau 8 nhịp và loại bỏ outlier cực đoan', () => {
    const offsets = [120, 115, 125, 118, 122, 119, 121, 900]; // 1 nhịp lỡ tay 900ms
    expect(computeCalibrationOffsetMs(offsets)).toBe(120);
  });

  it('giới hạn giá trị trong [-300, 450] ms', () => {
    expect(computeCalibrationOffsetMs([600, 610, 605, 620])).toBe(450);
    expect(computeCalibrationOffsetMs([-500, -480, -490, -510])).toBe(-300);
  });

  it('trả 0 khi chưa có nhịp nào', () => {
    expect(computeCalibrationOffsetMs([])).toBe(0);
  });
});
