import SwiftUI

// MARK: - Outlined text

/// 彩色卡通描边文字：用多层白色副本模拟粗描边，避免依赖私有 API。
struct OutlinedText: View {
    let text: String
    let font: Font
    let color: Color
    var outline: Color = .white
    var width: CGFloat = 3

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                let angle = Double(index) * .pi / 4
                Text(text)
                    .font(font)
                    .foregroundStyle(outline)
                    .offset(x: CGFloat(cos(angle)) * width, y: CGFloat(sin(angle)) * width)
            }
            Text(text)
                .font(font)
                .foregroundStyle(color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
    }
}

/// 彩色字母的 Word Monsters logo。
struct BrandLogo: View {
    var size: CGFloat = 46
    private let colors: [Color] = [
        WMColor.blue.base, WMColor.yellow.base, WMColor.orange.base, WMColor.pink.base,
        WMColor.purple.base, WMColor.teal.base, WMColor.green.base,
    ]

    var body: some View {
        let letters = Array("Word Monsters")
        HStack(spacing: 0) {
            ForEach(Array(letters.enumerated()), id: \.offset) { index, letter in
                if letter == " " {
                    Spacer().frame(width: size * 0.28)
                } else {
                    OutlinedText(text: String(letter),
                                 font: WMFont.rounded(size, weight: .heavy),
                                 color: colors[index % colors.count],
                                 width: max(2, size * 0.065))
                }
            }
        }
    }
}

// MARK: - Scene background

struct SceneBackground: View {
    var showHills = true
    var showHouse = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .top) {
                LinearGradient(colors: [WMColor.skyTop, WMColor.skyBottom],
                               startPoint: .top, endPoint: .bottom)
                // 太阳
                SunView()
                    .frame(width: min(w, h) * 0.085, height: min(w, h) * 0.085)
                    .position(x: w * 0.855, y: h * 0.17)
                // 云朵
                CloudCluster(scale: 1.0)
                    .position(x: w * 0.73, y: h * 0.15)
                CloudCluster(scale: 0.72)
                    .position(x: w * 0.09, y: h * 0.2)
                CloudCluster(scale: 0.9)
                    .position(x: w * 0.34, y: h * 0.18)
                CloudCluster(scale: 0.55)
                    .position(x: w * 0.96, y: h * 0.38)
                // 星星点点
                ForEach(0..<8, id: \.self) { i in
                    Image(systemName: "star.fill")
                        .font(.system(size: 8 + CGFloat(i % 3) * 4))
                        .foregroundStyle(.white.opacity(0.45))
                        .position(x: w * (0.15 + 0.1 * CGFloat(i % 7)),
                                  y: h * (0.12 + 0.055 * CGFloat((i * 3) % 5)))
                }
                if showHills {
                    MeadowLayer()
                }
            }
            .frame(width: w, height: h)
        }
        .ignoresSafeArea()
    }
}

struct SunView: View {
    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                Capsule()
                    .fill(WMColor.yellow.base)
                    .frame(width: 5, height: 16)
                    .offset(y: -32)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            Circle()
                .fill(WMColor.yellow.base)
                .overlay(Circle().strokeBorder(WMColor.yellow.shade.opacity(0.4), lineWidth: 2))
            VStack(spacing: 3) {
                HStack(spacing: 9) {
                    Circle().fill(WMColor.ink).frame(width: 5, height: 5)
                    Circle().fill(WMColor.ink).frame(width: 5, height: 5)
                }
                Smile()
                    .stroke(WMColor.ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .frame(width: 16, height: 8)
            }
            HStack(spacing: 16) {
                Circle().fill(WMColor.pink.base.opacity(0.55)).frame(width: 7, height: 7)
                Circle().fill(WMColor.pink.base.opacity(0.55)).frame(width: 7, height: 7)
            }
            .offset(y: 3)
        }
    }
}

struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                          control: CGPoint(x: rect.midX, y: rect.maxY + 4))
        return path
    }
}

