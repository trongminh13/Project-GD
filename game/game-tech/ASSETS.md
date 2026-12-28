# Hướng dẫn thay thế mô hình 3D, VRM, giọng nói & âm thanh (Phase 2)

Mặc định toàn bộ mô hình 3D, cô giáo, giọng nói/khẩu hình và hiệu ứng âm thanh đều có **fallback procedural** chạy ngay không cần tải thêm file. Khi bạn có tài nguyên Phase 2, chỉ cần thả file vào đúng thư mục dưới đây và chạy `npm run build`.

---

## 1. Mô hình cô giáo VRM (`src/assets/vrm/teacher.vrm`)
- Đặt file tại: `src/assets/vrm/teacher.vrm`.
- Engine dùng `@pixiv/three-vrm` để tự động:
  - Chớp mắt định kỳ (`blink`).
  - Mấp máy khẩu hình `"aa"` theo độ lớn âm lượng (RMS) của file giọng nói đang phát.
  - Đưa mắt nhìn theo món đồ học sinh đang cầm (`lookAt`).
  - Xếp tư thế khoanh tay khi nghỉ và cử chỉ vẫy/chỉ/vỗ tay qua xương humanoid.
- **Lưu ý tối ưu cho mobile khi xuất từ VRoid Studio:**
  - Giảm đa giác (**≤ 15.000 triangles**), gộp texture atlas về **512×512** hoặc **1024×1024**.
  - **Tắt SpringBone** (nên dùng kiểu tóc gọn/búi) để tiết kiệm CPU trên Android giá rẻ.
  - **Không dùng `gltfpack` / Draco** trực tiếp lên file `.vrm` vì có thể làm mất dữ liệu mở rộng VRM (`VRMC_vrm`).

---

## 2. Mô hình linh kiện & dụng cụ (`.glb`)
Đặt file `.glb` vào `src/assets/models/<partId>.glb` (hỗ trợ cả `.glb` nén **Meshopt**):

- **Bộ mạch điện**: `battery_holder.glb`, `battery_aa_1.glb`, `battery_aa_2.glb`, `wire_red.glb`, `wire_yellow.glb`, `wire_black.glb`, `switch.glb`, `bulb_socket.glb`, `bulb.glb`, `led_module.glb`, `multimeter.glb`, `pliers.glb`
- **Bộ cơ khí**: `base_plate.glb`, `motor.glb`, `bracket_1.glb`, `axle.glb`, `gear_small.glb`, `gear_big.glb`, `wheel_1.glb`, `screwdriver.glb`, `wrench.glb`

**Quy ước khi xuất từ Blender / FreeCAD:**
- Đơn vị: **mét**, `Apply Transform` (scale `1, 1, 1`), trục `+Y` hướng lên, `+Z` hướng về phía học sinh, gốc `(0, 0, 0)` ở mặt đáy tiếp xúc bàn.
- Cấu hình toạ độ cổng nối (`ports`), điểm nắm (`grip`), vị trí trên bàn (`home`), tên hiển thị và giọng nói của từng món nằm hoàn toàn trong [src/parts/parts.config.json](file:///c:/Users/Trong%20Minh/Downloads/rophim/game/src/parts/parts.config.json). Thêm món mới chỉ cần thêm 1 mục JSON + thả `.glb` tương ứng.

---

## 3. Giọng nói cô giáo (`src/assets/voice/`)
- Hỗ trợ **`.m4a` (AAC)** và **`.mp3`** (tránh `.ogg` nếu cần hỗ trợ máy iOS < 18.4).
- Đặt tên file trùng theo `voiceKey` hoặc `id` món đồ:
  - `intro_circuit.mp3` / `.m4a` — Lời chào bộ Mạch điện
  - `intro_mechanic.mp3` / `.m4a` — Lời chào bộ Cơ khí
  - `battery_holder.mp3`, `bulb.mp3`, `multimeter.mp3`, ... — Thuyết minh khi học sinh nhặt món đồ
  - `complete_circuit.mp3`, `complete_mechanic.mp3` — Khen thưởng khi hoàn thành
- Khi đổi món giữa chừng, `VoicePlayer` sẽ dừng ngay câu thoại cũ để phát câu mới và đồng bộ khẩu hình `"aa"` qua `WebAudio AnalyserNode`.

---

## 4. Hiệu ứng âm thanh UI (`src/assets/sfx/`)
Đặt file `.mp3` ngắn (< 1 giây) vào `src/assets/sfx/`: `pop.mp3`, `snap.mp3`, `buzz.mp3`, `chime.mp3`, `whoosh.mp3`, `ratchet.mp3`.

---

## 5. Ghi công giấy phép
Mỗi file tải từ Sketchfab / Kenney / Poly Haven phải được ghi lại nguồn và giấy phép vào [CREDITS.md](file:///c:/Users/Trong%20Minh/Downloads/rophim/game/CREDITS.md) ngay lúc tải.
