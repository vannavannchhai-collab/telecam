import SwiftUI

struct AuthView: View {
    @EnvironmentObject var telecam: TeleCamService

    @State private var isRegisterMode = true
    @State private var phone = "+855"
    @State private var username = ""
    @State private var displayName = ""
    @State private var loginIdentifier = ""
    @State private var password = ""

    var body: some View {
        ZStack {
            TeleCamPalette.bgPrimary.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 24)

                    TeleCamLogoBadge(theme: telecam.selectedTheme, size: 84)

                    VStack(spacing: 6) {
                        Text(telecam.brandName)
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(telecam.brandTagline)
                            .font(.subheadline)
                            .foregroundColor(TeleCamPalette.textSecondary)
                    }

                    // Mode Picker
                    Picker("Mode", selection: $isRegisterMode) {
                        Text("បង្កើតគណនីថ្មី").tag(true)
                        Text("ចូលគណនី").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 20)

                    VStack(spacing: 14) {
                        if TeleCamConfig.defaultServerURL.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("អាសយដ្ឋាន Server (Render URL)")
                                    .font(.caption.bold())
                                    .foregroundColor(TeleCamPalette.textSecondary)
                                TextField("https://telecam-kh-server.onrender.com", text: $telecam.serverURL)
                                    .keyboardType(.URL)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .padding()
                                    .background(TeleCamPalette.bgCard)
                                    .cornerRadius(12)
                                    .foregroundColor(.white)
                            }
                        }

                        if isRegisterMode {
                            TextField("ឈ្មោះបង្ហាញ (ឧ. ឆៃ វណ្ណា)", text: $displayName)
                                .padding()
                                .background(TeleCamPalette.bgCard)
                                .cornerRadius(12)
                                .foregroundColor(.white)

                            TextField("ឈ្មោះគណនី @username (ឧ. chhai)", text: $username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding()
                                .background(TeleCamPalette.bgCard)
                                .cornerRadius(12)
                                .foregroundColor(.white)

                            TextField("លេខទូរស័ព្ទ (+855...)", text: $phone)
                                .keyboardType(.phonePad)
                                .padding()
                                .background(TeleCamPalette.bgCard)
                                .cornerRadius(12)
                                .foregroundColor(.white)
                        } else {
                            TextField("លេខទូរស័ព្ទ ឬ @username", text: $loginIdentifier)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding()
                                .background(TeleCamPalette.bgCard)
                                .cornerRadius(12)
                                .foregroundColor(.white)
                        }

                        SecureField("ពាក្យសម្ងាត់ (យ៉ាងតិច ៤ តួ)", text: $password)
                            .padding()
                            .background(TeleCamPalette.bgCard)
                            .cornerRadius(12)
                            .foregroundColor(.white)

                        if let err = telecam.authError {
                            Text(err)
                                .font(.caption)
                                .foregroundColor(.red)
                                .multilineTextAlignment(.center)
                        }

                        Button {
                            Task {
                                if isRegisterMode {
                                    await telecam.register(
                                        phone: phone,
                                        username: username,
                                        displayName: displayName,
                                        password: password
                                    )
                                } else {
                                    await telecam.login(
                                        identifier: loginIdentifier,
                                        password: password
                                    )
                                }
                            }
                        } label: {
                            HStack {
                                if telecam.isLoading {
                                    ProgressView().tint(.white)
                                }
                                Text(isRegisterMode ? "ចុះឈ្មោះប្រើប្រាស់" : "ចូលគណនី")
                                    .font(.headline)
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(telecam.selectedTheme.accentColor)
                            .cornerRadius(14)
                        }
                        .disabled(telecam.isLoading)
                    }
                    .padding(20)
                    .background(TeleCamPalette.bgSecondary)
                    .cornerRadius(22)
                    .padding(.horizontal, 20)

                    Text("ប្រព័ន្ធផ្ទាល់ខ្លួន ១០០% សម្រាប់ប្រជាជនកម្ពុជា 🇰🇭")
                        .font(.caption)
                        .foregroundColor(TeleCamPalette.textSecondary)

                    Spacer()
                }
            }
        }
    }
}
