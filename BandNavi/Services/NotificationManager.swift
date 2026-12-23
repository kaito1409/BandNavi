import Foundation
import UserNotifications
import AVFoundation

@MainActor
final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    @Published var isAuthorized: Bool = false
    @Published var lastSentTitle: String = ""
    @Published var lastSentBody: String = ""
    @Published var lastSentDate: Date?
    @Published var testCountdown: Int = 0

    private let center = UNUserNotificationCenter.current()
    private let synthesizer = AVSpeechSynthesizer()
    private var countdownTask: Task<Void, Never>?

    private override init() {
        super.init()
    }

    func configure() {
        center.delegate = self
        refreshAuthorizationStatus()
    }

    func refreshAuthorizationStatus() {
        center.getNotificationSettings { [weak self] settings in
            let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            Task { @MainActor in
                self?.isAuthorized = allowed
            }
        }
    }

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
            Task { @MainActor in
                self?.isAuthorized = granted
            }
        }
    }

    func sendTurnNotification(
        title: String,
        body: String,
        speakText: String? = nil,
        clearPrevious: Bool = true,
        speak: Bool = false,
        asciiOnly: Bool = false
    ) {
        let finalTitle = asciiOnly ? TextFormatting.toASCII(title) : title
        let finalBody = asciiOnly ? TextFormatting.toASCII(body) : body

        if clearPrevious {
            center.removeAllDeliveredNotifications()
        }

        let content = UNMutableNotificationContent()
        content.title = finalTitle
        content.body = finalBody
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "bandnavi-turn-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )

        center.add(request) { error in
            if let error = error {
                print("BandNavi notification error: \(error.localizedDescription)")
            }
        }

        self.lastSentTitle = finalTitle
        self.lastSentBody = finalBody
        self.lastSentDate = Date()

        if speak {
            speakVietnamese(speakText ?? "\(title). \(body)")
        }
    }

    func scheduleTestNotification(delaySeconds: Int = 5, asciiOnly: Bool = false) {
        countdownTask?.cancel()
        requestPermission()

        let title = asciiOnly ? "-> 50m - Re phai" : "➡️ 50m • Rẽ phải"
        let body = asciiOnly
            ? "Vao duong Nguyen Trai (Test Band 9 Pro)"
            : "Vào đường Nguyễn Trãi (Test Band 9 Pro)"

        center.removeAllDeliveredNotifications()

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(max(1, delaySeconds)),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: "bandnavi-test-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        center.add(request)

        self.lastSentTitle = title
        self.lastSentBody = body
        self.lastSentDate = Date().addingTimeInterval(TimeInterval(delaySeconds))

        testCountdown = delaySeconds
        countdownTask = Task { [weak self] in
            guard let self = self else { return }
            for remaining in stride(from: delaySeconds - 1, through: 0, by: -1) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                self.testCountdown = remaining
            }
        }
    }

    func clearAllDelivered() {
        center.removeAllDeliveredNotifications()
    }

    private func speakVietnamese(_ text: String) {
        let cleaned = text
            .replacingOccurrences(of: "⬆️", with: "")
            .replacingOccurrences(of: "⬅️", with: "")
            .replacingOccurrences(of: "➡️", with: "")
            .replacingOccurrences(of: "↖️", with: "")
            .replacingOccurrences(of: "↗️", with: "")
            .replacingOccurrences(of: "↩️", with: "")
            .replacingOccurrences(of: "🔄", with: "")
            .replacingOccurrences(of: "🏁", with: "")
            .replacingOccurrences(of: "•", with: ", ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .mixWithOthers])
            try session.setActive(true)
        } catch {
            print("Audio session error: \(error.localizedDescription)")
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
