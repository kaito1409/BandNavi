# BandNavi — Chỉ đường từ iPhone sang Xiaomi Smart Band 9 Pro (Global)

Ứng dụng iOS viết riêng bằng SwiftUI dành cho bộ đôi **iPhone + Xiaomi Smart Band 9 Pro (Global)**.  
Thay vì cài file `.rpk` lên đồng hồ (hay bị firmware Global tự reboot và xóa app), **BandNavi** chạy định vị GPS ngầm ngay trên iPhone và bắn **thông báo chuẩn iOS (ANCS)** theo đúng mốc khoảng cách (`300m`, `100m`, `35m`) kèm mũi tên to rõ (`⬅️`, `➡️`, `⬆️`, `↩️`, `🔄`, `🏁`) và cảnh báo quá tốc độ (`⚠️`) sang màn hình Band 9 Pro qua **Mi Fitness**.

## Tính năng chính
- **Tìm điểm đến linh hoạt:** Tìm địa chỉ tiếng Việt trực tiếp (Apple MapKit) hoặc bấm **Dán Google Maps** (hỗ trợ link chia sẻ rút gọn `maps.app.goo.gl` và tọa độ `lat, lng`).
- **Lưu địa điểm yêu thích & lịch sử:** Nút đi nhanh **Nhà**, **Công ty**, danh sách **Yêu thích**, **Lưu GPS hiện tại** chỉ 1 chạm và **Lịch sử gần đây**.
- **Cảnh báo vượt ngưỡng tốc độ:** Tự cài giới hạn (`40 / 50 / 60 / 70 / 80 km/h` hoặc tùy chỉnh `30–120 km/h`), bấm trực tiếp ô tốc độ khi đang chạy để đổi nhanh giới hạn nội thành/ngoại thành — vượt ngưỡng sẽ báo rung `⚠️ QUÁ TỐC ĐỘ` ngay sang Band 9 Pro.
- **Tối ưu cho Band 9 Pro:** Mũi tên lớn + khoảng cách + tên đường ngắn gọn; tự xóa thông báo bước cũ để không rác đồng hồ; nút **Test Band (5s)** để kiểm tra rung ngay khi khóa màn hình.
- **Chạy nền khi khóa màn hình:** Giữ GPS hoạt động trong túi quần khi chạy xe, tự tìm lại đường nếu đi lệch tuyến, tùy chọn giọng nói tiếng Việt (`vi-VN`).
- **Icon 1024×1024 sẵn sàng** cho màn hình chính iPhone.

---

## Cách build file `.ipa` và cài lên iPhone 13 Pro Max

### Cách 1: Dùng máy Windows (không cần máy Mac)
Project đã tích hợp sẵn **GitHub Actions** (`.github/workflows/build-ipa.yml`) để server macOS của GitHub tự biên dịch ra file `BandNavi.ipa` miễn phí:

1. Tạo một repository mới trống trên [GitHub](https://github.com/new) (ví dụ đặt tên `BandNavi`, Public hoặc Private đều được).
2. Gắn remote và đẩy mã nguồn lên nhánh `main`:
   ```powershell
   git remote add origin https://github.com/<ten-tai-khoan>/BandNavi.git
   git push -u origin main
   ```
3. Mở tab **Actions** trên GitHub → chọn lượt chạy **Build BandNavi IPA** (chờ khoảng 2–4 phút) → tải mục **Artifacts → `BandNavi-iOS-IPA`** rồi giải nén ra file `BandNavi.ipa`.
4. Cài lên iPhone 13 Pro Max từ Windows bằng **Sideloadly** (hoặc **AltStore / SideStore**):
   - Tải **Sideloadly** (cần iTunes/Apple Devices bản tải trực tiếp từ Apple, không phải bản Microsoft Store).
   - Cắm cáp iPhone 13 Pro Max vào máy tính → kéo thả `BandNavi.ipa` vào Sideloadly → nhập Apple ID → bấm **Start**.
   - Trên iPhone: vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn email Apple ID của bạn → bấm **Tin cậy**.
   - Nếu iOS yêu cầu bật **Chế độ nhà phát triển (Developer Mode)**: vào **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển** → bật lên và khởi động lại iPhone.
   - *(Lưu ý: dùng Apple ID miễn phí thì cứ 7 ngày cần ký lại 1 lần — nếu dùng **SideStore** thì có thể tự gia hạn ngay trên iPhone qua Wi-Fi không cần cắm máy tính).*

### Cách 2: Dùng máy Mac (Xcode)
```bash
brew install xcodegen
xcodegen generate
open BandNavi.xcodeproj
```
Trong Xcode, chọn target **BandNavi → Signing & Capabilities**, chọn **Team** (Apple ID cá nhân của bạn), cắm iPhone 13 Pro Max và bấm **Run (Cmd + R)**.

---

## Cấu hình iPhone & Mi Fitness (chỉ làm 1 lần sau khi cài)
1. **Bluetooth:** Vào **Cài đặt iPhone → Bluetooth** → bấm chữ **`i`** cạnh `Band 9 Pro` → bật **Chia sẻ thông báo hệ thống**.
2. **Thông báo iOS:** Vào **Cài đặt iPhone → Thông báo → BandNavi** → bật **Cho phép**, tích đủ **Màn hình khóa / Trung tâm thông báo / Biểu ngữ**, mục **Hiển thị bản xem trước** chọn **Luôn luôn**.
3. **Mi Fitness:**
   - Mở **BandNavi**, bấm nút **Test Band (5s)** một lần để hệ thống ghi nhận ứng dụng.
   - Mở **Mi Fitness → Thiết bị → Thông báo ứng dụng** → gạt bật **BandNavi** (hoặc bật mục **Ứng dụng khác** nếu chưa hiện tên riêng).
4. Bấm lại **Test Band (5s)** rồi **khóa màn hình iPhone ngay** — sau 5 giây **Band 9 Pro** sẽ rung và hiện `➡️ 50m • Rẽ phải`.