struct CloudCluster: View {
    var scale: CGFloat = 1
    var body: some View {
        ZStack {
            Capsule().fill(.white).frame(width: 120, height: 38)
            Circle().fill(.white).frame(width: 54, height: 54).offset(x: -22, y: -16)
            Circle().fill(.white).frame(width: 44, height: 44).offset(x: 18, y: -20)
            Capsule().fill(.white.opacity(0.92)).frame(width: 150, height: 18).offset(y: 14)
        }
        .scaleEffect(scale)
        .opacity(0.96)
    }
}

struct MeadowLayer: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                Ellipse()
                    .fill(WMColor.grassDark)
                    .frame(width: w * 1.6, height: h * 0.30)
                    .position(x: w * 0.12, y: h * 1.02)
                Ellipse()
                    .fill(WMColor.meadow)
                    .frame(width: w * 1.5, height: h * 0.26)
                    .position(x: w * 0.74, y: h * 1.03)
                Ellipse()
                    .fill(WMColor.grassLight)
                    .frame(width: w * 1.35, height: h * 0.20)
                    .position(x: w * 0.3, y: h * 1.04)
            }
            .frame(width: w, height: h)
        }
    }
}

/// 草地上的小花。
struct MeadowFlower: View {
    var color: Color = WMColor.blossomPink
    var scale: CGFloat = 1

    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Circle()
                    .fill(color)
                    .frame(width: 13, height: 13)
                    .offset(y: -9)
                    .rotationEffect(.degrees(Double(i) * 72))
            }
            Circle().fill(WMColor.blossomYellow).frame(width: 10, height: 10)
        }
        .scaleEffect(scale)
    }
}

/// 首页地图上的圆点小路。
struct DottedTrail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY * 0.55))
        path.addCurve(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25),
                      control1: CGPoint(x: rect.width * 0.3, y: rect.maxY),
                      control2: CGPoint(x: rect.width * 0.62, y: rect.minY))
        return path
    }
}

// MARK: - Common components

/// 顶部圆形返回/主页按钮，带立体底边。
struct SceneRoundButton: View {
    let icon: String
    var palette: WMPalette = WMColor.paperPalette
    var diameter: CGFloat = 54
    var accessibility: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(palette.shade).offset(y: 4)
                Circle().fill(palette.base)
                Image(systemName: icon)
                    .font(.system(size: diameter * 0.4, weight: .heavy))
                    .foregroundStyle(palette.onBase)
            }
            .frame(width: diameter, height: diameter + 4)
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(accessibility.isEmpty ? icon : accessibility))
    }
}

/// 儿童界面的“厚块”按钮，支持图标和自定义颜色。
struct KidButton: View {
    let title: String
    var icon: String? = nil
    var palette: WMPalette = WMColor.orange
    var width: CGFloat? = nil
    var height: CGFloat = 64
    var dashed: Bool = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptic.tap()
            action()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.shade)
                    .offset(y: 6)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.base)
                if dashed {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        .padding(6)
                }
                HStack(spacing: 8) {
                    Text(title)
                    if let icon {
                        Image(systemName: icon)
                            .font(.system(size: height * 0.32, weight: .heavy))
                    }
                }
                .font(WMFont.rounded(height * 0.36, weight: .heavy))
                .foregroundStyle(palette.onBase)
                .offset(y: -3)
            }
            .frame(width: width, height: height)
        }
        .buttonStyle(WMPressStyle())
    }
}

/// 白色圆角卡片 + 虚线内边。
struct DashedCard<Content: View>: View {
    var padding: CGFloat = 16
    var fill: Color = WMColor.paper
    var dashColor: Color = WMColor.outline
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(fill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(dashColor.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
                    .padding(5)
            }
            .shadow(color: Color.black.opacity(0.10), radius: 10, y: 5)
    }
}

