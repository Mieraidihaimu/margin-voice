import SwiftUI
import ImageIO
import MarginVoiceCore

public enum Studio {
    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        #if os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
        #else
        return Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
        #endif
    }

    public static let paper = adaptive(0xF7F8F5, 0x111716)
    public static let surface = adaptive(0xFFFFFF, 0x1C2523)
    public static let muted = adaptive(0xE9EFEB, 0x263531)
    public static let border = adaptive(0xE1E7E3, 0x35423E)
    public static let ink = adaptive(0x172F2A, 0xEFF7F2)
    public static let secondary = adaptive(0x536662, 0xB0C2BD)
    public static let accent = adaptive(0x136757, 0x86DAC4)
    public static let evergreen = Color(red: 0.05, green: 0.35, blue: 0.30)
    public static let amber = adaptive(0x98522C, 0xF3B887)

    public static func color(for category: FrameworkCategory) -> Color {
        switch category {
        case .worryManagement: return adaptive(0x4967A2, 0xA8C0FF)
        case .stressReset: return accent
        case .emotionalDiscovery: return adaptive(0xA04F67, 0xFFAFC3)
        case .specificEmotions: return adaptive(0x8A426F, 0xF2A8D5)
        case .structuredThinking: return amber
        case .ideaExploration: return adaptive(0x137284, 0x83D2DF)
        case .dailyClarity: return adaptive(0x745994, 0xCEB1F5)
        }
    }
}

public extension View {
    func studioCard(radius: CGFloat = 16, highlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(Studio.surface, in: shape)
            .overlay(shape.strokeBorder(highlighted ? Studio.accent : Studio.border, lineWidth: highlighted ? 1.5 : 0.7))
            .shadow(color: .black.opacity(0.035), radius: 4, y: 2)
    }

    func studioFilter(selected: Bool) -> some View {
        self.font(.subheadline.weight(.medium))
            .foregroundStyle(selected ? .white : Studio.secondary)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(selected ? Studio.evergreen : Studio.muted, in: Capsule())
            #if os(iOS)
            .frame(minHeight: 44)
            #endif
            .contentShape(Rectangle())
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public enum Landscape: String, CaseIterable, View {
    case forest = "Forest", lake = "Lake", night = "Night"

    public static func forCategory(_ category: FrameworkCategory) -> Landscape {
        switch category {
        case .stressReset, .ideaExploration: return .forest
        case .worryManagement, .structuredThinking: return .lake
        case .dailyClarity, .emotionalDiscovery, .specificEmotions: return .night
        }
    }

    private static let artwork: [Landscape: CGImage] = {
        var images: [Landscape: CGImage] = [:]
        for scene in allCases {
            if let url = Bundle.module.url(forResource: scene.rawValue, withExtension: "jpg"),
               let source = CGImageSourceCreateWithURL(url as CFURL, nil) {
                images[scene] = CGImageSourceCreateImageAtIndex(source, 0, nil)
            }
        }
        return images
    }()

    public var body: some View {
        Studio.evergreen
            .overlay {
                if let image = Self.artwork[self] {
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

public struct StudioHeading: View {
    let title: String
    let subtitle: String

    public init(_ title: String, _ subtitle: String) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 34, weight: .bold, design: .serif))
                .foregroundStyle(Studio.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.body)
                .foregroundStyle(Studio.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

public struct FeaturedDrill: View {
    let item: WritingUpNextItem
    let start: () -> Void

    public init(_ item: WritingUpNextItem, start: @escaping () -> Void) {
        self.item = item
        self.start = start
    }

    public var body: some View {
        let drill = item.recommendedDrill
        VStack(alignment: .leading, spacing: 12) {
            Label("\(item.reason.badgeText) · \(drill.targetSeconds) sec", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
            Text(item.bite.title)
                .font(.system(.title, design: .serif, weight: .bold))
            Text(item.bite.mentalModel)
                .font(.body)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(drill.title)
                .font(.subheadline.weight(.medium))
            Button(action: start) {
                Label("Start drill", systemImage: "play.fill")
                    .font(.headline)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .foregroundStyle(Studio.evergreen)
                    .background(.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 470, alignment: .leading)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                let base = Color(red: 0.07, green: 0.20, blue: 0.26)
                HStack(spacing: 0) {
                    base
                    Landscape.lake
                        .frame(width: min(proxy.size.width, proxy.size.height * 2))
                        .overlay(LinearGradient(colors: [base, base.opacity(0.25)], startPoint: .leading, endPoint: .trailing))
                }
                .background(base)
                .overlay(base.opacity(proxy.size.width < 800 ? 0.42 : 0))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
