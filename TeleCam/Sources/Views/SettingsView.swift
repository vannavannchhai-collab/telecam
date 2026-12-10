import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var telecam: TeleCamService
    @State private var showLogoutConfirm = false

    var body: some View {
        NavigationStack {
            ZStack {
                TeleCamPalette.bgPrimary.ignoresSafeArea()

                Form {
                    if let user = telecam.currentUser {
                        Section {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(telecam.selectedTheme.accentColor)
                                        .frame(width: 52, height: 52)
                                    Text(String(user.displayName.prefix(1)).uppercased())
                                        .font(.title2.bold())
                                        .foregroundColor(.white)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(user.displayName)
                                        .font(.headline)
                                        .foregroundColor(.white)
                                    Text("@\(user.username)")
                                        .font(.subheadline)
                                        .foregroundColor(telecam.selectedTheme.accentColor)
                                    Text(user.phone)
                                        .font(.caption)
                                        .foregroundColor(TeleCamPalette.textSecondary)
                                }
                            }
                            .padding(.vertical, 4)

                            Button(role: .destructive) {
                                showLogoutConfirm = true
                            } label: {
                                Label("ចាកចេញពីគណនី (Log Out)", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                        } header: {
                            Text("គណនីរបស់អ្នក")
                        }
                        .listRowBackground(TeleCamPalette.bgCard)
                    }

                    Section {
                        HStack(spacing: 12) {
                            TeleCamLogoBadge(theme: telecam.selectedTheme, size: 46)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(telecam.brandName)
                                    .font(.headline)
                                    .foregroundColor(.white)
                                Text(telecam.brandTagline)
                                    .font(.caption)
                                    .foregroundColor(TeleCamPalette.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)

                        TextField("ឈ្មោះ Brand", text: $telecam.brandName)
                        TextField("Tagline", text: $telecam.brandTagline)

                        Picker("ពណ៌ Theme", selection: $telecam.selectedTheme) {
                            ForEach(BrandTheme.allCases) { theme in
                                HStack {
                                    Circle()
                                        .fill(theme.accentColor)
                                        .frame(width: 12, height: 12)
                                    Text(theme.displayName)
                                }
                                .tag(theme)
                            }
                        }
                    } header: {
                        Text("Branding ផ្ទាល់ខ្លួន")
                    }
                    .listRowBackground(TeleCamPalette.bgCard)

                    Section {
                        Toggle("ផ្ញើទៅ Chat សកម្មភ្លាមៗក្រោយថត", isOn: $telecam.autoSendCaptures)
                            .tint(telecam.selectedTheme.accentColor)
                        TextField("Server URL", text: $telecam.serverURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } header: {
                        Text("ការកំណត់កាមេរ៉ា និង Server")
                    }
                    .listRowBackground(TeleCamPalette.bgCard)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("ការកំណត់")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("តើអ្នកពិតជាចង់ចាកចេញពីគណនីឬ?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                Button("ចាកចេញ (Log Out)", role: .destructive) {
                    telecam.logout()
                }
                Button("បោះបង់", role: .cancel) {}
            }
        }
    }
}
