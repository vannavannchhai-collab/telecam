import Foundation
import SwiftUI

enum BrandTheme: String, CaseIterable, Identifiable, Codable {
    case mekongCyan = "mekongCyan"
    case angkorGold = "angkorGold"
    case emeraldPro = "emeraldPro"
    case royalViolet = "royalViolet"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mekongCyan: return "មេគង្គ Cyan"
        case .angkorGold: return "មាសអង្គរ Gold"
        case .emeraldPro: return "មរកត Emerald"
        case .royalViolet: return "ស្វាយរាជ Violet"
        }
    }

    var accentColor: Color {
        switch self {
        case .mekongCyan: return Color(red: 0.16, green: 0.67, blue: 0.93)
        case .angkorGold: return Color(red: 0.96, green: 0.72, blue: 0.20)
        case .emeraldPro: return Color(red: 0.10, green: 0.78, blue: 0.56)
        case .royalViolet: return Color(red: 0.62, green: 0.44, blue: 0.98)
        }
    }

    var secondaryGradient: Color {
        switch self {
        case .mekongCyan: return Color(red: 0.05, green: 0.42, blue: 0.78)
        case .angkorGold: return Color(red: 0.78, green: 0.44, blue: 0.08)
        case .emeraldPro: return Color(red: 0.04, green: 0.52, blue: 0.40)
        case .royalViolet: return Color(red: 0.36, green: 0.20, blue: 0.76)
        }
    }
}

enum ChatFilterTab: String, CaseIterable, Identifiable {
    case all = "ទាំងអស់"
    case personal = "ឯកជន"
    case groups = "ក្រុម"

    var id: String { rawValue }
}

struct TeleCamUser: Identifiable, Codable, Equatable {
    var id: Int
    var phone: String
    var username: String
    var displayName: String

    enum CodingKeys: String, CodingKey {
        case id, phone, username
        case displayName = "display_name"
    }
}

struct ChatChannel: Identifiable, Codable, Hashable {
    var id: Int
    var title: String
    var isGroup: Bool
    var lastMessage: String
    var lastTimestamp: TimeInterval

    enum CodingKeys: String, CodingKey {
        case id, title
        case isGroup = "is_group"
        case lastMessage = "last_message"
        case lastTimestamp = "last_timestamp"
    }

    var date: Date {
        Date(timeIntervalSince1970: lastTimestamp)
    }
}

struct TeleMessage: Identifiable, Codable, Hashable {
    var id: Int
    var chatId: Int
    var senderId: Int
    var senderName: String
    var isOutgoing: Bool
    var text: String
    var mediaType: String
    var mediaUrl: String?
    var timestamp: TimeInterval

    enum CodingKeys: String, CodingKey {
        case id, text, timestamp
        case chatId = "chat_id"
        case senderId = "sender_id"
        case senderName = "sender_name"
        case isOutgoing = "is_outgoing"
        case mediaType = "media_type"
        case mediaUrl = "media_url"
    }

    var date: Date {
        Date(timeIntervalSince1970: timestamp)
    }
}

struct VaultMediaItem: Identifiable, Codable, Hashable {
    var id: String
    var filename: String
    var isVideo: Bool
    var createdAt: Date
    var uploadedToServer: Bool
    var channelName: String?
}
