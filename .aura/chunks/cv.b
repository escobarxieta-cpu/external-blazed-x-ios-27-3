        case "Định Vị": return language.text("freefire.location_main")
        default: return item.project?.name ?? language.text("freefire.location")
        }
    }

    private var skinItems: [PatchLibraryItem] {
        game.skinProjectNames.compactMap { name in
            store.items.first { $0.project?.name == name }
        }
    }

    private func skinDisplayName(for item: PatchLibraryItem) -> String {
        switch item.project?.name ?? item.packageURL.deletingPathExtension().lastPathComponent {
        case "Mod Skin Gojo": return language.text("freefire.gojo")
        default: return item.project?.name ?? language.text("freefire.mod_skin")
        }
    }

    // MARK: - Body
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .strokeBorder(AppTheme.accent.opacity(0.30), lineWidth: 1)
                        .frame(width: 134, height: 134)
                    Circle()
                        .trim(from: 0.10, to: 0.90)
                        .stroke(
                            AngularGradient(colors: [AppTheme.accent, AppTheme.auraCyan, AppTheme.accent], center: .center),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                        )
                        .frame(width: 118, height: 118)
                        .rotationEffect(.degrees(Double(selectedSegment) * 120))
                        .animation(.spring(response: 0.42, dampingFraction: 0.72), value: selectedSegment)
                    FreeFireArtwork(game: game, size: 104)
                }
                .frame(width: 146, height: 146)
                .shadow(color: AppTheme.accent.opacity(0.45), radius: 20)

                Text(language.text(game.titleKey))
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
                HStack(spacing: 6) {
                    Circle()
                        .fill(isGameAvailable ? AppTheme.auraCyan : Color.orange)
                        .frame(width: 5, height: 5)
                    Text("PATCH CONTROL // iOS \(AppInfo.osVersion)")
                        .font(AppTheme.monoFontSmall)
                        .tracking(1.5)
                        .foregroundStyle(AppTheme.accentSoft.opacity(0.85))
                }

                if isLoading {
                    ProgressView(language.text("freefire.loading"))
                        .padding(.vertical, 40)
                } else if let error = loadError {
                    Text(error)
                        .foregroundColor(.red)
                        .padding()
                } else {
                    // Nội dung chính
                    if let project = aimItems.first?.project {
                        Text(project.allBundleIdentifiers.joined(separator: ", "))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if game != .capCut {
                        HStack(spacing: 6) {
                            patchTab(index: 0, titleKey: "freefire.aim_selection", systemImage: "scope")
                            patchTab(index: 1, titleKey: "freefire.holograms", systemImage: "location.fill")
                            patchTab(index: 2, titleKey: "freefire.mod_skin", systemImage: "paintbrush.fill")
                        }
                        .padding(5)
                        .background {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.black.opacity(0.86))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(AppTheme.accent.opacity(0.38), lineWidth: 0.9)
                        }
                        .overlay(alignment: .bottom) {
                            AuraScanLine()
                                .frame(height: 1)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 1)
                        }
                    }

                    if game == .capCut {
                        if let item = aimItems.first {
                            PatchToggleCard(title: language.text("capcut.activate_pro"), systemImage: "crown.fill", isOn: Binding(
                                get: { store.isApplied(item) },
                                set: { setPatchEnabled($0, for: item, group: .capCut) }
                            ), disabled: store.isBusy || !isGameAvailable)
                        }
                    } else if selectedSegment == 0 {
                        if aimItems.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(AppTheme.accent)
                                Text(language.text("patch.empty_title"))
                                    .font(.headline)
                                Text(language.text("patch.empty_message"))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(16)
                            .redGlassPanel(radius: 15)
                        } else {
                            ForEach(aimItems) { item in
                                if item.isLocked {
                                    Button {
                                        store.requestUnlock(for: item)
                                    } label: {
                                        LockedAimPatchCard(title: aimDisplayName(for: item))
                                    }
                                    .buttonStyle(RedPulseButtonStyle(cornerRadius: 15))
                                    .disabled(store.isBusy || !isGameAvailable)
                                } else {
                                    PatchToggleCard(title: aimDisplayName(for: item), systemImage: "scope", isOn: Binding(
                                        get: { store.isApplied(item) },
                                        set: { setPatchEnabled($0, for: item, group: aimToggleGroup) }
                                    ), disabled: store.isBusy || !isGameAvailable)
                                }
                            }
                        }
                    } else if selectedSegment == 1 {
                        ForEach(locationItems) { item in
                            PatchToggleCard(title: locationDisplayName(for: item), systemImage: "location.fill", isOn: Binding(
                                get: { store.isApplied(item) },
                                set: { setPatchEnabled($0, for: item, group: .location) }
                            ), disabled: store.isBusy || !isGameAvailable)
                        }
                    } else {
                        ForEach(skinItems) { item in
                            PatchToggleCard(title: skinDisplayName(for: item), systemImage: "tshirt.fill", isOn: Binding(
                                get: { store.isApplied(item) },
                                set: { setPatchEnabled($0, for: item, group: .skin) }
                            ), disabled: store.isBusy || !isGameAvailable)
                        }
                    }

                    Button {
                        let currentlyAvailable = game.canOpen()
                        isGameAvailable = currentlyAvailable
                        guard currentlyAvailable,
                              let url = URL(string: "\(game.scheme)://") else { return }
                        openURL(url)
                    } label: {
                        Label(
                            isGameAvailable ? language.text(game.openGameKey) : language.text("dashboard.unavailable"),
                            systemImage: isGameAvailable ? "gamecontroller.fill" : "gamecontroller"
                        )
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .disabled(!isGameAvailable)
                    .background(
                        isGameAvailable ? AppTheme.accent : Color(uiColor: .systemGray4),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .buttonStyle(RedPulseButtonStyle(cornerRadius: 12))
                }
            }
            .padding(16)
        }
        .background { AuraBackground() }
        .tint(AppTheme.accent)
        .navigationTitle(language.text(game.titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            isGameAvailable = game.canOpen()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            isGameAvailable = game.canOpen()
        }
        .task {
            await loadPatchLibrary()
        }
        .overlay {
            if store.isBusy {
                PatchActivityOverlay()
            }
        }
        .overlay {
            if let alert = store.alert {
                PatchOperationDialog(alert: alert) {
                    store.alert = nil
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .zIndex(10)
            }
        }
    }

    private func patchTab(index: Int, titleKey: String, systemImage: String) -> some View {
        let isActive = selectedSegment == index
        return Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                selectedSegment = index
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .bold))
                Text(language.text(titleKey))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
            .foregroundStyle(isActive ? .white : AppTheme.accentSoft.opacity(0.72))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isActive ? AppTheme.accent.opacity(0.30) : Color.clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isActive ? AppTheme.accent.opacity(0.85) : Color.clear, lineWidth: 1)
            }
            .shadow(color: isActive ? AppTheme.accent.opacity(0.50) : .clear, radius: 8)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Hàm tải patch (chạy background)
    private func loadPatchLibrary() async {
        // Chỉ tải một lần (dùng static flag)
        guard !Self.loadedGames.contains(game) else {
            // Nếu đã tải, chỉ cần reload store và tắt loading
            await MainActor.run {
                store.reload()
                isLoading = false
            }
            return
        }

        // Bắt đầu loading
        await MainActor.run {
            isLoading = true
            loadError = nil
        }

        // Chạy tác vụ nặng trong background
        await Task.detached(priority: .userInitiated) {
            do {
                // Gọi các hàm install (có thể là đồng bộ, nhưng chạy ở background)
                // Nếu các hàm này throw, catch sẽ bắt
                try await withCheckedThrowingContinuation { continuation in
                    DispatchQueue.global(qos: .userInitiated).async {
                        // Thực hiện cài đặt
                        for patch in game.bundledPatches {
                            if patch.resourceName.hasSuffix(".3105") {
                                PatchProjectLibrary.installBundledFileIfNeeded(
                                    filename: patch.resourceName,
                                    projectName: patch.projectName,
                                    password: patch.password
                                )
                            } else {
                                PatchProjectLibrary.installBundledPackageIfNeeded(
                                    resourceName: patch.resourceName,
                                    projectName: patch.projectName,
                                    password: patch.password
                                )
                            }
                        }

                        // Sau khi cài xong, reload store
                        DispatchQueue.main.async {
                            store.reload()
                            // Đánh dấu đã load
                            Self.loadedGames.insert(game)
                            continuation.resume()
                        }
                    }
                }
                // Cập nhật UI: tắt loading
                await MainActor.run {
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    loadError = "Failed to load patches: \(error.localizedDescription)"
                    isLoading = false
                }
            }
        }.value // chờ task hoàn thành
    }

    // Static flag để chỉ load một lần
    private static var loadedGames: Set<FreeFireGame> = []
}

