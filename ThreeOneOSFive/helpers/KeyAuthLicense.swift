import Foundation
import Security
import SwiftUI
import UIKit

// Complete these three public application values from the KeyAuth dashboard.
// Never put the KeyAuth owner secret or seller API key in the iOS client.
enum KeyAuthConfiguration {
    static let applicationName = "Escobarxieta's Application"
    static let ownerID = "OTVqN4DP7i"
    static let applicationVersion = "1.0"

    static var isConfigured: Bool {
        !applicationName.hasPrefix("REPLACE_")
            && !ownerID.hasPrefix("REPLACE_")
            && !applicationName.isEmpty
            && !ownerID.isEmpty
    }
}

@MainActor
final class LicenseAuthState: ObservableObject {
    @Published private(set) var isAuthorized = false
    @Published private(set) var isBusy = false
    @Published private(set) var isValidatingSavedUser = true
    @Published private(set) var statusMessage = ""
    @Published private(set) var expiresAt: Date?
    @Published private(set) var activeUsername: String?
    @Published var usernameInput = ""
    @Published var passwordInput = ""

    private let keychain = LoginCredentialsKeychain()
    private let api = KeyAuthLicenseAPI()
    private var restored = false

    var daysRemaining: Int? {
        guard let expiresAt else { return nil }
        return max(0, Int(ceil(expiresAt.timeIntervalSinceNow / 86_400)))
    }

    func restoreSavedCredentialsIfNeeded() async {
        guard !restored else { return }
        restored = true
        defer { isValidatingSavedUser = false }
        guard let credentials = keychain.read() else { return }
        usernameInput = credentials.username
        passwordInput = credentials.password
        await authenticate(username: credentials.username, password: credentials.password, saveOnSuccess: false)
    }

    func login() async {
        await authenticate(username: usernameInput, password: passwordInput, saveOnSuccess: true)
    }

    func signOut() {
        keychain.delete()
        isAuthorized = false
        expiresAt = nil
        activeUsername = nil
        usernameInput = ""
        passwordInput = ""
        statusMessage = NSLocalizedString("license.status.not_active", comment: "")
    }

    private func authenticate(username rawUsername: String, password: String, saveOnSuccess: Bool) async {
        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !username.isEmpty else {
            statusMessage = NSLocalizedString("license.error.empty_username", comment: "")
            return
        }
        guard !password.isEmpty else {
            statusMessage = NSLocalizedString("license.error.empty_password", comment: "")
            return
        }
        guard KeyAuthConfiguration.isConfigured else {
            statusMessage = NSLocalizedString("license.error.configure_keyauth", comment: "")
            return
        }

        isBusy = true
        defer { isBusy = false }
        do {
            let result = try await api.login(username: username, password: password)
            guard result.success else {
                isAuthorized = false
                expiresAt = nil
                activeUsername = nil
                statusMessage = result.message
                return
            }
            isAuthorized = true
            expiresAt = result.expiresAt
            activeUsername = result.username ?? username
            statusMessage = NSLocalizedString("license.status.active", comment: "")
            if saveOnSuccess {
                try keychain.save(username: username, password: password)
            }
        } catch {
            isAuthorized = false
            expiresAt = nil
            activeUsername = nil
            statusMessage = error.localizedDescription
        }
    }
}

private struct KeyAuthLicenseAPI {
    private let endpoint = URL(string: "https://keyauth.win/api/1.3/")!

    func login(username: String, password: String) async throws -> LoginValidationResult {
        let sessionID = try await request([
            "type": "init",
            "ver": KeyAuthConfiguration.applicationVersion,
            "name": KeyAuthConfiguration.applicationName,
            "ownerid": KeyAuthConfiguration.ownerID
        ])
        guard (sessionID["success"] as? Bool) == true else {
            let message = sessionID["message"] as? String ?? "KeyAuth init failed"
            if message == "invalidver" { throw KeyAuthError.invalidVersion }
            throw KeyAuthError.serverMessage(message)
        }
        guard let session = sessionID["sessionid"] as? String, !session.isEmpty else {
            throw KeyAuthError.invalidResponse
        }

        let hwid = deviceHWID()
        let response = try await request([
            "type": "login",
            "username": username,
            "pass": password,
            "sessionid": session,
            "hwid": hwid,
            "name": KeyAuthConfiguration.applicationName,
            "ownerid": KeyAuthConfiguration.ownerID
        ])
        guard let success = response["success"] as? Bool else {
            throw KeyAuthError.invalidResponse
        }
        guard success else {
            return LoginValidationResult(
                success: false,
                message: response["message"] as? String ?? NSLocalizedString("license.error.invalid_credentials", comment: ""),
                username: nil,
                expiresAt: nil
            )
        }
        let info = response["info"] as? [String: Any] ?? [:]
        let expiry = Self.expirationDate(from: info)
        return LoginValidationResult(
            success: true,
            message: response["message"] as? String ?? NSLocalizedString("license.status.active", comment: ""),
            username: info["username"] as? String,
            expiresAt: expiry
        )
    }

