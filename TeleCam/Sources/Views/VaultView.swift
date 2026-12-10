import SwiftUI
import AVKit
import Photos

struct VaultView: View {
    @EnvironmentObject var telecam: TeleCamService
    @State private var selectedItem: VaultMediaItem? = nil
    @State private var alertMessage: String? = nil

    private let columns = [
        GridItem(.adaptive(minimum: 108, maximum: 180), spacing: 4)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                TeleCamPalette.bgPrimary.ignoresSafeArea()

                if telecam.vaultItems.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "photo.stack")
                            .font(.system(size: 46))
                            .foregroundColor(telecam.selectedTheme.accentColor)
                        Text("ឃ្លាំងមេឌៀនៅទទេ")
                            .font(.headline)
                            .foregroundColor(.white)
                        Text("រូបភាព និងវីដេអូដែលថតដោយ TeleCam នឹងបង្ហាញនៅទីនេះ")
                            .font(.subheadline)
                            .foregroundColor(TeleCamPalette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(telecam.vaultItems) { item in
                                VaultGridCell(item: item, theme: telecam.selectedTheme)
                                    .onTapGesture {
                                        selectedItem = item
                                    }
                            }
                        }
                        .padding(4)
                    }
                }
            }
            .navigationTitle("ឃ្លាំងមេឌៀ")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedItem) { item in
                VaultDetailSheet(item: item) { msg in
                    alertMessage = msg
                }
            }
            .alert("TeleCam", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("យល់ព្រម", role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }
}

struct VaultGridCell: View {
    @EnvironmentObject var telecam: TeleCamService
    let item: VaultMediaItem
    let theme: BrandTheme

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fill)
            .overlay(
                ZStack(alignment: .bottomTrailing) {
                    if !item.isVideo,
                       let uiImage = UIImage(contentsOfFile: telecam.fileURL(for: item.filename).path) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            TeleCamPalette.bgCard
                            Image(systemName: "video.fill")
                                .font(.system(size: 28))
                                .foregroundColor(theme.accentColor)
                        }
                    }

                    HStack(spacing: 4) {
                        if item.isVideo {
                            Image(systemName: "play.fill")
                                .font(.system(size: 10))
                        }
                        if item.uploadedToServer {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 10))
                        }
                    }
                    .foregroundColor(.white)
                    .padding(5)
                    .background(Color.black.opacity(0.6))
                    .cornerRadius(6)
                    .padding(4)
                }
            )
            .clipped()
            .cornerRadius(6)
    }
}

struct VaultDetailSheet: View {
    @EnvironmentObject var telecam: TeleCamService
    @Environment(\.dismiss) var dismiss
    let item: VaultMediaItem
    var onFeedback: (String) -> Void

    @State private var isSending = false

    var body: some View {
        NavigationStack {
            ZStack {
                TeleCamPalette.bgPrimary.ignoresSafeArea()

                VStack(spacing: 16) {
                    if item.isVideo {
                        VideoPlayer(player: AVPlayer(url: telecam.fileURL(for: item.filename)))
                            .frame(maxHeight: 420)
                            .cornerRadius(14)
                    } else if let uiImage = UIImage(contentsOfFile: telecam.fileURL(for: item.filename).path) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 420)
                            .cornerRadius(14)
                    }

                    HStack(spacing: 12) {
                        Button {
                            sendToChat()
                        } label: {
                            HStack {
                                if isSending {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "paperplane.fill")
                                }
                                Text("ផ្ញើទៅ Chat")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(telecam.selectedTheme.accentColor)
                            .cornerRadius(12)
                        }
                        .disabled(isSending)

                        Button {
                            saveToPhotosLibrary()
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.down")
                                Text("Save Photos")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(TeleCamPalette.bgCard)
                            .cornerRadius(12)
                        }
                    }

                    Button(role: .destructive) {
                        telecam.deleteVaultItem(item)
                        dismiss()
                    } label: {
                        Text("លុបចេញពី Vault")
                            .font(.subheadline.bold())
                            .foregroundColor(.red)
                    }
                    .padding(.top, 4)

                    Spacer()
                }
                .padding()
            }
            .navigationTitle(item.isVideo ? "វីដេអូ" : "រូបភាព")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("បិទ") { dismiss() }
                }
            }
        }
    }

    private func sendToChat() {
        guard let ch = telecam.activeChat else {
            onFeedback("សូមបើក Chat ណាមួយជាមុនសិន")
            return
        }
        let url = telecam.fileURL(for: item.filename)
        isSending = true
        Task {
            let ok: Bool
            if item.isVideo {
                ok = await telecam.sendVideo(fileURL: url, to: ch.id, existingFilename: item.filename)
            } else if let data = try? Data(contentsOf: url) {
                ok = await telecam.sendPhoto(data, to: ch.id, existingFilename: item.filename)
            } else {
                ok = false
            }
            isSending = false
            onFeedback(ok ? "បានផ្ញើទៅ \(ch.title) ដោយជោគជ័យ!" : "មិនអាចផ្ញើបានទេ")
            dismiss()
        }
    }

    private func saveToPhotosLibrary() {
        let url = telecam.fileURL(for: item.filename)
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    onFeedback("សូមអនុញ្ញាតសិទ្ធិ Photos ក្នុង Settings")
                }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                if item.isVideo {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                } else if let img = UIImage(contentsOfFile: url.path) {
                    PHAssetChangeRequest.creationRequestForAsset(from: img)
                }
            } completionHandler: { success, _ in
                DispatchQueue.main.async {
                    onFeedback(success ? "បានរក្សាទុកទៅ Photos រួចរាល់!" : "មិនអាចរក្សាទុកបានទេ")
                    dismiss()
                }
            }
        }
    }
}