struct PatchOperationDialog: View {
    @Environment(\.appLanguage) private var language
    let alert: PatchStoreAlert
    let onDismiss: () -> Void

    private var isSuccess: Bool { alert.titleKey == "common.done" }

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
            VStack(spacing: 15) {
                Image(systemName: isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                    .shadow(color: AppTheme.glow, radius: 12)
                Text(language.text(alert.titleKey))
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text(alert.message(language: language))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
                    .multilineTextAlignment(.center)
                Button(action: onDismiss) {
                    Text(language.text("common.ok"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppTheme.accent.opacity(0.86), in: Capsule())
                }
                .buttonStyle(RedPulseButtonStyle(cornerRadius: 24))
            }
            .padding(22)
            .frame(maxWidth: 340)
            .redGlassPanel(radius: 22)
            .padding(.horizontal, 28)
        }
        .animation(.easeOut(duration: 0.18), value: alert.id)
        .accessibilityAddTraits(.isModal)
    }
}

private struct LockedAimPatchCard: View {
    @Environment(\.appLanguage) private var language
    let title: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .foregroundStyle(AppTheme.accent)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(language.text("patch.tap_to_unlock"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.accent)
        }
        .padding(14)
        .redGlassPanel(radius: 15)
    }
}

private struct PatchToggleCard: View {
    let title: String
    let systemImage: String
    @Binding var isOn: Bool
    var disabled = false

