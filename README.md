# Gunny 3.0 Mobile — iOS Client (`.IPA` cài qua ESign)

Gói mã nguồn ứng dụng iOS gốc (**Swift 5 • ARM64 • iOS 15.0+**) dành cho máy chủ **Gunny 3.0**:
- Khoá cứng màn hình ngang (Landscape Fullscreen), ẩn thanh trạng thái & chống tắt màn hình giữa trận.
- Kết nối kép: **Wi-Fi / Điểm truy cập cá nhân (Hotspot) ~1ms** và **Cloudflare 4G/5G** (hỗ trợ **Quét Mã QR 1 chạm** từ `GunnyClient.exe`).
- Tích hợp **Tay Cầm Cảm Ứng tuỳ biến** có rung vật lý **Taptic Engine**, nhấn giữ `0.5s` = Chuột phải chỉnh số lượng đá Tiệm Rèn, cùng **Vạch Căn Độ Cao/Lực & Tool Chủ Phòng** (xác thực bằng `Host Key`).

## Tải file `.ipa` cài vào ESign
1. Mở tab **Releases** của kho chứa này -> chọn bản **`esign-latest`** -> tải **`Gunny30_Unsigned.ipa`** về iPhone.
2. Mở ứng dụng **ESign** trên iPhone -> Nhập (Import) `Gunny30_Unsigned.ipa` -> Ký chứng chỉ (**Signature**) -> **Install**.
