import SwiftUI

// MARK: - Letter eyes

/// 字母方块上的一对眼睛，纯代码绘制。
public struct LetterEyes: View {
    public init() {}

    public var body: some View {
        HStack(spacing: 10) {
            eye
            eye
        }
    }

    private var eye: some View {
        ZStack {
            Circle().fill(WMColor.paper)
            Circle()
                .fill(WMColor.ink)
                .frame(width: 6, height: 6)
                .offset(x: 1, y: 1)
        }
        .frame(width: 14, height: 14)
    }
}

// MARK: - Letter tile

/// 字母方块：游乐场里可以拖动的字母小角色。
public struct LetterTile: View {
    private let letter: Character
    private let isLifted: Bool
    private let isShaking: Bool
    private let size: CGFloat

    public init(letter: Character, isLifted: Bool = false, isShaking: Bool = false, size: CGFloat = WMSizing.letterTile) {
        self.letter = letter
        self.isLifted = isLifted
        self.isShaking = isShaking
        self.size = size
    }

    public var body: some View {
        let palette = WMColor.letter(letter)
        let ratio = size / WMSizing.letterTile
        ZStack {
            RoundedRectangle(cornerRadius: max(10, size * 0.18), style: .continuous)
                .fill(palette.shade)
                .offset(y: 6 * ratio)
            RoundedRectangle(cornerRadius: max(10, size * 0.18), style: .continuous)
                .fill(palette.base)
            VStack(spacing: max(0, 2 * ratio)) {
                LetterEyes()
                    .scaleEffect(max(0.62, ratio))
                Text(String(letter))
                    .font(WMFont.rounded(max(22, size * 0.38), weight: .heavy))
                    .foregroundStyle(palette.onBase)
            }
            .offset(y: -6 * ratio)
        }
        .frame(width: size, height: size)
        .scaleEffect(isLifted ? 1.15 : 1)
        .modifier(ShakeEffect(active: isShaking))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("字母 \(String(letter))"))
    }
}

struct ShakeEffect: ViewModifier {
    let active: Bool
    @State private var offsetX: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offsetX)
            .onChange(of: active, initial: false) { _, isOn in
                guard isOn else { return }
                withAnimation(.easeInOut(duration: 0.08).repeatCount(4, autoreverses: true)) {
                    offsetX = 8
                }
                Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    offsetX = 0
                }
            }
    }
}

// MARK: - Letter slot

/// 字母凹槽：空的时候是虚线框，可选显示淡淡的字母提示；放对后变成实线绿框并显示字母。
public struct LetterSlot: View {
    private let letter: Character?
    private let hint: Character?
    private let isHighlighted: Bool
    private let size: CGFloat

    public init(letter: Character? = nil, hint: Character? = nil, isHighlighted: Bool = false, size: CGFloat = WMSizing.letterSlot) {
        self.letter = letter
        self.hint = hint
        self.isHighlighted = isHighlighted
        self.size = size
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: max(8, size * 0.18), style: .continuous)
                .fill(letter == nil ? WMColor.paper.opacity(0.78) : WMColor.paper)
            if let letter {
                RoundedRectangle(cornerRadius: max(8, size * 0.18), style: .continuous)
                    .strokeBorder(WMColor.green.base, lineWidth: max(2, size * 0.03))
                Text(String(letter))
                    .font(.system(size: max(18, size * 0.46), weight: .bold, design: .rounded))
                    .foregroundStyle(WMColor.letter(letter).base)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                if let hint {
                    Text(String(hint))
                        .font(.system(size: max(16, size * 0.42), weight: .bold, design: .rounded))
                        .foregroundStyle(WMColor.letter(hint).base.opacity(0.34))
                        .accessibilityHidden(true)
                }
                RoundedRectangle(cornerRadius: max(8, size * 0.18), style: .continuous)
                    .strokeBorder(
                        isHighlighted ? WMColor.orange.base : WMColor.slotDash,
                        style: StrokeStyle(lineWidth: max(2, size * 0.03), dash: [max(5, size * 0.1), max(4, size * 0.08)])
                    )
            }
        }
        .frame(width: size, height: size)
        .animation(WMMotion.pop, value: letter)
    }
}

