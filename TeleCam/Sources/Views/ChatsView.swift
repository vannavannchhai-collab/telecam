import SwiftUI
import PhotosUI
import AVFoundation

struct ChatsView: View {
    @EnvironmentObject var telecam: TeleCamService
    @Binding var selectedTab: Int

    @State private var searchText = ""
    @State private var activeFilter: ChatFilterTab = .all
    @State private var showUserSearchSheet = false
    @State private var userQuery = ""
    @State private var showCreateGroupSheet = false
    @State private var groupTitle = ""
    @State private var navPath = NavigationPath()

    var filteredChats: [ChatChannel] {
        let byFilter = telecam.chats.filter { chat in
            switch activeFilter {
            case .all: return true
            case .personal: return !chat.isGroup
            case .groups: return chat.isGroup
            }
        }
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return byFilter
        }
        return byFilter.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.lastMessage.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ZStack {
                TeleCamPalette.bgPrimary.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        BrandHeaderPill(
                            title: telecam.brandName,
                            subtitle: telecam.currentUser.map { "@\($0.username)" } ?? telecam.brandTagline,
                            theme: telecam.selectedTheme
                        )
                        Spacer()

                        Button {
                            showCreateGroupSheet = true
                        } label: {
                            Image(systemName: "person.3.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(telecam.selectedTheme.accentColor)
                                .padding(9)
                                .background(TeleCamPalette.bgCard)
                                .clipShape(Circle())
                        }

                        Button {
                            showUserSearchSheet = true
                        } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(9)
                                .background(telecam.selectedTheme.accentColor)
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                    // Search Bar
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(TeleCamPalette.textSecondary)
                        TextField("ស្វែងរកសារ ឬឈ្មោះ...", text: $searchText)
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(TeleCamPalette.bgSecondary)
                    .cornerRadius(12)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)

                    // Filter Pills
                    HStack(spacing: 8) {
                        ForEach(ChatFilterTab.allCases) { tab in
                            Button {
                                activeFilter = tab
                            } label: {
                                Text(tab.rawValue)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(activeFilter == tab ? .white : TeleCamPalette.textSecondary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(
                                        activeFilter == tab
                                        ? telecam.selectedTheme.accentColor
                                        : TeleCamPalette.bgSecondary
                                    )
                                    .clipShape(Capsule())
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)

                    List {
                        ForEach(filteredChats) { chat in
                            NavigationLink(value: chat) {
                                ChannelRowView(channel: chat, theme: telecam.selectedTheme)
                            }
                            .listRowBackground(TeleCamPalette.bgPrimary)
                            .listRowSeparatorTint(TeleCamPalette.borderSubtle)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .refreshable {
                        await telecam.fetchChats()
                    }
                }
            }
            .navigationDestination(for: ChatChannel.self) { chat in
                ChatDetailView(channel: chat, selectedTab: $selectedTab)
            }
            .sheet(isPresented: $showUserSearchSheet) {
                NavigationStack {
                    ZStack {
                        TeleCamPalette.bgPrimary.ignoresSafeArea()
                        VStack(spacing: 14) {
                            HStack(spacing: 8) {
                                TextField("ស្វែងរក @username ឬលេខទូរស័ព្ទ...", text: $userQuery)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .padding()
                                    .background(TeleCamPalette.bgCard)
                                    .cornerRadius(12)
                                    .foregroundColor(.white)

                                Button {
                                    Task { await telecam.searchUsers(query: userQuery) }
                                } label: {
                                    Image(systemName: "magnifyingglass")
                                        .font(.headline)
                                        .foregroundColor(.white)
                                        .padding(16)
                                        .background(telecam.selectedTheme.accentColor)
                                        .cornerRadius(12)
                                }
                            }

                            List(telecam.searchUsersResults) { user in
                                Button {
                                    Task {
                                        if let ch = await telecam.startDirectChat(with: user) {
                                            showUserSearchSheet = false
                                            navPath.append(ch)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(telecam.selectedTheme.accentColor)
                                            .frame(width: 42, height: 42)
                                            .overlay(
                                                Text(String(user.displayName.prefix(1)).uppercased())
                                                    .foregroundColor(.white)
                                                    .bold()
                                            )
                                        VStack(alignment: .leading) {
                                            Text(user.displayName)
                                                .font(.headline)
                                                .foregroundColor(.white)
                                            Text("@\(user.username) • \(user.phone)")
                                                .font(.caption)
                                                .foregroundColor(TeleCamPalette.textSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "bubble.right.fill")
                                            .foregroundColor(telecam.selectedTheme.accentColor)
                                    }
                                }
                                .listRowBackground(TeleCamPalette.bgCard)
                            }
                            .listStyle(.plain)
                            .scrollContentBackground(.hidden)
                        }
                        .padding()
                    }
                    .navigationTitle("ស្វែងរកអ្នកប្រើប្រាស់")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("បិទ") { showUserSearchSheet = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showCreateGroupSheet) {
                NavigationStack {
                    ZStack {
                        TeleCamPalette.bgPrimary.ignoresSafeArea()
                        VStack(spacing: 16) {
                            TextField("ឈ្មោះក្រុមថ្មី (ឧ. គ្រួសារ ឬ ក្រុមការងារ)", text: $groupTitle)
                                .padding()
                                .background(TeleCamPalette.bgCard)
                                .cornerRadius(12)
                                .foregroundColor(.white)

                            Button {
                                Task {
                                    if let ch = await telecam.createGroupChat(title: groupTitle, memberIds: []) {
                                        groupTitle = ""
                                        showCreateGroupSheet = false
                                        navPath.append(ch)
                                    }
                                }
                            } label: {
                                Text("បង្កើតក្រុម")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(telecam.selectedTheme.accentColor)
                                    .cornerRadius(14)
                            }
                            .disabled(groupTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            Spacer()
                        }
                        .padding()
                    }
                    .navigationTitle("បង្កើតក្រុមជជែក")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("បិទ") { showCreateGroupSheet = false }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }
}

struct ChannelRowView: View {
    let channel: ChatChannel
    let theme: BrandTheme

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [theme.accentColor, theme.secondaryGradient],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                if channel.isGroup {
                    Image(systemName: "person.3.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                } else {
                    Text(String(channel.title.prefix(1)).uppercased())
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(channel.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Spacer()
                    Text(channel.date, style: .time)
                        .font(.system(size: 12))
                        .foregroundColor(TeleCamPalette.textSecondary)
                }

                Text(channel.lastMessage.isEmpty ? "ចាប់ផ្ដើមសន្ទនា..." : channel.lastMessage)
                    .font(.system(size: 14))
                    .foregroundColor(TeleCamPalette.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ChatDetailView: View {
    @EnvironmentObject var telecam: TeleCamService
    @StateObject private var voiceRecorder = VoiceRecorderManager()
    let channel: ChatChannel
    @Binding var selectedTab: Int

    @State private var draftText = ""
    @State private var selectedPhotoItem: PhotosPickerItem? = nil

    var channelMessages: [TeleMessage] {
        telecam.messagesForChat(channel.id)
    }

    var body: some View {
        let accentColor = telecam.selectedTheme.accentColor

        ZStack {
            TeleCamPalette.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(channelMessages) { msg in
                                MessageBubbleView(message: msg, theme: telecam.selectedTheme)
                                    .id(msg.id)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                    }
                    .onChange(of: channelMessages.count) { _ in
                        if let last = channelMessages.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                // Input Bar
                if voiceRecorder.isRecording {
                    HStack(spacing: 12) {
                        Button {
                            voiceRecorder.cancelRecording()
                        } label: {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 18))
                                .foregroundColor(.red)
                                .padding(8)
                                .background(TeleCamPalette.bgCard)
                                .clipShape(Circle())
                        }

                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 9, height: 9)
                            Text("កំពុងថតសំឡេង \(String(format: "%02d:%02d", voiceRecorder.recordingSeconds / 60, voiceRecorder.recordingSeconds % 60))")
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }

                        Spacer()

                        Button {
                            if let result = voiceRecorder.stopRecording() {
                                Task {
                                    _ = await telecam.sendVoiceMessage(
                                        fileURL: result.url,
                                        durationSeconds: result.duration,
                                        to: channel.id
                                    )
                                }
                            }
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 32))
                                .foregroundColor(accentColor)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(TeleCamPalette.bgSecondary)
                } else {
                    HStack(spacing: 10) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 20))
                                .foregroundColor(accentColor)
                        }

                        Button {
                            telecam.activeChatId = channel.id
                            selectedTab = 1
                        } label: {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 19))
                                .foregroundColor(accentColor)
                        }

                        TextField("សរសេរសារ...", text: $draftText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(TeleCamPalette.bgCard)
                            .cornerRadius(20)
                            .foregroundColor(.white)

                        if draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                voiceRecorder.startRecording()
                            } label: {
                                Image(systemName: "mic.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundColor(accentColor)
                            }
                        } else {
                            Button {
                                let textToSend = draftText
                                draftText = ""
                                Task {
                                    await telecam.sendTextMessage(textToSend, to: channel.id)
                                }
                            } label: {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundColor(accentColor)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(TeleCamPalette.bgSecondary)
                }
            }
        }
        .navigationTitle(channel.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            telecam.activeChatId = channel.id
            Task { await telecam.fetchMessages(chatId: channel.id) }
            telecam.startPolling(chatId: channel.id)
        }
        .onDisappear {
            telecam.stopPolling()
            if voiceRecorder.isRecording {
                voiceRecorder.cancelRecording()
            }
        }
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    _ = await telecam.sendPhoto(data, to: channel.id)
                }
                selectedPhotoItem = nil
            }
        }
        .alert("មីក្រូហ្វូន", isPresented: Binding(
            get: { voiceRecorder.errorMessage != nil },
            set: { if !$0 { voiceRecorder.errorMessage = nil } }
        )) {
            if voiceRecorder.permissionDenied {
                Button("បើក Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
            Button("យល់ព្រម", role: .cancel) {}
        } message: {
            Text(voiceRecorder.errorMessage ?? "")
        }
    }
}

struct MessageBubbleView: View {
    @EnvironmentObject var telecam: TeleCamService
    let message: TeleMessage
    let theme: BrandTheme

    var body: some View {
        HStack {
            if message.isOutgoing { Spacer(minLength: 48) }

            VStack(alignment: .leading, spacing: 6) {
                if !message.isOutgoing && !message.senderName.isEmpty {
                    Text(message.senderName)
                        .font(.caption.bold())
                        .foregroundColor(theme.accentColor)
                }

                if message.mediaType == "photo",
                   let url = telecam.fullMediaURL(message.mediaUrl) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable()
                                .scaledToFill()
                                .frame(maxWidth: 230, maxHeight: 230)
                                .clipped()
                                .cornerRadius(12)
                        case .failure:
                            Text("📷 មិនអាចទាញរូបភាពបាន")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.7))
                        default:
                            ProgressView()
                                .frame(width: 140, height: 140)
                        }
                    }
                } else if message.mediaType == "video" {
                    HStack(spacing: 6) {
                        Image(systemName: "video.fill")
                        Text("វីដេអូ MP4")
                            .font(.caption.bold())
                    }
                    .padding(8)
                    .background(Color.black.opacity(0.25))
                    .cornerRadius(8)
                } else if message.mediaType == "audio",
                          let url = telecam.fullMediaURL(message.mediaUrl) {
                    VoiceBubblePlayerView(url: url, durationLabel: message.text)
                }

                if !message.text.isEmpty && message.mediaType != "audio" {
                    Text(message.text)
                        .font(.system(size: 15))
                        .foregroundColor(.white)
                }

                HStack(spacing: 4) {
                    Spacer()
                    Text(message.date, style: .time)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.7))
                    if message.isOutgoing {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                message.isOutgoing
                ? AnyShapeStyle(LinearGradient(colors: [theme.accentColor, theme.secondaryGradient], startPoint: .topLeading, endPoint: .bottomTrailing))
                : AnyShapeStyle(TeleCamPalette.bgBubbleIncoming)
            )
            .cornerRadius(16)

            if !message.isOutgoing { Spacer(minLength: 48) }
        }
    }
}

struct VoiceBubblePlayerView: View {
    let url: URL
    let durationLabel: String

    @State private var player: AVPlayer? = nil
    @State private var isPlaying = false
    @State private var endObserver: NSObjectProtocol? = nil

    var body: some View {
        HStack(spacing: 10) {
            Button {
                togglePlayback()
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 3) {
                    ForEach(0..<12, id: \.self) { idx in
                        Capsule()
                            .fill(Color.white.opacity(isPlaying ? 0.95 : 0.65))
                            .frame(width: 3, height: CGFloat([8, 16, 12, 20, 10, 18, 14, 22, 11, 17, 9, 14][idx]))
                    }
                }
                Text("🎤 សារសំឡេង • \(durationLabel.isEmpty ? "0:01" : durationLabel)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
        .onDisappear {
            stopPlayback()
        }
    }

    private func togglePlayback() {
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else {
            stopPlayback()
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)
            let item = AVPlayerItem(url: url)
            let p = AVPlayer(playerItem: item)
            self.player = p
            self.endObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { _ in
                isPlaying = false
            }
            p.play()
            isPlaying = true
        }
    }

    private func stopPlayback() {
        player?.pause()
        player = nil
        if let obs = endObserver {
            NotificationCenter.default.removeObserver(obs)
            endObserver = nil
        }
        isPlaying = false
    }
}
