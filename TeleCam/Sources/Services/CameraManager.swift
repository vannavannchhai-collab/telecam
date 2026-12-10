import AVFoundation
import SwiftUI
import UIKit

final class CameraManager: NSObject, ObservableObject {
    @Published var isSessionRunning = false
    @Published var isRecording = false
    @Published var recordingSeconds: Int = 0
    @Published var currentZoom: CGFloat = 1.0
    @Published var flashMode: AVCaptureDevice.FlashMode = .off
    @Published var cameraPosition: AVCaptureDevice.Position = .back
    @Published var permissionDenied = false
    @Published var cameraUnavailable = false

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let sessionQueue = DispatchQueue(label: "com.vannchhai.telecam.camera")

    private var videoDeviceInput: AVCaptureDeviceInput?
    private var audioDeviceInput: AVCaptureDeviceInput?
    private var isConfigured = false
    private var photoCompletion: ((Data?) -> Void)?
    private var videoCompletion: ((URL?) -> Void)?
    private var timer: Timer?

    func checkPermissionsAndConfigure() {
        guard bestDevice(for: cameraPosition) != nil || bestDevice(for: .front) != nil else {
            DispatchQueue.main.async {
                self.cameraUnavailable = true
            }
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            requestAudioIfNeededThenConfigure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.requestAudioIfNeededThenConfigure()
                } else {
                    DispatchQueue.main.async {
                        self.permissionDenied = true
                    }
                }
            }
        default:
            DispatchQueue.main.async {
                self.permissionDenied = true
            }
        }
    }

    private func requestAudioIfNeededThenConfigure() {
        let audioStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        if audioStatus == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
                self?.configureAndStartSession()
            }
        } else {
            configureAndStartSession()
        }
    }

    private func configureAndStartSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            if !self.isConfigured {
                self.session.beginConfiguration()

                if self.session.canSetSessionPreset(.high) {
                    self.session.sessionPreset = .high
                } else if self.session.canSetSessionPreset(.medium) {
                    self.session.sessionPreset = .medium
                }

                // Video input
                guard let videoDevice = self.bestDevice(for: self.cameraPosition) ?? self.bestDevice(for: .front),
                      let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
                      self.session.canAddInput(videoInput) else {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async {
                        self.cameraUnavailable = true
                    }
                    return
                }
                self.session.addInput(videoInput)
                self.videoDeviceInput = videoInput

                // Audio input (only if authorized; never crash if denied)
                if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
                   let audioDevice = AVCaptureDevice.default(for: .audio),
                   let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
                   self.session.canAddInput(audioInput) {
                    self.session.addInput(audioInput)
                    self.audioDeviceInput = audioInput
                }

                if self.session.canAddOutput(self.photoOutput) {
                    self.session.addOutput(self.photoOutput)
                }
                if self.session.canAddOutput(self.movieOutput) {
                    self.session.addOutput(self.movieOutput)
                }

                self.session.commitConfiguration()
                self.isConfigured = true
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }

            let running = self.session.isRunning
            DispatchQueue.main.async {
                self.isSessionRunning = running
                self.cameraUnavailable = !running
            }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            DispatchQueue.main.async {
                self.isSessionRunning = false
                self.isRecording = false
                self.timer?.invalidate()
                self.timer = nil
            }
        }
    }

    func switchCamera() {
        sessionQueue.async { [weak self] in
            guard let self, self.isConfigured else { return }
            let newPosition: AVCaptureDevice.Position = (self.cameraPosition == .back) ? .front : .back
            guard let newDevice = self.bestDevice(for: newPosition),
                  let newInput = try? AVCaptureDeviceInput(device: newDevice) else { return }

            self.session.beginConfiguration()
            if let current = self.videoDeviceInput {
                self.session.removeInput(current)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.videoDeviceInput = newInput
                DispatchQueue.main.async {
                    self.cameraPosition = newPosition
                    self.currentZoom = 1.0
                }
            } else if let current = self.videoDeviceInput, self.session.canAddInput(current) {
                self.session.addInput(current)
            }
            self.session.commitConfiguration()
        }
    }

    func setZoom(_ factor: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.videoDeviceInput?.device else { return }
            let minZoom = max(1.0, device.minAvailableVideoZoomFactor)
            let maxZoom = min(5.0, device.activeFormat.videoMaxZoomFactor)
            let clamped = max(minZoom, min(factor, maxZoom))
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
                DispatchQueue.main.async {
                    self.currentZoom = clamped
                }
            } catch {}
        }
    }

    func toggleFlash() {
        switch flashMode {
        case .off: flashMode = .on
        case .on: flashMode = .auto
        case .auto: flashMode = .off
        @unknown default: flashMode = .off
        }
    }

    func capturePhoto(completion: @escaping (Data?) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self,
                  self.session.isRunning,
                  let connection = self.photoOutput.connection(with: .video),
                  connection.isEnabled,
                  connection.isActive else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            self.photoCompletion = completion
            let settings = AVCapturePhotoSettings()
            if self.photoOutput.supportedFlashModes.contains(self.flashMode) {
                settings.flashMode = self.flashMode
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func startRecording(completion: @escaping (URL?) -> Void) {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("telecam_\(UUID().uuidString).mp4")
        sessionQueue.async { [weak self] in
            guard let self,
                  self.session.isRunning,
                  !self.movieOutput.isRecording,
                  let connection = self.movieOutput.connection(with: .video),
                  connection.isEnabled,
                  connection.isActive else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            self.videoCompletion = completion
            self.movieOutput.startRecording(to: tempURL, recordingDelegate: self)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isRecording = true
                self.recordingSeconds = 0
                self.timer?.invalidate()
                self.timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                    self?.recordingSeconds += 1
                }
            }
        }
    }

    func stopRecording() {
        sessionQueue.async { [weak self] in
            guard let self, self.movieOutput.isRecording else { return }
            self.movieOutput.stopRecording()
        }
    }

    private func bestDevice(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = position == .back
            ? [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
            : [.builtInTrueDepthCamera, .builtInWideAngleCamera]
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: types,
            mediaType: .video,
            position: position
        )
        return discovery.devices.first ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = (error == nil) ? photo.fileDataRepresentation() : nil
        DispatchQueue.main.async {
            self.photoCompletion?(data)
            self.photoCompletion = nil
        }
    }
}

extension CameraManager: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        DispatchQueue.main.async {
            self.isRecording = false
            self.timer?.invalidate()
            self.timer = nil
            self.videoCompletion?(error == nil ? outputFileURL : nil)
            self.videoCompletion = nil
        }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        override func layoutSubviews() {
            super.layoutSubviews()
            previewLayer.frame = bounds
        }
    }
}
