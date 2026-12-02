import SwiftUI
import UIKit

enum AppTheme: String, Codable, CaseIterable, Hashable {
    case minimal
    case dark
    case paper

    var title: String {
        switch self {
        case .minimal: return "极简白金"
        case .dark: return "暗夜微光"
        case .paper: return "温润纸感"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .minimal: return nil
        case .dark: return .dark
        case .paper: return .light
        }
    }

    var palette: ThemePalette {
        switch self {
        case .minimal: return ThemePalette.minimal
        case .dark: return ThemePalette.dark
        case .paper: return ThemePalette.paper
        }
    }
}

struct ThemePalette {
    let canvas: Color
    let card: Color
    let cardBorder: Color
    let heroBackground: Color
    let heroText: Color
    let heroSubtext: Color
    let heroTrack: Color
    let heroFill: Color
    let textPrimary: Color
    let textSecondary: Color
    let textMuted: Color
    let accent: Color
    let accentText: Color
    let positive: Color
    let warning: Color
    let danger: Color
    let divider: Color
    let inputBackground: Color
    let iconBackground: Color
    let iconForeground: Color
    let chartBar: Color
    let chartBarPeak: Color
    let ringPalette: [Color]

    static let minimal = ThemePalette(
        canvas: dynamic(light: 0xF6F7F8, dark: 0x0A0B0E),
        card: dynamic(light: 0xFFFFFF, dark: 0x14171D),
        cardBorder: dynamic(light: 0x0F172A, lightAlpha: 0.06, dark: 0xFFFFFF, darkAlpha: 0.07),
        heroBackground: dynamic(light: 0x111418, dark: 0x181D26),
        heroText: Color(hex: "#F8FAFC"),
        heroSubtext: Color.white.opacity(0.60),
        heroTrack: Color.white.opacity(0.14),
        heroFill: dynamic(light: 0x34D399, dark: 0x2DD4BF),
        textPrimary: dynamic(light: 0x0F172A, dark: 0xF1F5F9),
        textSecondary: dynamic(light: 0x64748B, dark: 0x94A3B8),
        textMuted: dynamic(light: 0x94A3B8, dark: 0x64748B),
        accent: dynamic(light: 0x0F172A, dark: 0x2DD4BF),
        accentText: dynamic(light: 0xFFFFFF, dark: 0x042F2E),
        positive: dynamic(light: 0x059669, dark: 0x34D399),
        warning: Color(hex: "#F59E0B"),
        danger: Color(hex: "#F43F5E"),
        divider: dynamic(light: 0x0F172A, lightAlpha: 0.06, dark: 0xFFFFFF, darkAlpha: 0.06),
        inputBackground: dynamic(light: 0xF1F5F9, dark: 0x1E222B),
        iconBackground: dynamic(light: 0xF1F5F9, dark: 0x1E222B),
        iconForeground: dynamic(light: 0x1E293B, dark: 0xE2E8F0),
        chartBar: dynamic(light: 0xCBD5E1, dark: 0x27303F),
        chartBarPeak: dynamic(light: 0x0F172A, dark: 0x2DD4BF),
        ringPalette: [
            dynamic(light: 0x0F172A, dark: 0x2DD4BF),
            dynamic(light: 0x334155, dark: 0x60A5FA),
            Color(hex: "#10B981"),
            dynamic(light: 0x94A3B8, dark: 0xA78BFA),
            dynamic(light: 0xCBD5E1, dark: 0x475569)
        ]
    )

    static let dark = ThemePalette(
        canvas: Color(hex: "#0A0B0E"),
        card: Color(hex: "#14171D"),
        cardBorder: Color.white.opacity(0.07),
        heroBackground: Color(hex: "#181D26"),
        heroText: Color(hex: "#F8FAFC"),
        heroSubtext: Color.white.opacity(0.55),
        heroTrack: Color.white.opacity(0.11),
        heroFill: Color(hex: "#2DD4BF"),
        textPrimary: Color(hex: "#F1F5F9"),
        textSecondary: Color(hex: "#94A3B8"),
        textMuted: Color(hex: "#64748B"),
        accent: Color(hex: "#2DD4BF"),
        accentText: Color(hex: "#042F2E"),
        positive: Color(hex: "#34D399"),
        warning: Color(hex: "#FBBF24"),
        danger: Color(hex: "#FB7185"),
        divider: Color.white.opacity(0.07),
        inputBackground: Color(hex: "#1E222B"),
        iconBackground: Color.white.opacity(0.06),
        iconForeground: Color(hex: "#E2E8F0"),
        chartBar: Color(hex: "#27303F"),
        chartBarPeak: Color(hex: "#2DD4BF"),
        ringPalette: [
            Color(hex: "#2DD4BF"),
            Color(hex: "#60A5FA"),
            Color(hex: "#A78BFA"),
            Color(hex: "#475569"),
            Color(hex: "#334155")
        ]
    )

    static let paper = ThemePalette(
        canvas: Color(hex: "#F4F2EC"),
        card: Color(hex: "#FCFBF8"),
        cardBorder: Color(hex: "#44403C").opacity(0.08),
        heroBackground: Color(hex: "#2C3A32"),
        heroText: Color(hex: "#FAF8F5"),
        heroSubtext: Color(hex: "#FAF8F5").opacity(0.62),
        heroTrack: Color.white.opacity(0.15),
        heroFill: Color(hex: "#D4B483"),
        textPrimary: Color(hex: "#292524"),
        textSecondary: Color(hex: "#78716C"),
        textMuted: Color(hex: "#A8A29E"),
        accent: Color(hex: "#3F5E4D"),
        accentText: Color(hex: "#FAF8F5"),
        positive: Color(hex: "#3F5E4D"),
        warning: Color(hex: "#D97706"),
        danger: Color(hex: "#DC2626"),
        divider: Color(hex: "#44403C").opacity(0.08),
        inputBackground: Color(hex: "#EFECE4"),
        iconBackground: Color(hex: "#EFECE4"),
        iconForeground: Color(hex: "#44403C"),
        chartBar: Color(hex: "#D6D3CB"),
        chartBarPeak: Color(hex: "#3F5E4D"),
        ringPalette: [
            Color(hex: "#3F5E4D"),
            Color(hex: "#B08968"),
            Color(hex: "#6B705C"),
            Color(hex: "#A5A58D"),
            Color(hex: "#D6D3CB")
        ]
    )

    private static func dynamic(
        light: UInt32,
        lightAlpha: CGFloat = 1.0,
        dark: UInt32,
        darkAlpha: CGFloat = 1.0
    ) -> Color {
        Color(uiColor: UIColor { trait in
            let rgb = trait.userInterfaceStyle == .dark ? dark : light
            let alpha = trait.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
            let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
            let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
            let b = CGFloat(rgb & 0xFF) / 255.0
            return UIColor(red: r, green: g, blue: b, alpha: alpha)
        })
    }
}
