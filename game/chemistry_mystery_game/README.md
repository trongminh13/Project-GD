# Phòng thí nghiệm mất nhãn — Flutter

Game mobile Flutter dạng portrait, full-screen immersive. Có nhân vật Tiến sĩ An được vẽ bằng `CustomPainter`, lọ hóa chất không nhãn, phép thử quỳ tím/pH/độ dẫn điện, 10 vòng, đồng hồ đếm ngược và tính điểm.

## Chạy game

```bash
flutter create chemistry_mystery_game
# Thay lib/main.dart bằng file main.dart trong thư mục này
flutter run
```

Không cần package ngoài. App tự bật chế độ immersive sticky và khóa màn hình dọc.

> Đây là game học tập mô phỏng. Các phép thử và kết quả được giản lược để phục vụ gameplay; không dùng làm hướng dẫn thao tác với hóa chất thực tế.
