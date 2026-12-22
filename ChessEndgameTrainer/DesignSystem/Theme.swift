import SwiftUI

struct Palette {
    let dark: Bool
    var canvas: Color { Color(hex: dark ? 0x111418 : 0xF5F5F0) }
    var surface: Color { Color(hex: dark ? 0x1C2127 : 0xFFFFFF) }
    var ink: Color { Color(hex: dark ? 0xEDF0F3 : 0x20252B) }
    var secondary: Color { Color(hex: dark ? 0xABB4BD : 0x505B62) }
    var accent: Color { Color(hex: dark ? 0x80C9B5 : 0x176B59) }
    var onAccent: Color { Color(hex: dark ? 0x112A24 : 0xFFFFFF) }
    var line: Color { ink.opacity(dark ? 0.15 : 0.12) }
    static let lightSquare = Color(hex: 0xE2E7D8)
    static let darkSquare = Color(hex: 0x638579)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct Page<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) { content }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 22)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
        }
        .background(Palette(dark: scheme == .dark).canvas.ignoresSafeArea())
    }
}

struct ActionStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    var primary = true

    func makeBody(configuration: Configuration) -> some View {
        let colors = Palette(dark: scheme == .dark)
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .foregroundStyle(primary ? colors.onAccent : colors.ink)
            .background(primary ? colors.accent : colors.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(colors.line, lineWidth: primary ? 0 : 1) }
            .opacity(enabled ? (configuration.isPressed ? 0.72 : 1) : 0.46)
    }
}

struct Panel<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: Content
    var body: some View {
        let colors = Palette(dark: scheme == .dark)
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(colors.line).allowsHitTesting(false) }
    }
}

struct SectionTitle: View {
    let title: LocalizedStringKey
    var body: some View {
        Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
    }
}

func elapsedText(_ seconds: Int) -> String {
    String(format: "%d:%02d", max(0, seconds) / 60, max(0, seconds) % 60)
}
