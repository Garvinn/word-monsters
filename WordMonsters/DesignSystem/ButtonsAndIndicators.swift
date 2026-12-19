import SwiftUI

/// 通用按压效果：按下时缩小到 94%，用于所有自绘按钮。
public struct WMPressStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(WMMotion.quick, value: configuration.isPressed)
    }
}

/// 主按钮：实心色块 + 更深的底边，形成"厚块"质感。
public struct PrimaryButton: View {
    public enum Size {
        case large
        case medium

        var height: CGFloat {
            self == .large ? WMSizing.kidsButtonHeight : WMSizing.adultButtonHeight
        }
    }

    private let title: LocalizedStringKey
    private let palette: WMPalette
    private let size: Size
    private let action: () -> Void

    public init(
        _ title: LocalizedStringKey,
        palette: WMPalette = WMColor.orange,
        size: Size = .large,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.palette = palette
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: WMRadius.xl, style: .continuous)
                    .fill(palette.shade)
                    .offset(y: 6)
                RoundedRectangle(cornerRadius: WMRadius.xl, style: .continuous)
                    .fill(palette.base)
                Text(title)
                    .font(size == .large ? WMFont.kidsHeadline : WMFont.adultHeadline)
                    .foregroundStyle(palette.onBase)
                    .offset(y: -2)
            }
        }
        .buttonStyle(WMPressStyle())
        .frame(height: size.height + 6)
    }
}

/// 圆形图标按钮（返回、喇叭、家长锁、下一步）。
public struct RoundIconButton: View {
    private let systemName: String
    private let palette: WMPalette
    private let diameter: CGFloat
    private let action: () -> Void

    public init(
        _ systemName: String,
        palette: WMPalette = WMColor.paperPalette,
        diameter: CGFloat = WMSizing.roundButton,
        action: @escaping () -> Void
    ) {
        self.systemName = systemName
        self.palette = palette
        self.diameter = diameter
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(palette.shade).offset(y: 4)
                Circle().fill(palette.base)
                Image(systemName: systemName)
                    .font(.system(size: diameter * 0.38, weight: .bold))
                    .foregroundStyle(palette.onBase)
            }
        }
        .buttonStyle(WMPressStyle())
        .frame(width: diameter, height: diameter + 4)
        .accessibilityLabel(Text(systemName))
    }
}

/// 胶囊标签，例如词族 "-at"。
public struct PillLabel: View {
    private let text: LocalizedStringKey
    private let tint: Color

    public init(_ text: LocalizedStringKey, tint: Color = WMColor.orange.base) {
        self.text = text
        self.tint = tint
    }

    public var body: some View {
        Text(text)
            .font(WMFont.kidsBody)
            .foregroundStyle(tint)
            .padding(.horizontal, WMSpacing.m)
            .padding(.vertical, WMSpacing.xs)
            .background(WMColor.paper, in: .capsule)
    }
}

/// 进度星星：一轮里有几个词、已完成几个。
public struct StarProgress: View {
    private let total: Int
    private let filled: Int

    public init(total: Int, filled: Int) {
        self.total = max(total, 0)
        self.filled = min(max(filled, 0), max(total, 0))
    }

    public var body: some View {
        HStack(spacing: WMSpacing.xs) {
            ForEach(0..<total, id: \.self) { index in
                Image(systemName: "star.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(index < filled ? WMColor.gold : WMColor.outline)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(filled) / \(total)"))
    }
}

/// 气泡：小怪物说话、页面提示。指向下方。
public struct SpeechBubble<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: -1) {
            content
                .padding(.horizontal, WMSpacing.xl)
                .padding(.vertical, WMSpacing.m)
                .background(WMColor.paper, in: .rect(cornerRadius: WMRadius.xl))
                .overlay {
                    RoundedRectangle(cornerRadius: WMRadius.xl, style: .continuous)
                        .strokeBorder(WMColor.outline, lineWidth: 1)
                }
            Triangle()
                .fill(WMColor.paper)
                .frame(width: 18, height: 10)
            Rectangle()
                .fill(WMColor.paper)
                .frame(width: 20, height: 2)
                .offset(y: -2)
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
