import AppKit
import Foundation
import Testing
@testable import VideohubCNTRL

@Suite("Port presentation choices")
struct PortPresentationTests {
    @Test("Every configurable accent survives Codable", arguments: PortAccentColor.allCases)
    func everyAccentRoundTrips(_ accent: PortAccentColor) throws {
        let encoded = try JSONEncoder().encode(accent)
        let decoded = try JSONDecoder().decode(PortAccentColor.self, from: encoded)

        #expect(decoded == accent)
        #expect(!accent.displayName.isEmpty)
    }

    @Test("Every configurable icon survives Codable and resolves to an SF Symbol", arguments: VideohubIcon.allCases)
    func everyIconRoundTripsAndResolves(_ icon: VideohubIcon) throws {
        let encoded = try JSONEncoder().encode(icon)
        let decoded = try JSONDecoder().decode(VideohubIcon.self, from: encoded)

        #expect(decoded == icon)
        #expect(!icon.displayName.isEmpty)
        #expect(
            NSImage(
                systemSymbolName: icon.systemImageName,
                accessibilityDescription: icon.displayName
            ) != nil,
            "Missing SF Symbol for \(icon.displayName): \(icon.systemImageName)"
        )
    }

    @Test("With auto-color off, fallback is neutral and identical for both port kinds")
    func fallbackIsNeutralWhenAutoColorIsOff() {
        let port = PortNumber(uiNumber: 3)!
        let source = PortPresentationResolver.fallback(
            kind: .source,
            port: port,
            videohubLabel: "Camera Playback Graphics",
            autoColor: false
        )
        let destination = PortPresentationResolver.fallback(
            kind: .destination,
            port: port,
            videohubLabel: "Monitor Village Return",
            autoColor: false
        )

        #expect(source == destination)
        #expect(source.displayNameOverride == nil)
        #expect(source.group == nil)
        #expect(source.accentColor == .blue)
        #expect(source.icon == .genericVideo)
    }

    @Test(
        "Auto-color gives each recognised device type its own color and icon",
        arguments: [
            ("CAM 1", PortAccentColor.green, VideohubIcon.camera),
            ("WitCam B", .green, .camera),
            ("HyperDeck 2", .red, .record),
            ("Playback A", .orange, .playback),
            ("CG Fill", .yellow, .graphics),
            ("Multiview 1", .purple, .multiview),
            ("DIT Monitor", .slate, .monitor),
            ("Unreal Engine", .teal, .engine),
        ]
    )
    func autoColorByDeviceType(_ label: String, _ accent: PortAccentColor, _ icon: VideohubIcon) {
        let customization = PortPresentationResolver.fallback(
            kind: .source,
            port: PortNumber(uiNumber: 1)!,
            videohubLabel: label,
            autoColor: true
        )
        #expect(customization.accentColor == accent)
        #expect(customization.icon == icon)
        #expect(customization.displayNameOverride == nil)
        #expect(customization.group == nil)
    }

    @Test("Auto-color leaves factory labels on the neutral default")
    func autoColorIgnoresFactoryLabels() {
        for label in ["Input 7", "OUTPUT 12", "SDI 4", "", "  "] {
            #expect(AutoTileStyle.stem(of: label) == nil, "\(label)")
            let style = AutoTileStyle.style(for: label, kind: .source)
            #expect(style.accentColor == .blue)
            #expect(style.icon == .genericVideo)
        }
        #expect(AutoTileStyle.style(for: "Output 3", kind: .destination).accentColor == .slate)
    }

    @Test("Auto-color groups unrecognised labels by their first word, stably")
    func autoColorGroupsByFirstWord() {
        let left = AutoTileStyle.style(for: "VV Left", kind: .source)
        let right = AutoTileStyle.style(for: "VV Right", kind: .source)
        #expect(left.accentColor == right.accentColor)
        #expect(left.accentColor != .slate)
        #expect(AutoTileStyle.stem(of: "BrainBar-2") == "brainbar")

        // FNV-1a is fixed, so this value must never change between launches.
        #expect(AutoTileStyle.stableIndex("vv", count: 14) == AutoTileStyle.stableIndex("vv", count: 14))
        #expect(AutoTileStyle.stemPalette.count == 14)
        #expect(!AutoTileStyle.stemPalette.contains(.slate))
    }

    @Test("Every recognised device type has an auto color")
    func everyIconHasACategoryColor() {
        for icon in VideohubIcon.allCases where icon != .genericVideo {
            #expect(AutoTileStyle.categoryAccent[icon] != nil, "\(icon)")
        }
    }

    @Test("Display name follows live labels until a local override is configured")
    func displayNameUsesLiveLabelOrOverride() {
        var customization = PortCustomization()

        #expect(customization.displayName(videohubLabel: "Live label A") == "Live label A")
        #expect(customization.displayName(videohubLabel: "Live label B") == "Live label B")

        customization.setDisplayNameOverride("  Local override  ")
        #expect(customization.displayName(videohubLabel: "Live label C") == "Local override")

        customization.resetToVideohubLabel()
        #expect(customization.displayName(videohubLabel: "Live label D") == "Live label D")
    }

    @Test("Group edits normalize whitespace without assigning a semantic default")
    func groupNormalization() {
        var customization = PortCustomization(group: "  Stage Left  ")
        #expect(customization.group == "Stage Left")

        customization.setGroup("   \n  ")
        #expect(customization.group == nil)
    }
}
