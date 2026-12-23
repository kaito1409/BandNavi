import SwiftUI
import UIKit

struct SettingsAndGuideView: View {
    @EnvironmentObject var navigationEngine: NavigationEngine
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) private var dismiss

    private let speedPresets = [40, 50, 60, 70, 80]

    var body: some View {
        NavigationStack {
            Form {
                Section("Cảnh báo vượt tốc độ (rung sang Band)") {
                    Toggle("Bật cảnh báo quá tốc độ", isOn: $navigationEngine.settings.speedAlertEnabled)

                    if navigationEngine.settings.speedAlertEnabled {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Ngưỡng tốc độ tối đa")
                                Spacer()
                                Text("\(navigationEngine.settings.speedLimitKmh) km/h")
                                    .font(.headline)
                                    .foregroundColor(.red)
                            }

                            HStack(spacing: 8) {
                                ForEach(speedPresets, id: \.self) { preset in
                                    let selected = navigationEngine.settings.speedLimitKmh == preset
                                    Button("\(preset)") {
                                        navigationEngine.settings.speedLimitKmh = preset
                                    }
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(selected ? Color.red : Color(.secondarySystemBackground))
                                    .foregroundColor(selected ? .white : .primary)
                                    .cornerRadius(8)
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 2)

                        Stepper(
                            "Điều chỉnh chi tiết: \(navigationEngine.settings.speedLimitKmh) km/h",
                            value: $navigationEngine.settings.speedLimitKmh,
                            in: 30...120,
                            step: 5
                        )

                        Stepper(
                            "Nhắc lại sau mỗi: \(navigationEngine.settings.speedAlertCooldownSeconds) giây",
                            value: $navigationEngine.settings.speedAlertCooldownSeconds,
                            in: 10...90,
                            step: 5
                        )

                        Text("Mẹo: Khi đang dẫn đường, bạn có thể bấm trực tiếp vào ô tốc độ dưới màn hình để chuyển nhanh 40 / 50 / 60 / 70 / 80 km/h.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Mốc báo rung khúc rẽ sang Band 9 Pro") {
                    Toggle("Báo sớm trước 300m", isOn: $navigationEngine.settings.alertAt300m)
                    Toggle("Báo chuẩn bị trước 100m", isOn: $navigationEngine.settings.alertAt100m)
                    Toggle("Báo rẽ ngay trước 35m", isOn: $navigationEngine.settings.alertAt35m)
                    Toggle("Nhắc mỗi 1 km trên đoạn thẳng dài", isOn: $navigationEngine.settings.straightReminderEveryKm)
                }

                Section("Tối ưu hiển thị & âm thanh") {
                    Toggle("Tự xóa thông báo bước cũ", isOn: $navigationEngine.settings.clearPreviousNotification)
                    Toggle("Đọc chỉ đường giọng nói tiếng Việt", isOn: $navigationEngine.settings.enableVoiceVietnamese)
                    Toggle("Chế độ chữ không dấu (ASCII)", isOn: $navigationEngine.settings.asciiOnlyMode)
                }

                Section("Kiểm tra kết nối Band 9 Pro") {
                    Button {
                        notificationManager.scheduleTestNotification(
                            delaySeconds: 5,
                            asciiOnly: navigationEngine.settings.asciiOnlyMode
                        )
                    } label: {
                        HStack {
                            Image(systemName: "applewatch.radiowaves.left.and.right")
                                .foregroundColor(.blue)
                            if notificationManager.testCountdown > 0 {
                                Text("Khóa màn hình iPhone ngay... (\(notificationManager.testCountdown)s)")
                                    .foregroundColor(.orange)
                                    .fontWeight(.semibold)
                            } else {
                                Text("Gửi thông báo test sau 5 giây")
                            }
                        }
                    }

                    Button("Mở Cài đặt hệ thống của BandNavi") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                Section("Hướng dẫn thiết lập Mi Fitness (làm 1 lần)") {
                    GuideStepRow(
                        number: "1",
                        title: "Bật chia sẻ thông báo Bluetooth",
                        detail: "Vào Cài đặt iPhone → Bluetooth → bấm chữ (i) cạnh Band 9 Pro → bật Chia sẻ thông báo hệ thống."
                    )
                    GuideStepRow(
                        number: "2",
                        title: "Cấp đủ quyền thông báo cho BandNavi",
                        detail: "Vào Cài đặt iPhone → Thông báo → BandNavi → bật Cho phép, tích đủ Màn hình khóa / Biểu ngữ, Hiển thị bản xem trước = Luôn luôn."
                    )
                    GuideStepRow(
                        number: "3",
                        title: "Bật BandNavi trong Mi Fitness",
                        detail: "Bấm nút Test ở trên 1 lần, sau đó mở Mi Fitness → Thiết bị → Thông báo ứng dụng → gạt bật BandNavi (hoặc bật mục Ứng dụng khác)."
                    )
                    GuideStepRow(
                        number: "4",
                        title: "Khóa màn hình khi chạy xe",
                        detail: "Chọn điểm đến → bấm Bắt đầu dẫn đường → khóa màn hình bỏ túi. Đồng hồ sẽ tự rung và hiện mũi tên + cảnh báo tốc độ."
                    )
                }
            }
            .navigationTitle("Cài đặt BandNavi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

private struct GuideStepRow: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.blue))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
