import SwiftUI

enum Assets {
    static let directory: URL = {
        let packaged = Bundle.main.resourceURL!.appendingPathComponent("Assets")
        if FileManager.default.fileExists(atPath: packaged.path) { return packaged }
        return Bundle.module.resourceURL!.appendingPathComponent("Assets")
    }()

    static func registerFonts() {
        for font in ["Inter", "GeistMono"] {
            CTFontManagerRegisterFontsForURL(directory.appendingPathComponent(font + ".ttf") as CFURL, .process, nil)
        }
    }

    @MainActor private static var icons = [String: NSImage]()
    @MainActor static func icon(_ name: String, size: CGFloat) -> NSImage {
        let key = "\(name)-\(size)"
        if let cached = icons[key] { return cached }
        let image = NSImage(contentsOf: directory.appendingPathComponent(name + ".svg"))!
        image.isTemplate = true
        image.size = NSSize(width: size, height: size)
        icons[key] = image
        return image
    }
}

struct Icon: View {
    let name: String
    let size: CGFloat
    init(_ name: String, _ size: CGFloat = 14) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image(nsImage: Assets.icon(name, size: size)).renderingMode(.template)
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

enum Stone {
    private static func pair(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }

    static let surface = pair(0xffffff, 0x1c1917)
    static let muted = pair(0xf5f5f4, 0x292524)
    static let border = pair(0xe7e5e4, 0x44403c)
    static let input = pair(0xd6d3d1, 0x57534e)
    static let ink = pair(0x0c0a09, 0xfafaf9)
    static let secondary = pair(0x78716c, 0xa8a29e)
    static let primary = pair(0x1c1917, 0xfafaf9)
    static let accent = pair(0xec6726, 0xf07a3f)
    static let success = pair(0x16a34a, 0x22c55e)
    static let warning = pair(0xd97706, 0xf59e0b)
    static let error = pair(0xdc2626, 0xef4444)
    static let approved = pair(0x15803d, 0x86efac)
    static let review = pair(0xc2410c, 0xfdba74)
    static let changes = pair(0xb91c1c, 0xfca5a5)
}

extension Font {
    static let prTitle = Font.custom("Inter", size: 15).weight(.semibold)
    static let prBody = Font.custom("Inter", size: 13).weight(.medium)
    static let prLabel = Font.custom("Inter", size: 12).weight(.medium)
    static let prCaption = Font.custom("Inter", size: 11)
    static let prMono = Font.custom("Geist Mono", size: 11)
}

struct ControlStyle: ButtonStyle {
    enum Kind { case primary, outline, ghost, icon }
    var kind: Kind = .ghost
    @ViewState private var hover = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.prLabel)
            .foregroundStyle(kind == .primary ? Stone.surface : kind == .icon ? Stone.secondary : Stone.ink)
            .padding(.horizontal, kind == .icon ? 0 : 12)
            .frame(width: kind == .icon ? 28 : nil, height: 28)
            .background(kind == .primary ? Stone.primary : hover && enabled ? Stone.muted : Stone.surface,
                        in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(kind == .outline ? Stone.border : .clear))
            .contentShape(Rectangle())
            .onHover { hover = $0 }
            .opacity(configuration.isPressed ? 0.7 : enabled ? 1 : 0.5)
    }
}

// Use the property wrapper even on SDKs that also declare a State macro.
// The standalone Command Line Tools do not ship SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>