// MARK: - Stage

/// 左侧的小剧场：舞台插画 + 上面的单词角色。
public struct StageView<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Image("stage_theater", bundle: .main)
            .resizable()
            .scaledToFit()
            .overlay {
                content
                    .padding(.bottom, 56)
                    .padding(.horizontal, 72)
            }
    }
}

// MARK: - Monster

public struct MonsterAvatar: View {
    private let code: String
    private let isLocked: Bool

    /// - Parameter code: 资源名后缀，如 "teal"、"pink"。
    public init(code: String, isLocked: Bool = false) {
        self.code = code
        self.isLocked = isLocked
    }

    public var body: some View {
        Image("monster_\(code)", bundle: .main)
            .resizable()
            .scaledToFit()
            // 未解锁使用淡色剪影而不是纯灰，保留一点原本的颜色让图鉴更有活力。
            .saturation(isLocked ? 0.25 : 1)
            .opacity(isLocked ? 0.58 : 1)
            .accessibilityHidden(isLocked)
    }
}

// MARK: - Background

/// 天空 + 云 + 太阳 + 草地，全部代码绘制。
public struct WMBackground: View {
    public init() {}

    public var body: some View {
        ZStack {
            WMColor.sky
            Circle()
                .fill(WMColor.yellow.base)
                .frame(width: 54, height: 54)
                .overlay {
                    Circle()
                        .strokeBorder(WMColor.yellow.base.opacity(0.35), lineWidth: 12)
                }
                .offset(x: 520, y: -300)
            Cloud()
                .fill(WMColor.paper.opacity(0.95))
                .frame(width: 90, height: 30)
                .offset(x: -440, y: -240)
            Cloud()
                .fill(WMColor.paper.opacity(0.95))
                .frame(width: 70, height: 24)
                .offset(x: 460, y: -180)
            Ellipse()
                .fill(WMColor.meadow)
                .frame(width: 1600, height: 360)
                .offset(y: 470)
        }
        .ignoresSafeArea()
    }
}

struct Cloud: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.minX, y: rect.midY - rect.height / 6, width: rect.width, height: rect.height / 3 * 2))
        path.addEllipse(in: CGRect(x: rect.width * 0.15, y: rect.minY, width: rect.height * 1.2, height: rect.height * 1.2))
        path.addEllipse(in: CGRect(x: rect.width * 0.5, y: rect.minY + rect.height * 0.15, width: rect.height * 0.9, height: rect.height * 0.9))
        return path
    }
}

// MARK: - Confetti

/// 彩纸：拼对单词后从屏幕顶部飘落。
public struct ConfettiView: View {
    @State private var isFalling = false
    private let colors: [Color] = [
        WMColor.orange.base, WMColor.yellow.base, WMColor.teal.base,
        WMColor.purple.base, WMColor.pink.base, WMColor.green.base,
    ]
    private let count = 40

    public init() {}

    public var body: some View {
        GeometryReader { proxy in
            ForEach(0..<count, id: \.self) { index in
                piece(index: index, size: proxy.size)
            }
        }
        .allowsHitTesting(false)
        .onAppear { isFalling = true }
    }

    private func piece(index: Int, size: CGSize) -> some View {
        let color: Color = colors[index % colors.count]
        let x: CGFloat = size.width * CGFloat(index) / CGFloat(count) + 10
        let y: CGFloat = isFalling ? size.height + 20 : -20
        let delay: Double = Double(index % 8) * 0.08
        let animation: Animation = Animation.easeIn(duration: 1.4).delay(delay)
        return RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: 8, height: 12)
            .position(x: x, y: y)
            .rotationEffect(Angle.degrees(isFalling ? 360 : 0))
            .animation(animation, value: isFalling)
    }
}
