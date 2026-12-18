# Tích hợp Game 3D vào Flutter (`webview_flutter`)

Game được build thành **1 file `dist/index.html` duy nhất**, nhúng thẳng vào Flutter assets — không cần mạng hay server ngoài.

> **Yêu cầu tối thiểu:** iOS **15.0+** (hỗ trợ WebGL2 ổn định trong WKWebView) và Android WebView hiện đại (Chrome 90+).  
> *Lưu ý:* Widget Dart mẫu chưa biên dịch thử trực tiếp trên máy này do chưa chạy qua dự án Flutter SDK cụ thể của bạn.

---

## Bước 1: Đặt thư mục vào dự án Flutter (`Project-GD`)

Copy toàn bộ thư mục `game` (bỏ `node_modules/` nếu đã chạy `npm install`, vì đã có `.gitignore`) đặt thành:

```
Project-GD/
└─ game/
   └─ game-tech/
      ├─ dist/index.html
      ├─ flutter_integration/tech_lab_game_view.dart
      └─ ...
```

Nếu có chỉnh sửa code hoặc thêm `.vrm`/`.glb`/`.m4a`, chạy build lại trong `game/game-tech`:

```bash
cd game/game-tech
npm install
npm run build
```

Kết quả tạo ra file `game/game-tech/dist/index.html`.

---

## Bước 2: Khai báo trong `pubspec.yaml` & `lib/`

1. Copy `game/game-tech/flutter_integration/tech_lab_game_view.dart` vào `lib/` trong app Flutter của bạn (ví dụ `lib/widgets/tech_lab_game_view.dart`).
2. Thêm package và **chỉ trỏ đúng file `dist/index.html`** (không trỏ cả thư mục `game/game-tech/` để tránh đóng gói nhầm `node_modules/`):

```yaml
dependencies:
  webview_flutter: ^4.9.0
  webview_flutter_android: ^4.0.0
  webview_flutter_wkwebview: ^3.15.0

flutter:
  assets:
    - game/game-tech/dist/index.html
```

---

## Bước 3: Sử dụng trong màn hình Flutter

```dart
final _gameKey = GlobalKey<TechLabGameViewState>();

@override
Widget build(BuildContext context) {
  return Scaffold(
    backgroundColor: const Color(0xFF0E1116),
    body: TechLabGameView(
      key: _gameKey,
      onEvent: (event) {
        debugPrint('Game event: $event');
        if (event['type'] == 'lessonComplete') {
          // Ví dụ: cộng điểm hoặc mở khoá bài học tiếp theo
        }
      },
    ),
  );
}
```

Gửi lệnh từ Flutter vào game:

```dart
_gameKey.currentState?.sendCommand({'type': 'setKit', 'kit': 'mechanic'});
_gameKey.currentState?.sendCommand({'type': 'teacherSay', 'text': 'Làm tốt lắm!'});
```

---

## Bảng giao thức JSON hai chiều

### Game → Flutter (`FlutterBridge`)
| `type` | Dữ liệu đi kèm | Ý nghĩa |
|---|---|---|
| `ready` | `version` | Game đã tải xong và sẵn sàng nhận lệnh |
| `itemPicked` | `id`, `name`, `kit`, `hand` | Học sinh vừa nhặt 1 món đồ lên tay phải |
| `itemPlaced` | `id` | Học sinh đặt món đồ xuống bàn |
| `partsConnected` | `a`, `b` | Hai chi tiết `a` và `b` vừa nối khớp với nhau |
| `connectFailed` | `a`, `b`, `reason` | Hai chi tiết không lắp vừa, kèm lời giải thích |
| `toolUsed` | `tool`, `target` | Học sinh dùng đồng hồ vạn năng / tua vít / cờ lê |
| `lessonComplete` | `kit`, `recipe` | Hoàn thành bài thực hành (đèn sáng hoặc hộp số quay) |
| `teacherSpeak` | `text` | Nội dung câu thoại cô giáo vừa nói |
| `error` | `message` | Thông báo lỗi nếu có |

### Flutter → Game (`window.RophimGame.command`)
| `type` | Tham số | Tác dụng |
|---|---|---|
| `setKit` | `kit: 'circuit' \| 'mechanic'` | Chuyển bộ dụng cụ Mạch điện / Cơ khí |
| `reset` | — | Tháo hết và xếp lại dụng cụ về vị trí ban đầu |
| `pause` / `resume` | — | Tạm dừng / tiếp tục vòng lặp render 3D |
| `teacherSay` | `text: string` | Cho cô giáo nói câu tuỳ chỉnh |
| `setQuality` | `level: 'auto' \| 'low' \| 'medium' \| 'high'` | Ép mức đồ hoạ hoặc để tự động theo FPS |
| `setMuted` | `muted: boolean` | Tắt / bật âm thanh |
| `setLabels` | `visible: boolean` | Ẩn / hiện nhãn tên nét đứt trên các bộ phận |
