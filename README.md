# Gunny 3.0 Mobile — iOS Ruffle Client (`.IPA` cài qua ESign)

Ứng dụng iOS chạy **Ruffle Flash 100% nguyên bản** (**Swift + WKWebView Ruffle + WebGL HD/Retina + Taptic Engine • ARM64 • iOS 15.0+**) kết nối trực tiếp tới máy chủ **Gunny 3.0 PC**:
- Khoá cứng màn hình ngang (Landscape Fullscreen), ẩn thanh trạng thái & chống tắt màn hình giữa trận.
- Kết nối kép: **Tự động dò tìm Server PC qua Wi-Fi / Hotspot LAN (~1ms)** và **Quét Mã QR Cloudflare 4G/5G** từ `GunnyClient.exe` hoặc `Bat_Server_Cho_iPhone.bat`.
- Tích hợp **Tay Cầm Cảm Ứng tuỳ biến** (D-Pad trượt ngón tay, phím `SPACE` giữ gồng/nhả bắn, phím đạo cụ `+2`, `+1`, `50%`, `x3`, `POW`, `Bay`, `Bỏ lượt`), rung **Taptic Engine**, giữ `0.5s` = Chuột phải chỉnh số lượng đá Tiệm Rèn, và hỗ trợ **Host Key** cho chủ phòng.

## Tải file `.ipa` cài vào ESign

1. **Bản chính khuyên dùng (`full-offline-latest` — ~320 MB):**
   - Tải **`Gunny30_FullOffline.ipa`** ở tab **Releases -> `full-offline-latest`**.
   - Nhúng sẵn **`GameAssets.pak` (11.500+ tài nguyên Ruffle/SWF/PNG/Audio/XML)** phục vụ nội bộ tức thì `0ms` tại `127.0.0.1:19880`, Full HD+ Retina `@3x`, `32 FPS`, chỉ cần bật `Bat_Server_Cho_iPhone.bat` trên PC là tự tìm thấy phòng.
2. **Bản phụ siêu nhẹ (`esign-latest` — ~1.7 MB):**
   - Tải **`Gunny30_Unsigned.ipa`** ở tab **Releases -> `esign-latest`** (nếu muốn bộ cài nhỏ gọn và tải toàn bộ tài nguyên trực tiếp qua Server PC / Cloudflare).
3. Mở ứng dụng **ESign** trên iPhone/iPad -> **Nhập (Import)** file `.ipa` -> Ký chứng chỉ (**Signature**) -> **Cài đặt (Install)**.
