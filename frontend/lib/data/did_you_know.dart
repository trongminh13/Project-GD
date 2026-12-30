import 'dart:math';

class DidYouKnow {
  const DidYouKnow(this.subject, this.text);

  final String subject;
  final String text;
}

const List<DidYouKnow> kDidYouKnow = [
  // Hóa học
  DidYouKnow('chemistry', 'Tắt đèn cồn bằng cách đậy nắp, không thổi.'),
  DidYouKnow('chemistry', 'Không khí có khoảng 78% là khí nitơ.'),
  DidYouKnow('chemistry', 'Kim cương và than chì đều được tạo từ cacbon.'),
  DidYouKnow('chemistry', 'Ký hiệu Au của vàng đến từ tiếng Latin "aurum".'),
  DidYouKnow('chemistry', 'Ký hiệu Fe của sắt đến từ tiếng Latin "ferrum".'),
  DidYouKnow('chemistry', 'Chất nhuộm quỳ tím truyền thống được lấy từ địa y.'),
  DidYouKnow(
    'chemistry',
    'Mỗi phân tử nước gồm 2 nguyên tử hiđro và 1 nguyên tử oxi.',
  ),
  DidYouKnow(
    'chemistry',
    'Nước đá nổi vì nhẹ hơn nước lỏng khi cùng thể tích.',
  ),
  DidYouKnow(
    'chemistry',
    'Nhiều dụng cụ thí nghiệm làm bằng thủy tinh chịu nhiệt borosilicat.',
  ),
  DidYouKnow(
    'chemistry',
    'Muốn ngửi hóa chất, hãy dùng tay vẫy nhẹ, đừng ghé sát mũi.',
  ),
  DidYouKnow(
    'chemistry',
    'Khi pha loãng axit, rót từ từ axit vào nước, không làm ngược lại.',
  ),
  DidYouKnow('chemistry', 'Bọt trong nước ngọt có ga là khí cacbonic.'),

  // Vật lý
  DidYouKnow(
    'physics',
    'Ánh sáng đi được gần 300.000 km mỗi giây trong chân không.',
  ),
  DidYouKnow(
    'physics',
    'Ánh sáng từ Mặt Trời mất khoảng 8 phút để đến Trái Đất.',
  ),
  DidYouKnow('physics', 'Âm thanh không truyền được trong chân không.'),
  DidYouKnow(
    'physics',
    'Âm thanh truyền trong nước nhanh hơn trong không khí.',
  ),
  DidYouKnow(
    'physics',
    'Ta thấy chớp trước khi nghe sấm vì ánh sáng nhanh hơn âm thanh.',
  ),
  DidYouKnow(
    'physics',
    'Ống hút trong cốc nước trông như bị gãy do khúc xạ ánh sáng.',
  ),
  DidYouKnow(
    'physics',
    'Cầu vồng xuất hiện khi ánh sáng khúc xạ và phản xạ trong giọt nước.',
  ),
  DidYouKnow('physics', 'Ánh sáng trắng gồm nhiều màu trộn lại với nhau.'),
  DidYouKnow(
    'physics',
    'Mặt Trăng không tự phát sáng mà phản chiếu ánh sáng Mặt Trời.',
  ),
  DidYouKnow(
    'physics',
    'Ảnh trong gương phẳng cách gương đúng bằng khoảng cách từ vật đến gương.',
  ),
  DidYouKnow('physics', 'Nam châm nào cũng có cực Bắc và cực Nam.'),
  DidYouKnow(
    'physics',
    'Trên Mặt Trăng, em chỉ nặng khoảng 1/6 so với trên Trái Đất.',
  ),

  // Âm nhạc
  DidYouKnow('music_rhythm', 'Đàn piano tiêu chuẩn có 88 phím.'),
  DidYouKnow(
    'music_rhythm',
    'Bảy tên nốt cơ bản là Đồ, Rê, Mi, Pha, Son, La, Si.',
  ),
  DidYouKnow(
    'music_rhythm',
    'Phím đen trên đàn piano xếp thành từng nhóm 2 và 3 phím.',
  ),
  DidYouKnow('music_rhythm', 'Nốt Đồ nằm ngay bên trái nhóm 2 phím đen.'),
  DidYouKnow('music_rhythm', 'Một nốt trắng dài bằng hai nốt đen.'),
  DidYouKnow('music_rhythm', 'Một nốt tròn dài bằng bốn nốt đen.'),
  DidYouKnow('music_rhythm', 'Dấu chấm sau nốt nhạc làm nốt dài thêm một nửa.'),
  DidYouKnow('music_rhythm', 'Dây đàn rung càng nhanh thì âm càng cao.'),
  DidYouKnow(
    'music_rhythm',
    'Bên trong đàn piano có những chiếc búa nhỏ gõ vào dây.',
  ),
  DidYouKnow(
    'music_rhythm',
    'Hai nốt cách nhau một quãng tám có tần số gấp đôi nhau.',
  ),
  DidYouKnow(
    'music_rhythm',
    'Nốt La thường dùng để so dây có tần số 440 Hz.',
  ),
  DidYouKnow('music_rhythm', 'Đàn bầu của Việt Nam chỉ có một dây.'),

  // Công nghệ
  DidYouKnow('tech_lab', 'Máy tính lưu thông tin bằng hai chữ số 0 và 1.'),
  DidYouKnow('tech_lab', 'Một byte gồm 8 bit.'),
  DidYouKnow('tech_lab', 'CPU được ví như "bộ não" của máy tính.'),
  DidYouKnow('tech_lab', 'Dữ liệu trong RAM sẽ mất khi tắt máy.'),
  DidYouKnow(
    'tech_lab',
    'Ada Lovelace thường được coi là lập trình viên đầu tiên.',
  ),
  DidYouKnow(
    'tech_lab',
    'Năm 1947, người ta tìm thấy một con bướm đêm kẹt trong máy tính.',
  ),
  DidYouKnow('tech_lab', 'Tim Berners-Lee là người phát minh ra World Wide Web.'),
  DidYouKnow('tech_lab', 'Mạch điện phải khép kín thì bóng đèn mới sáng.'),
  DidYouKnow('tech_lab', 'Đồng được dùng làm dây điện vì dẫn điện rất tốt.'),
  DidYouKnow('tech_lab', 'Động cơ điện biến điện năng thành chuyển động.'),
  DidYouKnow(
    'tech_lab',
    'Đèn LED tốn ít điện hơn nhiều so với bóng đèn sợi đốt.',
  ),
  DidYouKnow(
    'tech_lab',
    'Mật khẩu dài và khó đoán giúp bảo vệ tài khoản tốt hơn.',
  ),
];

/// Bốc ngẫu nhiên kiểu "rút bài": hiện hết bộ rồi mới lặp lại.
class DidYouKnowPicker {
  DidYouKnowPicker({Random? random}) : _random = random ?? Random();

  final Random _random;
  final Map<String, List<DidYouKnow>> _bags = {};
  DidYouKnow? _last;

  /// [subject] để trống hoặc không khớp môn nào thì lấy từ tất cả.
  DidYouKnow next({String? subject}) {
    final matched = kDidYouKnow.where((e) => e.subject == subject).toList();
    final key = matched.isEmpty ? 'all' : subject!;
    final bag = _bags.putIfAbsent(key, () => []);

    if (bag.isEmpty) {
      bag.addAll(matched.isEmpty ? kDidYouKnow : matched);
      bag.shuffle(_random);
      // Tránh lặp ngay câu vừa hiện khi xáo lại bộ.
      if (bag.length > 1 && identical(bag.last, _last)) {
        bag.insert(0, bag.removeLast());
      }
    }
    return _last = bag.removeLast();
  }
}

/// Dùng chung một đối tượng để không bị lặp giữa các lần loading.
final didYouKnowPicker = DidYouKnowPicker();
