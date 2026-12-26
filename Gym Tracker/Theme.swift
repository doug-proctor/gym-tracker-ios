import SwiftUI

enum Theme {
    static let bg0 = Color(hex: 0x0F0F0E)
    static let bg2 = Color(hex: 0x1E1E1C)
    static let bg3 = Color(hex: 0x272624)
    static let bg4 = Color(hex: 0x302F2C)

    static let fg1 = Color(hex: 0xF6EFE4)
    static let fg2 = Color(hex: 0xC9BBA9)
    static let fg3 = Color(hex: 0x948675)
    static let fgDisabled = Color(hex: 0x5C5247)

    static let accent = Color(hex: 0xE6C79A)
    static let onAccent = Color(hex: 0x20160C)
    static let danger = Color(hex: 0xC8736A)

    static let border1 = Color(hex: 0xF6EFE4, opacity: 0.08)
    static let border2 = Color(hex: 0xF6EFE4, opacity: 0.14)
    static let borderAccent = Color(hex: 0xE6C79A, opacity: 0.45)
    static let accentSoft = Color(hex: 0xE6C79A, opacity: 0.14)

    static let seriesColors: [Color] = [
        Color(hex: 0xB97F5E), Color(hex: 0xC49184), Color(hex: 0x8C9079),
        Color(hex: 0x9B8B79), Color(hex: 0xE6C79A), Color(hex: 0xD9B47E),
    ]
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

struct ScreenHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Theme.fg1)
            Spacer()
            trailing
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.bg2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.border1))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}
