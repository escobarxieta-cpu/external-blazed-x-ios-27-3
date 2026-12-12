// MARK: - Login

struct AuraLoginView: View {
    @EnvironmentObject private var license: LicenseAuthState
    @Environment(\.appLanguage) private var language
    @FocusState private var keyFocused: Bool
    @State private var glowPhase = false
    @State private var ringRotation: Double = 0

    var body: some View {
        ZStack {
            AuraBackground()

            if license.isValidatingSavedLicense {
                validatingLayer
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        identityHeader
                        accessCard
                        footer
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 26)
                }
            }
        }
        .tint(AppTheme.accent)
        .preferredColorScheme(.dark)
        .task {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                glowPhase = true
            }
            withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) {
                ringRotation = 360
            }
            await license.restoreSavedLicenseIfNeeded()
        }
    }

    private var identityHeader: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .strokeBorder(AppTheme.accent.opacity(0.16), lineWidth: 1)
                    .frame(width: 152, height: 152)

                Circle()
                    .trim(from: 0.04, to: 0.62)
                    .stroke(
                        AngularGradient(
                            colors: [AppTheme.accent, AppTheme.auraCyan, AppTheme.accent.opacity(0.05)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .round)
                    )
                    .frame(width: 126, height: 126)
                    .rotationEffect(.degrees(ringRotation))

                Circle()
                    .trim(from: 0.72, to: 0.96)
                    .stroke(AppTheme.accentSoft.opacity(0.60), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    .frame(width: 104, height: 104)
                    .rotationEffect(.degrees(-ringRotation * 1.4))

                AppLogo(size: 68)
                    .scaleEffect(glowPhase ? 1.05 : 0.95)
            }
            .frame(width: 162, height: 162)
            .shadow(color: AppTheme.accent.opacity(0.45), radius: 26)

            PulsingBrandTitle(title: "𝐄𝐗𝐓𝐄𝐑𝐍𝐀𝐋 𝐁𝐋𝐀𝐙𝐄𝐃 𝐗")

            Text("SECURE ACCESS TERMINAL")
                .font(AppTheme.monoFont)
                .tracking(2.6)
                .foregroundStyle(AppTheme.accentSoft.opacity(0.85))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
                Text("AUTH // LICENSE KEY")
                    .font(AppTheme.monoFont)
                    .tracking(1.6)
                    .foregroundStyle(AppTheme.accentSoft)
                Spacer(minLength: 0)
                statusPill
            }

            Text(language.text("license.login.title"))
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)

            Text(language.text("license.login.description"))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Image(systemName: "key.horizontal.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.accentSoft.opacity(0.9))

                SecureField(language.text("license.login.placeholder"), text: $license.keyInput)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($keyFocused)
                    .onSubmit {
                        Task { await license.activate() }
                    }

                Button {
                    pasteKey()
                } label: {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.accentSoft)
                        .frame(width: 30, height: 30)
                        .background(AppTheme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language.text("license.login.paste"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.78))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        keyFocused ? AppTheme.accent : AppTheme.accent.opacity(0.34),
                        lineWidth: keyFocused ? 1.3 : 0.9
                    )
            }
            .shadow(color: AppTheme.accent.opacity(keyFocused ? 0.45 : 0.10), radius: keyFocused ? 12 : 4)

            Button {
                keyFocused = false
                Task { await license.activate() }
            } label: {
                HStack(spacing: 8) {
                    if license.isBusy {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "bolt.shield.fill")
                            .font(.system(size: 14, weight: .bold))
                    }
                    Text(license.isBusy ? "VERIFICANDO..." : "ACTIVAR LICENCIA")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .tracking(1.4)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [AppTheme.accentDeep, AppTheme.accent.opacity(0.85)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
            }
            .buttonStyle(RedPulseButtonStyle(cornerRadius: 12))
            .disabled(license.isBusy)
            .opacity(license.isBusy ? 0.75 : 1)

            if !license.statusMessage.isEmpty {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: license.isAuthorized ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(license.isAuthorized ? AppTheme.auraCyan : .orange)
                    Text(license.statusMessage)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.78))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.black.opacity(0.55))
                }
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(AppTheme.auraCyan)
                    .frame(width: 5, height: 5)
                Text("TLS // HANDSHAKE ENCRYPTED")
                    .font(AppTheme.monoFontSmall)
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.38))
                Spacer(minLength: 0)
            }
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.90))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [AppTheme.accent.opacity(0.20), AppTheme.accentDeep.opacity(0.22), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppTheme.accent.opacity(0.55), lineWidth: 1)
        }
        .overlay {
            AuraCornerBrackets(length: 16, lineWidth: 1.2)
                .padding(5)
        }
        .shadow(color: AppTheme.accent.opacity(0.32), radius: 20)
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(license.isAuthorized ? Color.green : AppTheme.accent)
                .frame(width: 5, height: 5)
            Text(license.isAuthorized ? "LINKED" : "SECURE")
                .font(AppTheme.monoFontSmall)
                .tracking(1.1)
                .foregroundStyle(.white.opacity(0.82))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background {
            Capsule().strokeBorder(AppTheme.accent.opacity(0.55), lineWidth: 0.8)
        }
    }

    private var validatingLayer: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.20))
                    .frame(width: 140, height: 140)
                    .blur(radius: 22)

                Circle()
                    .trim(from: 0.08, to: 0.82)
                    .stroke(AppTheme.accentSoft, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 108, height: 108)
                    .rotationEffect(.degrees(ringRotation))

                AppLogo(size: 70)
                    .scaleEffect(glowPhase ? 1.08 : 0.94)
            }
            .frame(width: 150, height: 150)

            Text(language.text("license.login.validating_license"))
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .tracking(1.8)
                .foregroundStyle(.white)

            Text("AURA ENGINE // SYNC")
                .font(AppTheme.monoFontSmall)
                .tracking(1.4)
                .foregroundStyle(AppTheme.accentSoft.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        VStack(spacing: 5) {
            Text("EXTERNAL BLZ X - AURA BUILD")
            Text("AES-256 // KEYCHAIN VAULT // DEVICE BOUND")
        }
        .font(AppTheme.monoFontSmall)
        .tracking(1.1)
        .foregroundStyle(.white.opacity(0.32))
        .padding(.top, 2)
    }

    private func pasteKey() {
        guard let value = UIPasteboard.general.string else { return }
        license.keyInput = value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
