import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct AppearanceView: View {
    @EnvironmentObject var skinStore: SkinStore
    @State private var backgroundMode: BackgroundMode = .none
    @State private var pickedColor: Color = .blue
    @State private var gradientStart: Color = Color(hex: "#0575E6")
    @State private var gradientEnd: Color = Color(hex: "#021B79")
    @State private var gradientAngle: Double = 160
    @State private var scaleMode: ScaleMode = .fill
    @State private var blurIntensity: Double = 0.5
    @State private var chatOpacity: Double = 0.85
    @State private var saveName: String = ""
    @State private var showSaveField = false
    @State private var isDroppingImage = false
    @State private var previewImage: NSImage?
    enum BackgroundMode: String, CaseIterable {
        case none, color, gradient, image
        var label: String {
            switch self {
            case .none:     return "None"
            case .color:    return "Color"
            case .gradient: return "Gradient"
            case .image:    return "Image"
            }
        }
        var icon: String {
            switch self {
            case .none:     return "circle.slash"
            case .color:    return "paintbrush.fill"
            case .gradient: return "rectangle.fill"
            case .image:    return "photo.fill"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // MARK: Background type picker
                VStack(alignment: .leading, spacing: 10) {
                    Label("Background", systemImage: "photo.on.rectangle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        ForEach(BackgroundMode.allCases, id: \.self) { mode in
                            BackgroundModeButton(
                                mode: mode,
                                isSelected: backgroundMode == mode
                            ) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    backgroundMode = mode
                                }
                                applyBackground()
                            }
                        }
                    }
                }

                // MARK: Mode-specific controls
                switch backgroundMode {
                case .none:
                    EmptyView()

                case .color:
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Pick a color", systemImage: "eyedropper")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        ColorPicker("", selection: $pickedColor)
                            .labelsHidden()
                            .onChange(of: pickedColor) { _, _ in applyBackground() }
                    }

                case .gradient:
                    VStack(alignment: .leading, spacing: 12) {
                        // Gradient presets
                        Label("Presets", systemImage: "sparkles")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                            ForEach(GradientPreset.all) { preset in
                                GradientPresetCard(preset: preset) {
                                    gradientStart = Color(hex: preset.startHex)
                                    gradientEnd   = Color(hex: preset.endHex)
                                    gradientAngle = preset.angle
                                    applyBackground()
                                }
                            }
                        }

                        Divider()

                        // Custom colors
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Start").font(.system(size: 11)).foregroundStyle(.secondary)
                                ColorPicker("", selection: $gradientStart).labelsHidden()
                                    .onChange(of: gradientStart) { _, _ in applyBackground() }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("End").font(.system(size: 11)).foregroundStyle(.secondary)
                                ColorPicker("", selection: $gradientEnd).labelsHidden()
                                    .onChange(of: gradientEnd) { _, _ in applyBackground() }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Angle  \(Int(gradientAngle))°")
                                    .font(.system(size: 11)).foregroundStyle(.secondary)
                                Slider(value: $gradientAngle, in: 0...360)
                                    .frame(width: 100)
                                    .onChange(of: gradientAngle) { _, _ in applyBackground() }
                            }
                        }
                    }

                case .image:
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Drop an image or click to browse", systemImage: "photo.badge.plus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)

                        // Drop zone / preview
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isDroppingImage
                                      ? Color.accentColor.opacity(0.12)
                                      : Color.primary.opacity(0.04))
                                .frame(height: 120)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(
                                            isDroppingImage ? Color.accentColor : Color(nsColor: .separatorColor),
                                            style: StrokeStyle(lineWidth: isDroppingImage ? 2 : 1, dash: [6])
                                        )
                                )

                            if let img = previewImage {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 120)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(alignment: .topTrailing) {
                                        Button {
                                            previewImage = nil
                                            skinStore.activeSkin.background = .none
                                            backgroundMode = .none
                                        } label: {
                                            ZStack {
                                                Circle().fill(Color.black.opacity(0.6)).frame(width: 22, height: 22)
                                                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                        .padding(8)
                                    }
                            } else {
                                VStack(spacing: 8) {
                                    Image(systemName: "photo.badge.plus")
                                        .font(.system(size: 28))
                                        .foregroundStyle(.secondary)
                                    Text("Drop image here")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onTapGesture { pickBackgroundImage() }
                        .onDrop(of: [.image, .png, .jpeg, .fileURL], isTargeted: $isDroppingImage) { providers in
                            handleDrop(providers)
                        }
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDroppingImage)

                        // Scale mode
                        HStack(spacing: 6) {
                            Text("Scale:").font(.system(size: 12)).foregroundStyle(.secondary)
                            ForEach(ScaleMode.allCases, id: \.self) { mode in
                                Toggle(mode.label, isOn: Binding(
                                    get: { scaleMode == mode },
                                    set: { if $0 { scaleMode = mode; applyBackground() } }
                                ))
                                .toggleStyle(.button)
                                .font(.system(size: 11))
                                .controlSize(.small)
                            }
                        }
                    }
                }

                // MARK: Blur & opacity sliders (shown when bg is active)
                if backgroundMode != .none {
                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        Label("Glass Effect", systemImage: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)

                        LabeledSlider(
                            label: "Blur",
                            icon: "aqi.medium",
                            value: $blurIntensity,
                            range: 0...1,
                            hint: blurHint
                        ) { applyBackground() }

                        LabeledSlider(
                            label: "Chat opacity",
                            icon: "square.fill",
                            value: $chatOpacity,
                            range: 0.2...1.0,
                            hint: "\(Int(chatOpacity * 100))%"
                        ) { applyBackground() }
                    }
                }

                Divider()

                // MARK: Saved skins
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Saved Skins", systemImage: "theatermasks.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                showSaveField.toggle()
                            }
                        } label: {
                            Label("Save current", systemImage: "plus")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                    }

                    if showSaveField {
                        HStack {
                            TextField("Skin name…", text: $saveName)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12))
                            Button("Save") {
                                if !saveName.trimmingCharacters(in: .whitespaces).isEmpty {
                                    skinStore.saveCurrentAs(name: saveName)
                                    saveName = ""
                                    showSaveField = false
                                }
                            }
                            .disabled(saveName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    if skinStore.savedSkins.isEmpty {
                        Text("No saved skins yet. Customise the background above and save it.")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    } else {
                        ForEach(skinStore.savedSkins) { skin in
                            SavedSkinRow(skin: skin) {
                                applySkin(skin)
                            } onDelete: {
                                skinStore.deleteSkin(skin)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .onAppear { syncFromStore() }
    }

    // MARK: - Helpers

    private var blurHint: String {
        switch blurIntensity {
        case ..<0.25: return "Clear"
        case ..<0.5:  return "Light"
        case ..<0.75: return "Medium"
        default:      return "Heavy"
        }
    }

    private func applyBackground() {
        switch backgroundMode {
        case .none:
            skinStore.activeSkin.background = .none
        case .color:
            skinStore.activeSkin.background = .color(hex: pickedColor.hexString)
        case .gradient:
            skinStore.activeSkin.background = .gradient(
                startHex: gradientStart.hexString,
                endHex: gradientEnd.hexString,
                angle: gradientAngle
            )
        case .image:
            // image bookmark already set by pickImage/handleDrop
            if case .image(let b, _) = skinStore.activeSkin.background {
                skinStore.activeSkin.background = .image(bookmarkData: b, scaleMode: scaleMode)
            }
        }
        skinStore.activeSkin.blurIntensity = blurIntensity
        skinStore.activeSkin.chatOpacity   = chatOpacity
    }

    private func syncFromStore() {
        blurIntensity = skinStore.activeSkin.blurIntensity
        chatOpacity   = skinStore.activeSkin.chatOpacity
        switch skinStore.activeSkin.background {
        case .none:
            backgroundMode = .none
        case .color(let hex):
            backgroundMode = .color
            pickedColor = Color(hex: hex)
        case .gradient(let s, let e, let a):
            backgroundMode = .gradient
            gradientStart = Color(hex: s)
            gradientEnd   = Color(hex: e)
            gradientAngle = a
        case .image(_, let scale):
            backgroundMode = .image
            scaleMode = scale
            previewImage = skinStore.resolvedImage()
        }
    }

    private func applySkin(_ skin: AppSkin) {
        skinStore.applySkin(skin)
        syncFromStore()
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                    if let data = item as? Data,
                       let url = URL(dataRepresentation: data, relativeTo: nil) {
                        DispatchQueue.main.async { setImageURL(url) }
                    }
                }
                return true
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    if let data, let img = NSImage(data: data) {
                        DispatchQueue.main.async {
                            previewImage = img
                        }
                    }
                }
                return true
            }
        }
        return false
    }

    private func pickBackgroundImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .png, .jpeg, .gif]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose a background image"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            DispatchQueue.main.async { setImageURL(url) }
        }
    }

    private func setImageURL(_ url: URL) {
        guard let bookmark = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) else { return }
        previewImage = NSImage(contentsOf: url)
        skinStore.activeSkin.background = .image(bookmarkData: bookmark, scaleMode: scaleMode)
        skinStore.activeSkin.blurIntensity = blurIntensity
        skinStore.activeSkin.chatOpacity   = chatOpacity
        backgroundMode = .image
    }
}

