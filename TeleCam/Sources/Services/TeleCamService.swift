import Foundation
import SwiftUI

@MainActor
final class TeleCamService: ObservableObject {
    @Published var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: Keys.serverURL) }
    }
    @Published var authToken: String {
        didSet { UserDefaults.standard.set(authToken, forKey: Keys.authToken) }
    }
    @Published var brandName: String {
        didSet { UserDefaults.standard.set(brandName, forKey: Keys.brandName) }
    }
    @Published var brandTagline: String {
        didSet { UserDefaults.standard.set(brandTagline, forKey: Keys.brandTagline) }
    }
    @Published var selectedTheme: BrandTheme {
        didSet { UserDefaults.standard.set(selectedTheme.rawValue, forKey: Keys.theme) }
    }
    @Published var autoSendCaptures: Bool {
        didSet { UserDefaults.standard.set(autoSendCaptures, forKey: Keys.autoSend) }
    }
    @Published var activeChatId: Int {
        didSet { UserDefaults.standard.set(activeChatId, forKey: Keys.activeChatId) }
    }

    @Published var currentUser: TeleCamUser? = nil
    @Published var chats: [ChatChannel] = []
    @Published var messagesByChat: [Int: [TeleMessage]] = [:]
    @Published var searchUsersResults: [TeleCamUser] = []
    @Published var vaultItems: [VaultMediaItem] = [] {
        didSet { saveCodable(vaultItems, key: Keys.vault) }
    }

    @Published var isAuthenticated: Bool = false
    @Published var isLoading: Bool = false
    @Published var authError: String? = nil

    private var pollTimer: Timer?

    private enum Keys {
        static let serverURL = "telecam_indep_server_url"
        static let authToken = "telecam_indep_auth_token"
        static let brandName = "telecam_brand_name"
        static let brandTagline = "telecam_brand_tagline"
        static let theme = "telecam_brand_theme"
        static let autoSend = "telecam_auto_send"
        static let activeChatId = "telecam_active_chat_id"
        static let vault = "telecam_vault_v1"
    }

    init() {
        let savedURL = UserDefaults.standard.string(forKey: Keys.serverURL) ?? ""
        self.serverURL = savedURL.isEmpty ? TeleCamConfig.defaultServerURL : savedURL
        self.authToken = UserDefaults.standard.string(forKey: Keys.authToken) ?? ""
        self.brandName = UserDefaults.standard.string(forKey: Keys.brandName) ?? "TeleCam KH"
        self.brandTagline = UserDefaults.standard.string(forKey: Keys.brandTagline) ?? "សារ និងកាមេរ៉ាឯករាជ្យសម្រាប់កម្ពុជា"
        let savedTheme = UserDefaults.standard.string(forKey: Keys.theme) ?? BrandTheme.mekongCyan.rawValue
        self.selectedTheme = BrandTheme(rawValue: savedTheme) ?? .mekongCyan
        self.autoSendCaptures = UserDefaults.standard.object(forKey: Keys.autoSend) as? Bool ?? true
        self.activeChatId = UserDefaults.standard.integer(forKey: Keys.activeChatId)
        self.vaultItems = loadCodable([VaultMediaItem].self, key: Keys.vault) ?? []

        if !self.authToken.isEmpty && !cleanBaseURL.isEmpty {
            self.isAuthenticated = true
            Task {
                await fetchMe()
                await fetchChats()
            }
        }
    }

    var cleanBaseURL: String {
        var s = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    var activeChat: ChatChannel? {
        if activeChatId != 0, let found = chats.first(where: { $0.id == activeChatId }) {
            return found
        }
        return chats.first
    }

    func messagesForChat(_ chatId: Int) -> [TeleMessage] {
        messagesByChat[chatId] ?? []
    }

    func fullMediaURL(_ relativePath: String?) -> URL? {
        guard let relativePath, !relativePath.isEmpty else { return nil }
        if relativePath.hasPrefix("http") {
            return URL(string: relativePath)
        }
        return URL(string: "\(cleanBaseURL)\(relativePath)")
    }

    // MARK: - Auth

    func register(phone: String, username: String, displayName: String, password: String) async {
        authError = nil
        guard !cleanBaseURL.isEmpty else {
            authError = "សូមបញ្ចូលអាសយដ្ឋាន Server ជាមុនសិន"
            return
        }
        isLoading = true
        defer { isLoading = false }

        let body: [String: Any] = [
            "phone": phone,
            "username": username,
            "display_name": displayName,
            "password": password
        ]
        await performAuthRequest(endpoint: "/api/auth/register", body: body)
    }

    func login(identifier: String, password: String) async {
        authError = nil
        guard !cleanBaseURL.isEmpty else {
            authError = "សូមបញ្ចូលអាសយដ្ឋាន Server ជាមុនសិន"
            return
        }
        isLoading = true
        defer { isLoading = false }

        let body: [String: Any] = [
            "identifier": identifier,
            "password": password
        ]
        await performAuthRequest(endpoint: "/api/auth/login", body: body)
    }

    private func performAuthRequest(endpoint: String, body: [String: Any]) async {
        guard let url = URL(string: "\(cleanBaseURL)\(endpoint)") else {
            authError = "URL Server មិនត្រឹមត្រូវ"
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let ok = json["ok"] as? Bool, ok,
                   let token = json["token"] as? String,
                   let userDict = json["user"],
                   let userData = try? JSONSerialization.data(withJSONObject: userDict),
                   let user = try? JSONDecoder().decode(TeleCamUser.self, from: userData) {
                    self.authToken = token
                    self.currentUser = user
                    self.isAuthenticated = true
                    await fetchChats()
                } else {
                    self.authError = json["error"] as? String ?? "បរាជ័យក្នុងការចូលប្រើប្រាស់"
                }
            }
        } catch {
            self.authError = "មិនអាចភ្ជាប់ទៅ Server បានទេ: \(error.localizedDescription)"
        }
    }

    func logout() {
        stopPolling()
        authToken = ""
        currentUser = nil
        chats = []
        messagesByChat = [:]
        isAuthenticated = false
    }

    // MARK: - API Calls

    func fetchMe() async {
        guard let data = await authedRequest(endpoint: "/api/me") else { return }
        struct Resp: Decodable { let ok: Bool; let user: TeleCamUser? }
        if let decoded = try? JSONDecoder().decode(Resp.self, from: data), decoded.ok {
            currentUser = decoded.user
        }
    }

    func fetchChats() async {
        guard let data = await authedRequest(endpoint: "/api/chats") else { return }
        struct Resp: Decodable { let ok: Bool; let chats: [ChatChannel]? }
        if let decoded = try? JSONDecoder().decode(Resp.self, from: data), decoded.ok, let list = decoded.chats {
            chats = list
            if activeChatId == 0, let first = list.first {
                activeChatId = first.id
            }
        }
    }

    func searchUsers(query: String) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty,
              let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let data = await authedRequest(endpoint: "/api/users/search?q=\(encoded)") else {
            searchUsersResults = []
            return
        }
        struct Resp: Decodable { let ok: Bool; let users: [TeleCamUser]? }
        if let decoded = try? JSONDecoder().decode(Resp.self, from: data), decoded.ok {
            searchUsersResults = decoded.users ?? []
        }
    }

    func startDirectChat(with user: TeleCamUser) async -> ChatChannel? {
        guard let data = await authedRequest(
            endpoint: "/api/chats/direct",
            method: "POST",
            jsonBody: ["target_user_id": user.id]
        ) else { return nil }
        struct Resp: Decodable { let ok: Bool; let chat: ChatChannel? }
        if let decoded = try? JSONDecoder().decode(Resp.self, from: data), decoded.ok, let ch = decoded.chat {
            await fetchChats()
            return ch
        }
        return nil
    }

    func createGroupChat(title: String, memberIds: [Int]) async -> ChatChannel? {
        guard let data = await authedRequest(
            endpoint: "/api/chats/group",
            method: "POST",
            jsonBody: ["title": title, "member_ids": memberIds]
        ) else { return nil }
        struct Resp: Decodable { let ok: Bool; let chat: ChatChannel? }
        if let decoded = try? JSONDecoder().decode(Resp.self, from: data), decoded.ok, let ch = decoded.chat {
            await fetchChats()
            return ch
        }
        return nil
    }

    func fetchMessages(chatId: Int) async {
        guard let data = await authedRequest(endpoint: "/api/chats/\(chatId)/messages") else { return }
        struct Resp: Decodable { let ok: Bool; let messages: [TeleMessage]? }
        if let decoded = try? JSONDecoder().decode(Resp.self, from: data), decoded.ok, let list = decoded.messages {
            messagesByChat[chatId] = list
        }
    }

    func sendTextMessage(_ text: String, to chatId: Int) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = await authedRequest(
            endpoint: "/api/chats/\(chatId)/messages",
            method: "POST",
            jsonBody: ["text": trimmed, "media_type": "none"]
        )
        await fetchMessages(chatId: chatId)
        await fetchChats()
    }

    func sendPhoto(_ imageData: Data, caption: String = "", to chatId: Int, existingFilename: String? = nil) async -> Bool {
        let chatName = chats.first(where: { $0.id == chatId })?.title
        let filename = existingFilename ?? savePhotoToVault(imageData, channelName: chatName, uploaded: false)
        guard let mediaUrl = await uploadMedia(data: imageData, filename: "photo.jpg", mimeType: "image/jpeg") else {
            return false
        }
        _ = await authedRequest(
            endpoint: "/api/chats/\(chatId)/messages",
            method: "POST",
            jsonBody: ["text": caption, "media_type": "photo", "media_url": mediaUrl]
        )
        if let filename, let idx = vaultItems.firstIndex(where: { $0.filename == filename }) {
            vaultItems[idx].uploadedToServer = true
        }
        await fetchMessages(chatId: chatId)
        await fetchChats()
        return true
    }

    func sendVideo(fileURL: URL, caption: String = "", to chatId: Int, existingFilename: String? = nil) async -> Bool {
        let chatName = chats.first(where: { $0.id == chatId })?.title
        let filename = existingFilename ?? saveVideoToVault(from: fileURL, channelName: chatName, uploaded: false)
        guard let videoData = try? Data(contentsOf: fileURL),
              let mediaUrl = await uploadMedia(data: videoData, filename: "video.mp4", mimeType: "video/mp4") else {
            return false
        }
        _ = await authedRequest(
            endpoint: "/api/chats/\(chatId)/messages",
            method: "POST",
            jsonBody: ["text": caption, "media_type": "video", "media_url": mediaUrl]
        )
        if let filename, let idx = vaultItems.firstIndex(where: { $0.filename == filename }) {
            vaultItems[idx].uploadedToServer = true
        }
        await fetchMessages(chatId: chatId)
        await fetchChats()
        return true
    }

    func sendVoiceMessage(fileURL: URL, durationSeconds: Int, to chatId: Int) async -> Bool {
        guard let audioData = try? Data(contentsOf: fileURL),
              let mediaUrl = await uploadMedia(data: audioData, filename: "voice.m4a", mimeType: "audio/mp4") else {
            return false
        }
        let formatted = String(format: "%d:%02d", durationSeconds / 60, durationSeconds % 60)
        _ = await authedRequest(
            endpoint: "/api/chats/\(chatId)/messages",
            method: "POST",
            jsonBody: ["text": formatted, "media_type": "audio", "media_url": mediaUrl]
        )
        try? FileManager.default.removeItem(at: fileURL)
        await fetchMessages(chatId: chatId)
        await fetchChats()
        return true
    }

    func startPolling(chatId: Int) {
        stopPolling()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.fetchMessages(chatId: chatId)
            }
        }
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - Networking Helpers

    private func authedRequest(endpoint: String, method: String = "GET", jsonBody: [String: Any]? = nil) async -> Data? {
        guard !cleanBaseURL.isEmpty,
              !authToken.isEmpty,
              let url = URL(string: "\(cleanBaseURL)\(endpoint)") else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        if let jsonBody {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: jsonBody)
        }

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, http.statusCode == 401 {
                logout()
                return nil
            }
            return data
        } catch {
            return nil
        }
    }

    private func uploadMedia(data: Data, filename: String, mimeType: String) async -> String? {
        guard !cleanBaseURL.isEmpty,
              !authToken.isEmpty,
              let url = URL(string: "\(cleanBaseURL)/api/upload") else { return nil }

        let boundary = "TeleCam-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        req.httpBody = body

        do {
            let (respData, _) = try await URLSession.shared.data(for: req)
            if let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
               let ok = json["ok"] as? Bool, ok {
                return json["url"] as? String
            }
        } catch {}
        return nil
    }

    // MARK: - Vault Storage

    var vaultDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("TeleCamVault", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func fileURL(for filename: String) -> URL {
        vaultDirectory.appendingPathComponent(filename)
    }

    func savePhotoToVault(_ data: Data, channelName: String?, uploaded: Bool) -> String? {
        let filename = "IMG_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(4)).jpg"
        let url = fileURL(for: filename)
        do {
            try data.write(to: url)
            let item = VaultMediaItem(
                id: UUID().uuidString,
                filename: filename,
                isVideo: false,
                createdAt: Date(),
                uploadedToServer: uploaded,
                channelName: channelName
            )
            vaultItems.insert(item, at: 0)
            return filename
        } catch {
            return nil
        }
    }

    func saveVideoToVault(from tempURL: URL, channelName: String?, uploaded: Bool) -> String? {
        let filename = "VID_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(4)).mp4"
        let destURL = fileURL(for: filename)
        do {
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.copyItem(at: tempURL, to: destURL)
            let item = VaultMediaItem(
                id: UUID().uuidString,
                filename: filename,
                isVideo: true,
                createdAt: Date(),
                uploadedToServer: uploaded,
                channelName: channelName
            )
            vaultItems.insert(item, at: 0)
            return filename
        } catch {
            return nil
        }
    }

    func deleteVaultItem(_ item: VaultMediaItem) {
        try? FileManager.default.removeItem(at: fileURL(for: item.filename))
        vaultItems.removeAll(where: { $0.id == item.id })
    }

    private func saveCodable<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func loadCodable<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
