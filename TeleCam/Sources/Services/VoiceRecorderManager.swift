import AVFoundation
import Foundation

@MainActor
final class VoiceRecorderManager: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var recordingSeconds = 0

    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var timer: Timer?

    func startRecording() {
        let session = AVAudioSession.sharedInstance()
        session.requestRecordPermission { [weak self] granted in
            guard granted else { return }
            Task { @MainActor in
                self?.beginCapture()
            }
        }
    }

    private func beginCapture() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("voice_\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.record()
            self.recorder = rec
            self.recordingURL = url
            self.isRecording = true
            self.recordingSeconds = 0
            self.timer?.invalidate()
            self.timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.recordingSeconds += 1
                }
            }
        } catch {
            self.isRecording = false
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
        guard let url = recordingURL else { return nil }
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
    }
}