    private func request(_ parameters: [String: String]) async throws -> [String: Any] {
        var components = URLComponents()
        components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let formBody = components.percentEncodedQuery?.data(using: .utf8) else {
            throw KeyAuthError.invalidResponse
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = formBody
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            throw KeyAuthError.invalidResponse
        }
        if text == "KeyAuth_Invalid" { throw KeyAuthError.applicationNotFound }
        guard let jsonData = text.data(using: .utf8),
              let object = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw KeyAuthError.invalidResponse
        }
        return object
    }

    private func deviceHWID() -> String {
        if let identifier = UIDevice.current.identifierForVendor?.uuidString, !identifier.isEmpty {
            return identifier
        }
        let storageKey = "KeyAuth.DeviceHWID"
        if let identifier = UserDefaults.standard.string(forKey: storageKey), !identifier.isEmpty {
            return identifier
        }
        let identifier = UUID().uuidString
        UserDefaults.standard.set(identifier, forKey: storageKey)
        return identifier
    }

    private static func expirationDate(from info: Any?) -> Date? {
        guard let info = info as? [String: Any] else { return nil }
        let subscriptions = info["subscriptions"] as? [[String: Any]] ?? []
        let rawValue = subscriptions.compactMap { $0["expiry"] }.first
            ?? info["expiry"]
        if let number = rawValue as? NSNumber {
            return Date(timeIntervalSince1970: number.doubleValue)
        }
        if let string = rawValue as? String, let timestamp = Double(string) {
            return Date(timeIntervalSince1970: timestamp)
        }
        let remaining = subscriptions.compactMap { $0["timeleft"] }.first
            ?? info["timeleft"]
        if let number = remaining as? NSNumber, number.doubleValue > 0 {
            return Date().addingTimeInterval(number.doubleValue)
        }
        if let string = remaining as? String, let seconds = Double(string), seconds > 0 {
            return Date().addingTimeInterval(seconds)
        }
        return nil
    }
}

private struct LoginValidationResult {
    let success: Bool
    let message: String
    let username: String?
    let expiresAt: Date?
}

private enum KeyAuthError: LocalizedError {
    case invalidResponse
    case applicationNotFound
    case invalidVersion
    case serverMessage(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return NSLocalizedString("license.error.connection", comment: "")
        case .applicationNotFound:
            return NSLocalizedString("license.error.app_not_found", comment: "")
        case .invalidVersion:
            return NSLocalizedString("license.error.invalid_version", comment: "")
        case .serverMessage(let message):
            return message
        }
    }
}

private struct LoginCredentialsKeychain {
    private let service = Bundle.main.bundleIdentifier ?? "ExternalBlazedX"
    private let usernameAccount = "keyauth.username"
    private let passwordAccount = "keyauth.password"

    func read() -> (username: String, password: String)? {
        guard let username = read(account: usernameAccount),
              let password = read(account: passwordAccount) else {
            return nil
        }
        return (username, password)
    }

    func save(username: String, password: String) throws {
        try save(username, account: usernameAccount)
        try save(password, account: passwordAccount)
    }

    func delete() {
        delete(account: usernameAccount)
        delete(account: passwordAccount)
        delete(account: "keyauth.license")
    }

