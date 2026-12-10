import AVFoundation
import Foundation

final class VoiceRecorderManager: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var recordingSeconds = 0
    @Published var permissionDenied = false
    @Published var errorMessage: String? = nil

    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var timer: Timer?

    func startRecording() {
        DispatchQueue.main.async {
            self.errorMessage = nil
            self.permissionDenied = false
        }

        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            DispatchQueue.main.async { [weak self] in
                self?.beginCapture()
            }
        case .denied:
            DispatchQueue.main.async { [weak self] in
                self?.permissionDenied = true
                self?.errorMessage = "សូមអនុញ្ញាតសិទ្ធិប្រើប្រាស់មីក្រូហ្វូនក្នុង Settings"
            }
        case .undetermined:
            Self.requestMicPermission { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted {
                        self.beginCapture()
                    } else {
                        self.permissionDenied = true
                        self.errorMessage = "សូមអនុញ្ញាតសិទ្ធិប្រើប្រាស់មីក្រូហ្វូនក្នុង Settings"
                    }
                }
            }
        @unknown default:
            DispatchQueue.main.async { [weak self] in
                self?.errorMessage = "មិនអាចប្រើមីក្រូហ្វូនបានទេ"
            }
        }
    }

    private static func requestMicPermission(completion: @escaping @Sendable (Bool) -> Void) {
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
            completion(granted)
        }
    }

    private func beginCapture() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("voice_\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.prepareToRecord()
            guard rec.record() else {
                self.isRecording = false
                self.errorMessage = "មិនអាចចាប់ផ្ដើមថតសំឡេងបានទេ"
                return
            }

            self.recorder = rec
            self.recordingURL = url
            self.isRecording = true
            self.recordingSeconds = 0
            self.timer?.invalidate()
            self.timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                DispatchQueue.main.async {
                    self?.recordingSeconds += 1
                }
            }
        } catch {
            self.isRecording = false
            self.errorMessage = "មិនអាចបើកមីក្រូហ្វូនបានទេ: \(error.localizedDescription)"
        }
    }

    func stopRecording() -> (url: URL, duration: Int)? {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        let dur = max(1, recordingSeconds)
        isRecording = false
        recordingSeconds = 0

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        guard let url = recordingURL, FileManager.default.fileExists(atPath: url.path) else {
            recordingURL = nil
            return nil
        }
        recordingURL = nil
        return (url, dur)
    }

    func cancelRecording() {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordingURL = nil
        isRecording = false
        recordingSeconds = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
