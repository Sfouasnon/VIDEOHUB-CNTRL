import SwiftUI

struct PortPresentation: Equatable {
    var displayName: String
    var group: String?
    var accentColor: PortAccentColor
    var icon: VideohubIcon
    var formatBadge: SignalFormatBadge?
}

extension PortAccentColor {
    /// Tile accents sit on a dark surface, so the custom values are chosen for
    /// separation against each other and against the neighbouring system
    /// colours rather than for fidelity to any named swatch.
    var color: Color {
        switch self {
        case .blue: .blue
        case .cyan: .cyan
        case .green: .green
        case .yellow: .yellow
        case .orange: .orange
        case .red: .red
        case .purple: .purple
        case .pink: .pink
        case .teal: .teal
        case .indigo: .indigo
        case .mint: .mint
        case .lime: Color(red: 0.62, green: 0.86, blue: 0.20)
        case .amber: Color(red: 1.00, green: 0.70, blue: 0.12)
        case .brown: .brown
        case .slate: Color(red: 0.55, green: 0.60, blue: 0.68)
        }
    }
}

enum PortPresentationResolver {
    /// The look of a tile with no saved customization.
    ///
    /// With `autoColor` on, the color and icon are inferred from the live
    /// router label, so tiles arrive color-coded without anyone touching them.
    /// Nothing inferred here is saved: it is recomputed from the label every
    /// time, so renaming a port on the router recolors its tile, and any
    /// Customize Tile edit replaces it outright. The name and group are never
    /// inferred; the live label stays the source of truth for the name.
    static func fallback(
        kind: PortKind,
        port: PortNumber,
        videohubLabel: String,
        autoColor: Bool = false
    ) -> PortCustomization {
        _ = port
        guard autoColor else {
            return PortCustomization(accentColor: .blue, icon: .genericVideo, group: nil)
        }
        let style = AutoTileStyle.style(for: videohubLabel, kind: kind)
        return PortCustomization(accentColor: style.accentColor, icon: style.icon, group: nil)
    }
}

/// Label-driven tile colors.
///
/// A recognised device type gets a fixed color, so a camera is green on every
/// router and in every show. A label that names no known type is colored by
/// its first word, so related ports ("VV Left", "VV Right") share a color
/// while unrelated ones spread across the palette. Factory labels such as
/// "Input 7" carry no information and stay on the neutral default.
enum AutoTileStyle {
    static func style(for label: String, kind: PortKind) -> TileStyle {
        // Checked first: "SDI 4" is a factory label, not a converter.
        guard let stem = stem(of: label) else {
            return TileStyle(accentColor: kind == .source ? .blue : .slate, icon: .genericVideo)
        }
        let icon = CompanionConfigImport.icon(for: label)
        if let accent = categoryAccent[icon] {
            return TileStyle(accentColor: accent, icon: icon)
        }
        return TileStyle(accentColor: stemPalette[stableIndex(stem, count: stemPalette.count)], icon: icon)
    }

    /// One color per device type. Destinations are mostly monitors, so
    /// monitors take the quiet slate and the sources feeding them stand out.
    static let categoryAccent: [VideohubIcon: PortAccentColor] = [
        .camera: .green,
        .playback: .orange,
        .record: .red,
        .graphics: .yellow,
        .multiview: .purple,
        .monitor: .slate,
        .return: .mint,
        .engine: .teal,
        .simulcam: .cyan,
        .motionCapture: .pink,
        .retarget: .indigo,
        .scopes: .lime,
        .laptop: .amber,
        .converter: .brown,
        .router: .brown,
    ]

    /// Colors handed to unrecognised labels. Slate is left out so a colored
    /// tile never looks like an unconfigured one.
    static let stemPalette: [PortAccentColor] = [
        .blue, .cyan, .green, .yellow, .orange, .red, .purple,
        .pink, .teal, .indigo, .mint, .lime, .amber, .brown,
    ]

    /// The first word of the label, lowercased, or nil for an empty or
    /// factory label ("Input 3", "OUTPUT 12", "SDI 4").
    static func stem(of label: String) -> String? {
        let words = label.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        guard let first = words.first else { return nil }
        let factory: Set<String> = [
            "input", "output", "in", "out", "sdi", "port",
            "source", "destination", "dest", "src",
        ]
        if factory.contains(first), words.dropFirst().allSatisfy({ Int($0) != nil }) {
            return nil
        }
        guard let word = words.first(where: { $0.contains(where: \.isLetter) }) else {
            return nil
        }
        return word.filter(\.isLetter)
    }

    /// FNV-1a, because `Hasher` is seeded per launch and a tile must keep
    /// its color between launches.
    static func stableIndex(_ text: String, count: Int) -> Int {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return Int(hash % UInt64(count))
    }
}