// MARK: - Background mode button

private struct BackgroundModeButton: View {
    let mode: AppearanceView.BackgroundMode
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: mode.icon)
                    .font(.system(size: 16))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                Text(mode.label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.primary.opacity(isHovered ? 0.05 : 0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.4) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Gradient preset card

private struct GradientPresetCard: View {
    let preset: GradientPreset
    let onSelect: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(
                        colors: [Color(hex: preset.startHex), Color(hex: preset.endHex)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .frame(height: 40)
                    .scaleEffect(isHovered ? 1.04 : 1)
                    .shadow(color: .black.opacity(isHovered ? 0.2 : 0.08), radius: isHovered ? 6 : 2, x: 0, y: 2)
                Text(preset.name)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isHovered)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Labeled slider

private struct LabeledSlider: View {
    let label: String
    let icon: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let hint: String
    let onChange: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 16)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .leading)
            Slider(value: $value, in: range)
                .onChange(of: value) { _, _ in onChange() }
            Text(hint)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(width: 46, alignment: .trailing)
        }
    }
}

// MARK: - Saved skin row

private struct SavedSkinRow: View {
    let skin: AppSkin
    let onApply: () -> Void
    let onDelete: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            // Mini gradient preview
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(skinPreviewFill)
                .frame(width: 36, height: 24)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))

            Text(skin.name)
                .font(.system(size: 13))
            Spacer()

            if isHovered {
                Button("Apply", action: onApply)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .transition(.opacity)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(isHovered ? Color.primary.opacity(0.04) : .clear,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { hovered in
            withAnimation(.easeInOut(duration: 0.15)) { isHovered = hovered }
        }
    }

    private var skinPreviewFill: AnyShapeStyle {
        switch skin.background {
        case .none:
            return AnyShapeStyle(Color(nsColor: .controlBackgroundColor))
        case .color(let hex):
            return AnyShapeStyle(Color(hex: hex))
        case .gradient(let s, let e, _):
            return AnyShapeStyle(LinearGradient(
                colors: [Color(hex: s), Color(hex: e)],
                startPoint: .leading, endPoint: .trailing
            ))
        case .image:
            return AnyShapeStyle(
                LinearGradient(colors: [.gray.opacity(0.4), .gray.opacity(0.2)],
                               startPoint: .leading, endPoint: .trailing)
            )
        }
    }
}