/// 顶部标题栏（主页、词族标签、进度星星、锁）。
struct PlayTopBar: View {
    let familyTag: String?
    let starsTotal: Int
    let starsFilled: Int
    var showHome = true
    var showLock = true
    var showPause = false
    var compact = false
    var onHome: () -> Void
    var onLock: () -> Void
    var onPause: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: compact ? 8 : 14) {
            if showHome {
                SceneRoundButton(icon: "house.fill", diameter: compact ? 42 : 54, accessibility: "返回首页", action: onHome)
            }
            if let familyTag {
                Text(familyTag)
                    .font(WMFont.rounded(compact ? 18 : 24, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
                    .padding(.horizontal, compact ? 16 : 26)
                    .frame(height: compact ? 36 : 48)
                    .background(WMColor.paper, in: Capsule())
                    .overlay(Capsule().strokeBorder(WMColor.outline.opacity(0.7), lineWidth: 1.5))
            }
            if showPause, let onPause {
                SceneRoundButton(icon: "pause.fill",
                                 palette: WMColor.orange,
                                 diameter: compact ? 38 : 48,
                                 accessibility: "暂停学习",
                                 action: onPause)
            }
            Spacer()
            if starsTotal > 0 {
                if compact && starsTotal > 8 {
                    // 小屏词数较多时不再用“8 颗星 +N”截断显示，直接显示清晰的数量进度，避免误读。
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(WMColor.gold)
                            .shadow(color: WMColor.orange.base.opacity(0.35), radius: 3, y: 2)
                        Text("\(min(starsFilled, starsTotal))/\(starsTotal)")
                            .font(WMFont.rounded(15, weight: .heavy))
                            .foregroundStyle(WMColor.ink)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(WMColor.paper.opacity(0.9), in: Capsule())
                    .overlay(Capsule().strokeBorder(WMColor.orange.base.opacity(0.35), lineWidth: 1.5))
                    .accessibilityLabel(Text("已学 \(min(starsFilled, starsTotal)) 个，共 \(starsTotal) 个单词"))
                } else {
                    HStack(spacing: compact ? 3 : 6) {
                        ForEach(0..<min(starsTotal, 20), id: \.self) { index in
                            Image(systemName: "star.fill")
                                .font(.system(size: compact ? 17 : 26))
                                .foregroundStyle(index < starsFilled ? WMColor.gold : WMColor.outline.opacity(0.85))
                                .shadow(color: index < starsFilled ? WMColor.orange.base.opacity(0.35) : .clear, radius: 3, y: 2)
                        }
                        if starsTotal > 20 {
                            Text("+\(starsTotal - 20)")
                                .font(WMFont.rounded(compact ? 12 : 16, weight: .bold))
                                .foregroundStyle(WMColor.inkSecondary)
                        }
                    }
                    .accessibilityLabel(Text("已学 \(min(starsFilled, starsTotal)) 个，共 \(starsTotal) 个单词"))
                }
            }
            Spacer()
            if showLock {
                SceneRoundButton(icon: "lock.fill",
                                 palette: WMPalette(base: Color(hex: 0xE9F2F7), shade: Color(hex: 0xB9CDD8), onBase: WMColor.inkSecondary),
                                 diameter: compact ? 42 : 54,
                                 accessibility: "家长中心",
                                 action: onLock)
            }
        }
        .padding(.horizontal, compact ? 14 : 30)
        .padding(.top, compact ? 6 : 18)
    }
}

/// 带表情的字母块，用于描写页/造词页的静态字母。
struct LetterBlock: View {
    let letter: Character
    var size: CGFloat = 92
    var showEyes: Bool = true

    var body: some View {
        let palette = WMColor.letter(letter)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                .fill(palette.shade)
                .offset(y: 7)
            RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                .fill(palette.base)
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                        .strokeBorder(.white.opacity(0.5), lineWidth: 3)
                        .padding(5)
                }
            VStack(spacing: 0) {
                if showEyes {
                    HStack(spacing: size * 0.12) {
                        eye(size: size)
                        eye(size: size)
                    }
                    .offset(y: -size * 0.06)
                }
                Text(String(letter))
                    .font(WMFont.rounded(size * 0.46, weight: .heavy))
                    .foregroundStyle(palette.onBase)
                    .offset(y: size * 0.04)
            }
        }
        .frame(width: size, height: size)
    }

    private func eye(size: CGFloat) -> some View {
        ZStack {
            Circle().fill(.white).frame(width: size * 0.18, height: size * 0.18)
            Circle().fill(WMColor.ink).frame(width: size * 0.08, height: size * 0.08).offset(x: 1.5, y: 1)
            Circle().fill(.white).frame(width: size * 0.03, height: size * 0.03).offset(x: -1.5, y: -1.5)
        }
    }
}
