import SwiftUI

enum Theme {
    // Colors mapped 1:1 from styles.css (:root variables)
    static let bg = Color(hex: 0xF5F2EA)
    static let surface = Color(hex: 0xFFFDF8)
    static let surface2 = Color(hex: 0xF2EDE3)
    static let surface3 = Color(hex: 0xEAE4D6)
    static let sidebar = Color(hex: 0xEFE9DD)

    static let ink = Color(hex: 0x24271F)
    static let ink2 = Color(hex: 0x4D5146)
    static let muted = Color(hex: 0x68695D)

    static let line = Color(hex: 0xE2DBC9)
    static let lineStrong = Color(hex: 0xCDC4B0)

    static let accent = Color(hex: 0x2F5D4A)
    static let accentStrong = Color(hex: 0x244A3B)
    static let accentSoft = Color(hex: 0xDFE9E1)

    static let danger = Color(hex: 0xB4462F)
    static let danger2 = Color(hex: 0x8F3422)
    static let dangerSoft = Color(hex: 0xFAEAE5)
    static let dangerLine = Color(hex: 0xEFC9BF)
    static let overdueCardBg = Color(hex: 0xFDF1EB)
    static let overdueBadgeBg = Color(hex: 0xF5D6CE)

    static let amber = Color(hex: 0x8A5A14)
    static let done = Color(hex: 0x4F8B64)
    static let planned = Color(hex: 0xD9A13C)

    static let mark = Color(hex: 0x6F5AA8)
    static let markSoft = Color(hex: 0xEFEAF9)
    static let markLine = Color(hex: 0xDDD4EF)
    static let markStrong = Color(hex: 0x8A76BD)
    static let markBg = Color(hex: 0xF3EEFB)
    static let markBgLine = Color(hex: 0xE4DCF3)
    static let markDoneBg = Color(hex: 0xF4F1FB)

    // Motion curves aligned with styles.css (--ease-sheet, --ease-pop, --duration-collapse)
    static let sheetSpring: Animation = .spring(response: 0.34, dampingFraction: 0.86)
    static let popSpring: Animation = .spring(response: 0.30, dampingFraction: 0.70)
    static let collapseAnimation: Animation = .easeInOut(duration: 0.32)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct PaperCardModifier: ViewModifier {
    var background: Color = Theme.surface
    var borderColor: Color = Theme.line
    var cornerRadius: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
    }
}

extension View {
    func paperCard(
        background: Color = Theme.surface,
        borderColor: Color = Theme.line,
        cornerRadius: CGFloat = 14
    ) -> some View {
        modifier(PaperCardModifier(background: background, borderColor: borderColor, cornerRadius: cornerRadius))
    }
}
