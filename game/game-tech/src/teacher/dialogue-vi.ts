import type { KitId } from '../core/bridge';

export const KIT_INTRO: Record<KitId, string> = {
  circuit:
    'Chào em! Hôm nay chúng ta thực hành lắp mạch điện chiếu sáng. Em chạm vào từng món đồ để lấy lên nhé.',
  mechanic:
    'Chào em! Hôm nay mình cùng lắp mô hình truyền động bánh răng cơ khí. Em hãy chọn tấm đế đục lỗ trước nhé.',
};

export const PART_PICK_DIALOGUE: Record<string, string> = {
  battery_holder:
    'Đây là đế pin 2×AA. Nó có cực dương màu đỏ và cực âm màu đen để cấp nguồn 3V cho mạch.',
  battery_aa_1:
    'Đây là pin AA 1,5V. Em hãy lắp hai viên pin vào đế pin để đủ điện áp 3V nhé!',
  battery_aa_2:
    'Viên pin AA 1,5V thứ hai này giúp mạch có đủ nguồn điện ổn định.',
  wire_red:
    'Dây nối màu đỏ thường dùng cho cực dương, có hai kẹp cá sấu ở hai đầu để kẹp vào chốt nối.',
  wire_yellow:
    'Dây nối màu vàng dùng để nối chuyển tiếp giữa công tắc và đui đèn rất gọn.',
  wire_black:
    'Dây nối màu đen thường dùng nối về cực âm của nguồn điện.',
  switch:
    'Đây là công tắc gạt, giúp đóng hoặc ngắt dòng điện trong mạch một cách an toàn.',
  bulb_socket:
    'Đui đèn giữ bóng đèn chắc chắn và có hai chốt kim loại để kẹp dây dẫn.',
  bulb:
    'Bóng đèn 3V phát sáng khi có dòng điện chạy qua dây tóc bên trong.',
  led_module:
    'Đây là mô-đun đèn LED tiết kiệm điện. Em có thể lắp thay hoặc song song trong mạch!',
  multimeter:
    'Đồng hồ vạn năng dùng để đo hiệu điện thế. Em cầm nó chạm vào đế pin để kiểm tra số vôn nhé!',
  pliers:
    'Kìm tuốt dây giúp tách lớp vỏ nhựa cách điện khi cần nối dây trần.',

  base_plate:
    'Tấm đế đục lỗ là khung đỡ chính cho toàn bộ mô hình cơ khí.',
  bracket_1:
    'Giá đỡ chữ L giúp giữ trục quay cố định vuông góc với mặt tấm đế.',
  axle:
    'Đây là trục thép truyền chuyển động quay từ bánh răng tới bánh xe.',
  wheel_1:
    'Bánh xe nhận chuyển động quay từ trục để thực hiện công cơ học.',
  gear_big:
    'Bánh răng lớn 40 răng giúp giảm tốc và tăng lực kéo khi ăn khớp với bánh răng nhỏ.',
  gear_small:
    'Bánh răng nhỏ 20 răng gắn lên trục động cơ, truyền chuyển động sang bánh răng lớn với tỉ số 1:2.',
  motor:
    'Động cơ điện mini biến đổi điện năng thành chuyển động quay cho hệ bánh răng.',
  screwdriver:
    'Tua vít dùng để siết chặt các khớp lắp trên tấm đế cho mô hình vững chắc.',
  wrench:
    'Cờ lê dùng để vặn chặt bu-lông và đai ốc khi lắp giá đỡ hoặc động cơ.',
};

export const CONNECT_SUCCESS_LINES = [
  'Tuyệt vời! Hai chi tiết đã khớp vào nhau rất gọn.',
  'Chính xác rồi! Em làm khéo tay lắm.',
  'Đúng khớp rồi đó, mình tiếp tục bước tiếp theo nhé!',
];

export const LESSON_COMPLETE_LINES: Record<KitId, string> = {
  circuit:
    'Xuất sắc! Bóng đèn đã sáng rực rỡ, em đã hoàn thành mạch điện kín rồi đấy!',
  mechanic:
    'Hoàn hảo! Hệ truyền động bánh răng 1:2 quay rất êm, em đã hoàn thành mô hình cơ khí!',
};

export const IDLE_HINT_PREFIX = 'Gợi ý nhỏ cho em: ';
export const LOOSE_MOUNT_REMINDER =
  'Chi tiết đã đặt lên đế rồi, em nhớ dùng tua vít hoặc cờ lê để siết chặt vít nhé!';
