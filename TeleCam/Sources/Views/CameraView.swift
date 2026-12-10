import SwiftUI
import AVFoundation

struct CameraView: View {
    @EnvironmentObject var telecam: TeleCamService
    @StateObject private var camera = CameraManager()

    @State private var isVideoMode = false
    @State private var toastMessage: String? = nil
    @State private var isUploading = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.permissionDenied {
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 48))
                        .foregroundColor(telecam.selectedTheme.accentColor)
                    Text("សូមអនុញ្ញាតសិទ្ធិប្រើប្រាស់កាមេរ៉ាក្នុង Settings")
                        .font(.headline)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("បើក Settings")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(telecam.selectedTheme.accentColor)
                            .clipShape(Capsule())
                    }
                }
                .padding()
            } else if camera.cameraUnavailable {
                VStack(spacing: 12) {
                    Image(systemName: "video.slash.fill")
                        .font(.system(size: 44))
                        .foregroundColor(telecam.selectedTheme.accentColor)
                    Text("មិនអាចភ្ជាប់កាមេរ៉ាបានទេ")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("សូមពិនិត្យសិទ្ធិកាមេរ៉ា ឬសាកល្បងម្ដងទៀត")
                        .font(.caption)
                        .foregroundColor(TeleCamPalette.textSecondary)
                }
                .padding()
            } else {
                CameraPreviewView(session: camera.session)
                    .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    HStack(spacing: 8) {
                        TeleCamLogoBadge(theme: telecam.selectedTheme, size: 26)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(telecam.brandName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Text(telecam.activeChat?.title ?? "Saved to Vault")
                                .font(.system(size: 11))
                                .foregroundColor(telecam.selectedTheme.accentColor)
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial)
                    .cornerRadius(18)

                    Spacer(minLength: 8)

                    HStack(spacing: 10) {
                        Button {
                            camera.toggleFlash()
                        } label: {
                            Image(systemName: flashIcon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(9)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                        }
                        .disabled(!camera.isSessionRunning)

                        Button {
                            camera.switchCamera()
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(9)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                        }
                        .disabled(!camera.isSessionRunning)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                if camera.isRecording {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)
                        Text(formatDuration(camera.recordingSeconds))
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.65))
                    .clipShape(Capsule())
                    .padding(.top, 8)
                }

                if let toastMessage {
                    Text(toastMessage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(telecam.selectedTheme.accentColor.opacity(0.92))
                        .clipShape(Capsule())
                        .padding(.top, 10)
                }

                Spacer()

                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        ForEach([1.0, 2.0, 3.0], id: \.self) { factor in
                            Button {
                                camera.setZoom(factor)
                            } label: {
                                Text("\(Int(factor))x")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(abs(camera.currentZoom - factor) < 0.2 ? .black : .white)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(
                                        abs(camera.currentZoom - factor) < 0.2
                                        ? telecam.selectedTheme.accentColor
                                        : Color.black.opacity(0.55)
                                    )
                                    .clipShape(Capsule())
                            }
                            .disabled(!camera.isSessionRunning)
                        }
                    }

                    HStack(spacing: 14) {
                        Button {
                            isVideoMode = false
                        } label: {
                            Text("រូបភាព")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(!isVideoMode ? telecam.selectedTheme.accentColor : .white.opacity(0.7))
                                .lineLimit(1)
                        }

                        Button {
                            isVideoMode = true
                        } label: {
                            Text("វីដេអូ")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(isVideoMode ? telecam.selectedTheme.accentColor : .white.opacity(0.7))
                                .lineLimit(1)
                        }

                        Toggle(isOn: $telecam.autoSendCaptures) {
                            Text("ផ្ញើភ្លាម")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        .toggleStyle(.switch)
                        .tint(telecam.selectedTheme.accentColor)
                        .fixedSize()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial)
                    .cornerRadius(20)

                    Button {
                        handleShutterTap()
                    } label: {
                        ZStack {
                            Circle()
                                .stroke(Color.white, lineWidth: 4)
                                .frame(width: 72, height: 72)

                            if isUploading {
                                ProgressView()
                                    .tint(telecam.selectedTheme.accentColor)
                            } else if isVideoMode {
                                RoundedRectangle(cornerRadius: camera.isRecording ? 8 : 29)
                                    .fill(Color.red)
                                    .frame(width: camera.isRecording ? 30 : 58, height: camera.isRecording ? 30 : 58)
                            } else {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 58, height: 58)
                            }
                        }
                    }
                    .disabled(isUploading || !camera.isSessionRunning)
                }
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            camera.checkPermissionsAndConfigure()
        }
        .onDisappear {
            camera.stopSession()
        }
    }

    private var flashIcon: String {
        switch camera.flashMode {
        case .off: return "bolt.slash.fill"
        case .on: return "bolt.fill"
        case .auto: return "bolt.badge.a.fill"
        @unknown default: return "bolt.slash.fill"
        }
    }

    private func handleShutterTap() {
        if isVideoMode {
            if camera.isRecording {
                camera.stopRecording()
            } else {
                camera.startRecording { videoURL in
                    guard let videoURL else { return }
                    Task {
                        if telecam.autoSendCaptures, let ch = telecam.activeChat {
                            isUploading = true
                            let ok = await telecam.sendVideo(fileURL: videoURL, to: ch.id)
                            isUploading = false
                            showToast(ok ? "បានផ្ញើវីដេអូទៅ \(ch.title) ✓" : "រក្សាទុកក្នុង Vault រួចរាល់")
                        } else {
                            _ = telecam.saveVideoToVault(from: videoURL, channelName: telecam.activeChat?.title, uploaded: false)
                            showToast("បានរក្សាទុកវីដេអូក្នុង Vault ✓")
                        }
                    }
                }
            }
        } else {
            camera.capturePhoto { data in
                guard let data else { return }
                Task {
                    if telecam.autoSendCaptures, let ch = telecam.activeChat {
                        isUploading = true
                        let ok = await telecam.sendPhoto(data, to: ch.id)
                        isUploading = false
                        showToast(ok ? "បានផ្ញើរូបភាពទៅ \(ch.title) ✓" : "រក្សាទុកក្នុង Vault រួចរាល់")
                    } else {
                        _ = telecam.savePhotoToVault(data, channelName: telecam.activeChat?.title, uploaded: false)
                        showToast("បានរក្សាទុករូបភាពក្នុង Vault ✓")
                    }
                }
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation {
            toastMessage = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation {
                toastMessage = nil
            }
        }
    }

    private func formatDuration(_ sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
    }
}