    @State private var isPulsing = false

    var body: some View {
        Button {
            guard !disabled else { return }
            let next = !isOn
            withAnimation(.spring(response: 0.30, dampingFraction: 0.76)) {
                isOn = next
            }
            AuraToastCenter.shared.show(
                title: title,
                detail: next ? "OPCIÓN ACTIVADA" : "OPCIÓN RESTAURADA",
                isOn: next
            )
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill((isOn ? AppTheme.accent : AppTheme.accentSoft).opacity(isOn ? 0.22 : 0.10))
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isOn ? AppTheme.accent : AppTheme.accentSoft.opacity(0.85))
                }
                .frame(width: 34, height: 34)
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(AppTheme.accent.opacity(isOn ? 0.70 : 0.28), lineWidth: 0.8)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text(isOn ? "PROTOCOL // ACTIVE" : "PROTOCOL // IDLE")
                        .font(AppTheme.monoFontSmall)
                        .tracking(1.2)
                        .foregroundStyle(isOn ? AppTheme.auraCyan : .white.opacity(0.34))
                }

                Spacer(minLength: 0)

                ZStack {
                    Capsule()
                        .fill(isOn ? AppTheme.accent.opacity(0.85) : Color.white.opacity(0.10))
                        .frame(width: 40, height: 21)
                        .overlay {
                            Capsule()
                                .strokeBorder(AppTheme.accent.opacity(isOn ? 0.90 : 0.28), lineWidth: 0.8)
                        }
                    Circle()
                        .fill(.white)
                        .frame(width: 15, height: 15)
                        .shadow(color: isOn ? AppTheme.accent : .clear, radius: 6)
                        .offset(x: isOn ? 9.5 : -9.5)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.black.opacity(0.88))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        AppTheme.accent.opacity(isOn ? 0.34 : 0.10),
                                        AppTheme.accentDeep.opacity(isOn ? 0.26 : 0.08),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(
                        AppTheme.accent.opacity(isOn ? (isPulsing ? 1.0 : 0.60) : 0.30),
                        lineWidth: isOn ? 1.3 : 0.9
                    )
            }
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(isOn ? AppTheme.accent : Color.white.opacity(0.16))
                    .frame(width: 3)
                    .padding(.vertical, isOn ? 8 : 18)
            }
            .overlay(alignment: .bottom) {
                if isOn {
                    AuraScanLine()
                        .frame(height: 1)
                        .padding(.horizontal, 12)
                }
            }
            .shadow(
                color: AppTheme.accent.opacity(isOn ? (isPulsing ? 0.62 : 0.30) : 0.08),
                radius: isOn ? (isPulsing ? 16 : 9) : 4
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

// MARK: - FreeFireArtwork
private struct FreeFireArtwork: View {
    let game: FreeFireGame
    let size: CGFloat

    var body: some View {
        Group {
            if game == .capCut, let logoURL = URL(string: game.logoURL) {
                AsyncImage(url: logoURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallbackArtwork
                    }
                }
            } else if let image = UIImage(named: game.artworkName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                fallbackArtwork
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
    }

    private var fallbackArtwork: some View {
        Image(systemName: game == .capCut ? "crown.fill" : "gamecontroller.fill")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppTheme.accent)
    }
}

// MARK: - PatchActivityOverlay

/// Floating loader shown in the middle of the screen while a patch is being
/// applied or restored. Text-free so it works the same for every patch.
struct PatchActivityOverlay: View {
    @State private var isSpinning = false
    @State private var isPulsing = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()

            ZStack {
                Circle()
                    .stroke(AppTheme.accent.opacity(0.18), lineWidth: 4)
                    .frame(width: 76, height: 76)

                Circle()
                    .trim(from: 0, to: 0.30)
                    .stroke(
                        AngularGradient(
                            colors: [AppTheme.accent, AppTheme.accentSoft, AppTheme.accent.opacity(0.15)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 4.2, lineCap: .round)
                    )
                    .frame(width: 76, height: 76)
                    .rotationEffect(.degrees(isSpinning ? 360 : 0))

                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 11, height: 11)
                    .blur(radius: 1.2)
                    .opacity(isPulsing ? 1 : 0.35)
                    .scaleEffect(isPulsing ? 1.15 : 0.8)
                    .shadow(color: AppTheme.accent, radius: isPulsing ? 16 : 5)
            }
            .shadow(color: AppTheme.accent.opacity(0.65), radius: 22)
            .frame(width: 120, height: 120)
            .background(Color.clear)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(true)
        .transition(.opacity)
        .onAppear {
            withAnimation(.linear(duration: 0.95).repeatForever(autoreverses: false)) {
                isSpinning = true
            }
            withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}