    private func read(account: String) -> String? {
        var query = baseQuery(for: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func save(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        let query = baseQuery(for: account)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(insert as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError.unavailable(addStatus) }
        } else if status != errSecSuccess {
            throw KeychainError.unavailable(status)
        }
    }

    private func delete(account: String) {
        SecItemDelete(baseQuery(for: account) as CFDictionary)
    }

    private func baseQuery(for account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    private enum KeychainError: LocalizedError {
        case unavailable(OSStatus)
        var errorDescription: String? {
            guard case .unavailable(let status) = self else { return nil }
            return String(format: NSLocalizedString("license.error.keychain", comment: ""), status)
        }
    }
}

struct LicenseLoginView: View {
    @EnvironmentObject private var license: LicenseAuthState
    @Environment(\.appLanguage) private var language
    @Environment(\.openURL) private var openURL
    @State private var isUsernameVisible = false
    @State private var isPasswordVisible = false
    @State private var isLoadingAnimationActive = false

    var body: some View {
        ZStack {
            if license.isValidatingSavedUser {
                VStack(spacing: 22) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.accent.opacity(0.2))
                            .frame(width: 132, height: 132)
                            .blur(radius: 18)
                        Circle()
                            .trim(from: 0.08, to: 0.82)
                            .stroke(AppTheme.accentSoft, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .frame(width: 102, height: 102)
                            .rotationEffect(.degrees(isLoadingAnimationActive ? 360 : 0))
                            .animation(.linear(duration: 1.1).repeatForever(autoreverses: false), value: isLoadingAnimationActive)
                        AppLogo(size: 66)
                            .shadow(color: AppTheme.accent.opacity(0.95), radius: 20)
                            .scaleEffect(isLoadingAnimationActive ? 1.08 : 0.92)
                            .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isLoadingAnimationActive)
                    }
                    .frame(width: 140, height: 140)
                    Text(language.text("license.login.validating_user"))
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    ZStack {
                        NeonBackdrop().ignoresSafeArea()
                        FallingRedParticlesBackdrop().ignoresSafeArea()
                    }
                }
                .onAppear { isLoadingAnimationActive = true }
            } else {
            NeonBackdrop().ignoresSafeArea()
            FallingRedParticlesBackdrop().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 24) {
                    BrandHeaderView(logoSize: 82, title: "𝐄𝐗𝐓𝐄𝐑𝐍𝐀𝐋 𝐁𝐋𝐀𝐙𝐄𝐃 𝐗")
                    VStack(alignment: .leading, spacing: 18) {
                        Label(language.text("license.login.title"), systemImage: "lock.shield.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(language.text("license.login.description"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 10) {
                            Group {
                                if isUsernameVisible {
                                    TextField(language.text("license.login.username"), text: $license.usernameInput)
                                } else {
                                    SecureField(language.text("license.login.username"), text: $license.usernameInput)
                                }
                            }
                            .textContentType(.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            Button {
                                isUsernameVisible.toggle()
                            } label: {
                                Image(systemName: isUsernameVisible ? "eye.fill" : "eye.slash.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentSoft)
                                    .frame(width: 44, height: 44)
                                    .background(AppTheme.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 11))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(language.text(isUsernameVisible ? "license.login.hide_username" : "license.login.show_username"))
                        }
                        .padding(.horizontal, 12)
                        .redGlassPanel(radius: 14, glow: false)

                        HStack(spacing: 10) {
                            Group {
                                if isPasswordVisible {
                                    TextField(language.text("license.login.password"), text: $license.passwordInput)
                                } else {
                                    SecureField(language.text("license.login.password"), text: $license.passwordInput)
                                }
                            }
                            .textContentType(.password)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .onSubmit { Task { await license.login() } }
                            Button {
                                isPasswordVisible.toggle()
                            } label: {
                                Image(systemName: isPasswordVisible ? "eye.fill" : "eye.slash.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentSoft)
                                    .frame(width: 44, height: 44)
                                    .background(AppTheme.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 11))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(language.text(isPasswordVisible ? "license.login.hide_password" : "license.login.show_password"))
                        }
                        .padding(.horizontal, 12)
                        .redGlassPanel(radius: 14, glow: false)

                        if !license.statusMessage.isEmpty {
                            Text(license.statusMessage)
                                .font(.footnote)
                                .foregroundStyle(license.isAuthorized ? .green : .orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button {
                            Task { await license.login() }
                        } label: {
                            Group {
                                if license.isBusy {
                                    ProgressView().tint(.white)
                                } else {
                                    Label(language.text("license.login.activate"), systemImage: "checkmark.shield.fill")
                                        .font(.headline.weight(.bold))
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(RedPulseButtonStyle(cornerRadius: 14))
                        .disabled(
                            license.isBusy
                                || license.usernameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || license.passwordInput.isEmpty
                        )

                        Button {
                            if var components = URLComponents(string: "https://wa.me/50488660226") {
                                components.queryItems = [
                                    URLQueryItem(name: "text", value: "QUIERO ADQUIRIR EL EXTERNAL PREMIUN CUALES SON LOS PRECIOS")
                                ]
                                if let url = components.url {
                                    openURL(url)
                                }
                            }
                        } label: {
                            Label(language.text("license.login.whatsapp"), systemImage: "message.fill")
                                .font(.headline.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .multilineTextAlignment(.center)
                        }
                        .buttonStyle(RedPulseButtonStyle(cornerRadius: 14))
                    }
                    .padding(20)
                    .background(SettingsOptionCardSurface(radius: 20))
                }
                .padding(.horizontal, AppTheme.pageInset)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height * 0.82, alignment: .center)
                .padding(.vertical, 22)
            }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
        .task { await license.restoreSavedCredentialsIfNeeded() }
    }
}
