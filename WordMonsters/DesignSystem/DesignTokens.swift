import SwiftUI
import UIKit

// MARK: - Device layout

enum WMLayout {
    /// iPhone 横屏尺寸紧凑，启用手机专用布局；iPad 保持原来的横屏大屏布局。
    static var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }
}

// MARK: - Palette

/// 每个填充组件使用的一组颜色：表面色、更深的"立体底边"色、表面上的前景色。
public struct WMPalette: Sendable {
    public let base: Color
    public let shade: Color
    public let onBase: Color

    public init(base: Color, shade: Color, onBase: Color) {
        self.base = base
        self.shade = shade
        self.onBase = onBase
    }
}

public extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

// MARK: - Colors

public enum WMColor {
    // 品牌色板
    public static let orange = WMPalette(base: Color(hex: 0xFF8A3D), shade: Color(hex: 0xD9661B), onBase: .white)
    public static let yellow = WMPalette(base: Color(hex: 0xFFD23F), shade: Color(hex: 0xD9A441), onBase: Color(hex: 0x5A4500))
    public static let teal = WMPalette(base: Color(hex: 0x4ECDC4), shade: Color(hex: 0x2A9F97), onBase: .white)
    public static let green = WMPalette(base: Color(hex: 0x7ED957), shade: Color(hex: 0x4FB032), onBase: .white)
    public static let purple = WMPalette(base: Color(hex: 0xB983FF), shade: Color(hex: 0x8A4FE0), onBase: .white)
    public static let pink = WMPalette(base: Color(hex: 0xFF6B9D), shade: Color(hex: 0xD13F78), onBase: .white)
    public static let blue = WMPalette(base: Color(hex: 0x5B8CFF), shade: Color(hex: 0x3B62C9), onBase: .white)
    public static let red = WMPalette(base: Color(hex: 0xFF5E5E), shade: Color(hex: 0xCC3333), onBase: .white)

    /// 白色圆形按钮、卡片等中性表面。
    public static let paperPalette = WMPalette(base: Color(hex: 0xFFFFFF), shade: Color(hex: 0xD8D2C4), onBase: Color(hex: 0x3A2E2E))

    // 背景与中性色
    public static let sky = Color(hex: 0x63C5F3)
    public static let meadow = Color(hex: 0x7ED957)
    public static let cream = Color(hex: 0xFFF1D6)
    public static let paper = Color(hex: 0xFFFFFF)
    public static let paperMuted = Color(hex: 0xF3EEE2)
    public static let paperAlt = Color(hex: 0xF7F7FA)
    public static let outline = Color(hex: 0xD8D2C4)
    public static let slotDash = Color(hex: 0xC9B27A)
    public static let disabled = Color(hex: 0xCFC8B8)

    // 文字
    public static let ink = Color(hex: 0x3A2E2E)
    public static let inkSecondary = Color(hex: 0x7A6A4F)
    public static let inkTertiary = Color(hex: 0xA39A8A)

    // 状态色
    public static let error = Color(hex: 0xE5484D)
    public static let success = Color(hex: 0x4FB032)
    public static let gold = Color(hex: 0xFFC531)

    /// 字母配色是确定性的：同一个字母在任何页面都是同一个颜色。
    /// 同一词族里常见的字母组合（如 c/a/t/h/b）保证互不同色。
    public static func letter(_ letter: Character) -> WMPalette {
        switch letter {
        case "a", "y": return WMColor.yellow
        case "b", "j", "k", "p": return WMColor.blue
        case "c", "l", "w": return WMColor.orange
        case "d", "x", "m", "q": return WMColor.red
        case "e", "n", "s", "z": return WMColor.purple
        case "f", "o", "u": return WMColor.green
        case "g", "h", "r", "v": return WMColor.pink
        case "t", "i": return WMColor.teal
        default: return WMColor.teal
        }
    }
}

// MARK: - Typography

public enum WMFont {
    /// 儿童界面统一使用圆体（SF Pro Rounded），字重只用 medium / bold。
    public static func rounded(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    public static let kidsDisplay = rounded(40)
    public static let kidsTitle = rounded(28)
    public static let kidsHeadline = rounded(22)
    public static let kidsBody = rounded(17, weight: .semibold)
    public static let kidsCaption = rounded(13, weight: .medium)
    public static let letter = rounded(34)

    /// 家长界面使用系统默认字体。
    public static func adult(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    public static let adultTitle = adult(24, weight: .semibold)
    public static let adultHeadline = adult(17, weight: .semibold)
    public static let adultBody = adult(16)
    public static let adultCaption = adult(13)
}

// MARK: - Spacing

/// 间距只允许取 4 的倍数，使用下面的档位，不写魔法数字。
public enum WMSpacing {
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
    public static let xxxl: CGFloat = 48
}

// MARK: - Radius

public enum WMRadius {
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 22
    public static let xxl: CGFloat = 28
    public static let full: CGFloat = 999
}

// MARK: - Sizing

public enum WMSizing {
    /// 儿童界面最小可点区域（iPad 横屏，pt）。
    public static let kidsMinTarget: CGFloat = 96
    public static let kidsButtonHeight: CGFloat = 72
    public static let letterTile: CGFloat = 96
    public static let letterSlot: CGFloat = 104
    public static let roundButton: CGFloat = 56
    public static let bigRoundButton: CGFloat = 72

    /// 家长界面遵循苹果 HIG 的最小可点区域。
    public static let adultMinTarget: CGFloat = 44
    public static let adultButtonHeight: CGFloat = 56
}

// MARK: - Motion

public enum WMMotion {
    public static let quick: Animation = .easeOut(duration: 0.2)
    public static let standard: Animation = .spring(duration: 0.35, bounce: 0.3)
    public static let pop: Animation = .spring(duration: 0.25, bounce: 0.5)
    public static let bounce: Animation = .spring(duration: 0.5, bounce: 0.45)
    public static let gentle: Animation = .easeInOut(duration: 0.6)
}

// MARK: - Scene colors

public extension WMColor {
    static let skyTop = Color(hex: 0x5FC9F8)
    static let skyBottom = Color(hex: 0xC9F2FF)
    static let grassLight = Color(hex: 0xA8EC68)
    static let grassDark = Color(hex: 0x5DBE3C)
    static let wood = Color(hex: 0xE7A45A)
    static let woodLight = Color(hex: 0xF4C27E)
    static let woodDark = Color(hex: 0xB56C2D)
    static let creamCard = Color(hex: 0xFFF7E6)
    static let stageCream = Color(hex: 0xFFF0D2)
    static let leafGreen = Color(hex: 0x4BAE4F)
    static let blossomPink = Color(hex: 0xFF9DBF)
    static let blossomYellow = Color(hex: 0xFFE066)
}
