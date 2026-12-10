import SwiftUI

enum TeleCamPalette {
    static let bgPrimary = Color(red: 0.05, green: 0.07, blue: 0.11)
    static let bgSecondary = Color(red: 0.09, green: 0.12, blue: 0.18)
    static let bgCard = Color(red: 0.12, green: 0.16, blue: 0.23)
    static let bgBubbleIncoming = Color(red: 0.13, green: 0.17, blue: 0.24)
    static let borderSubtle = Color.white.opacity(0.08)
    static let textSecondary = Color(red: 0.58, green: 0.65, blue: 0.75)
}

struct TeleCamLogoBadge: View {
    var theme: BrandTheme
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [theme.accentColor, theme.secondaryGradient],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .shadow(color: theme.accentColor.opacity(0.35), radius: size * 0.2, y: 2)

            Image(systemName: "camera.aperture")
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundColor(.white)

            Image(systemName: "paperplane.fill")
                .font(.system(size: size * 0.24, weight: .bold))
                .foregroundColor(.white)
                .padding(size * 0.08)
                .background(Circle().fill(TeleCamPalette.bgPrimary))
                .offset(x: size * 0.32, y: size * 0.30)
        }
        .frame(width: size, height: size)
    }
}

struct BrandHeaderPill: View {
    var title: String
    var subtitle: String
    var theme: BrandTheme

    var body: some View {
        HStack(spacing: 10) {
            TeleCamLogoBadge(theme: theme, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(TeleCamPalette.textSecondary)
            }
        }
    }
}
