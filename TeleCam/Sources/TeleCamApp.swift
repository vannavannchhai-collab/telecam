import SwiftUI

@main
struct TeleCamApp: App {
    @StateObject private var telecamService = TeleCamService()
    @State private var selectedTab: Int = 0

    var body: some Scene {
        WindowGroup {
            Group {
                if telecamService.isAuthenticated {
                    TabView(selection: $selectedTab) {
                        ChatsView(selectedTab: $selectedTab)
                            .tabItem {
                                Label("សារជជែក", systemImage: "bubble.left.and.bubble.right.fill")
                            }
                            .tag(0)

                        CameraView()
                            .tabItem {
                                Label("កាមេរ៉ា", systemImage: "camera.aperture")
                            }
                            .tag(1)

                        VaultView()
                            .tabItem {
                                Label("ឃ្លាំងមេឌៀ", systemImage: "photo.on.rectangle.angled")
                            }
                            .tag(2)

                        SettingsView()
                            .tabItem {
                                Label("ការកំណត់", systemImage: "gearshape.fill")
                            }
                            .tag(3)
                    }
                } else {
                    AuthView()
                }
            }
            .environmentObject(telecamService)
            .tint(telecamService.selectedTheme.accentColor)
            .preferredColorScheme(.dark)
        }
    }
}
