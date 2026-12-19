import SwiftUI
import AudioToolbox

struct TutorialView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var dragging = false
    @State private var monsterBounce = false

    private let steps = [
        ("你好！来认识你的单词朋友吧！", "点蓝色小喇叭听一听发音。"),
        ("拖动字母！", "把字母拖进空着的小方框里。"),
        ("喂喂小怪物！", "拼完一个单词就能喂饱新朋友。")
    ]

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                SceneBackground()

                // 草地花朵
                MeadowFlower(color: WMColor.blossomPink, scale: 1.1)
                    .position(x: w * 0.07, y: h * 0.87)
                MeadowFlower(color: WMColor.blossomYellow, scale: 0.9)
                    .position(x: w * 0.28, y: h * 0.92)
                MeadowFlower(color: WMColor.blossomPink, scale: 0.8)
                    .position(x: w * 0.91, y: h * 0.9)

                // 顶部栏
                VStack {
                    HStack {
                        SceneRoundButton(icon: "house.fill",
                                         palette: WMColor.orange,
                                         diameter: 58,
                                         accessibility: "跳过引导") {
                            SoundFX.play(SoundFX.tap)
                            onFinish()
                        }
                        Spacer()
                        SceneRoundButton(icon: "speaker.wave.2.fill",
                                         palette: WMColor.blue,
                                         diameter: 58,
                                         accessibility: "再听一次") {
                            SpeechPlayer.shared.speakUI("tutorial_\(step + 1)", fallback: steps[step].0 + steps[step].1)
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 20)
                    Spacer()
                }

                // 标题气泡
                VStack(spacing: 8) {
                    DashedCard(padding: 14, dashColor: WMColor.orange.base.opacity(0.7)) {
                        Text(steps[step].0)
                            .font(WMFont.rounded(30, weight: .heavy))
                            .foregroundStyle(WMColor.orange.base)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: w * 0.54)
                    Text(steps[step].1)
                        .font(WMFont.rounded(17, weight: .semibold))
                        .foregroundStyle(WMColor.ink)
                        .padding(.horizontal, 18).padding(.vertical, 8)
                        .background(.white.opacity(0.86), in: Capsule())
                }
                .position(x: w * 0.55, y: h * 0.14)

                // 主内容
                Group {
                    switch step {
                    case 0: welcomeScene(w: w, h: h)
                    case 1: dragScene(w: w, h: h)
                    default: feedScene(w: w, h: h)
                    }
                }

                // 底部进度与下一步
                HStack {
                    HStack(spacing: 8) {
                        ForEach(0..<steps.count, id: \.self) { i in
                            Capsule()
                                .fill(i == step ? WMColor.orange.base : WMColor.paper.opacity(0.8))
                                .frame(width: i == step ? 28 : 12, height: 12)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.white.opacity(0.55), in: Capsule())
                    Spacer()
                    KidButton(title: step == steps.count - 1 ? "开始学习" : "下一步",
                              icon: step == steps.count - 1 ? "star.fill" : "arrow.right",
                              palette: WMColor.orange,
                              width: 210,
                              height: 68,
                              dashed: true) {
                        SoundFX.play(SoundFX.tap)
                        if step == steps.count - 1 {
                            onFinish()
                        } else {
                            withAnimation(WMMotion.standard) {
                                step += 1
                                dragging = false
                            }
                        }
                    }
                }
                .padding(.horizontal, 34)
                .padding(.bottom, 26)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .onAppear { SpeechPlayer.shared.speakUI("tutorial_1", fallback: steps[0].0 + steps[0].1) }
        .onChange(of: step) { _, newValue in
            SpeechPlayer.shared.speakUI("tutorial_\(newValue + 1)", fallback: steps[newValue].0 + steps[newValue].1)
            if newValue == 1 { startDragDemo() }
        }
    }

    // MARK: Scenes

    private func welcomeScene(w: CGFloat, h: CGFloat) -> some View {
        HStack(spacing: w * 0.03) {
            TheaterStage(width: min(430, w * 0.4), height: min(350, h * 0.48)) {
                WordVisual(word: Word(id: "cat", spelling: "cat", image: "word_cat", emoji: "🐱", meaning: "猫"), size: 170)
            }
            VStack(spacing: 6) {
                MonsterAvatar(code: "teal")
                    .frame(width: min(250, h * 0.34), height: min(250, h * 0.34))
                    .offset(y: monsterBounce ? -10 : 8)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: monsterBounce)
                SpeechBubble {
                    Text("嗨！我是 Momo！")
                        .font(WMFont.rounded(22, weight: .heavy))
                        .foregroundStyle(WMColor.ink)
                }
            }
        }
        .position(x: w * 0.48, y: h * 0.53)
        .onAppear { monsterBounce = true }
    }

    private func dragScene(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            // 左侧舞台与凹槽木牌
            VStack(spacing: 4) {
                TheaterStage(width: min(400, w * 0.37), height: min(320, h * 0.44)) {
                    WordVisual(word: Word(id: "cat", spelling: "cat", image: "word_cat", emoji: "🐱", meaning: "猫"), size: 160)
                }
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(WMColor.creamCard)
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(WMColor.orange.base.opacity(0.75),
                                              style: StrokeStyle(lineWidth: 3, dash: [7, 6]))
                            if index == 0 && dragging {
                                Text("c")
                                    .font(WMFont.rounded(40, weight: .heavy))
                                    .foregroundStyle(WMColor.orange.base)
                            }
                        }
                        .frame(width: 78, height: 78)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(WMColor.wood, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(WMColor.woodDark.opacity(0.35), lineWidth: 2))
            }
            .position(x: w * 0.29, y: h * 0.55)

            // 可拖动的字母 c 和手指示意
            VStack(spacing: -10) {
                LetterTile(letter: "c", isLifted: dragging)
                    .scaleEffect(1.15)
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(WMColor.orange.base)
                    .rotationEffect(.degrees(-8))
                    .shadow(color: .white, radius: 2, x: 0, y: 1)
            }
            .position(x: dragging ? w * 0.265 : w * 0.56, y: dragging ? h * 0.69 : h * 0.57)
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.15).repeatForever(autoreverses: true), value: dragging)

            MonsterAvatar(code: "teal")
                .frame(width: min(190, h * 0.26), height: min(190, h * 0.26))
                .position(x: w * 0.88, y: h * 0.66)
        }
        .onAppear { startDragDemo() }
    }

    private func feedScene(w: CGFloat, h: CGFloat) -> some View {
        HStack(spacing: 24) {
            TheaterStage(width: min(410, w * 0.38), height: min(330, h * 0.45)) {
                WordVisual(word: Word(id: "cat", spelling: "cat", image: "word_cat", emoji: "🐱", meaning: "猫"), size: 170)
            }
            VStack(spacing: 4) {
                ZStack {
                    WordPhotoCard(word: Word(id: "cat", spelling: "cat", image: "word_cat", emoji: "🐱", meaning: "猫"), width: 150, height: 150)
                    Text("cat")
                        .font(WMFont.rounded(34, weight: .heavy))
                        .foregroundStyle(WMColor.orange.base)
                        .offset(y: 50)
                }
                .rotationEffect(.degrees(-6))
                .offset(x: -40, y: -8)
                MonsterAvatar(code: "teal")
                    .frame(width: min(230, h * 0.31), height: min(230, h * 0.31))
                    .offset(x: 30, y: 12)
            }
        }
        .position(x: w * 0.5, y: h * 0.54)
    }

    private func startDragDemo() {
        guard !reduceMotion else { dragging = true; return }
        dragging = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            dragging = true
        }
    }
}

// MARK: - Sound helper

enum SoundFX {
    static func play(_ id: SystemSoundID) {
        guard UserDefaults.standard.object(forKey: "wm.sound") as? Bool ?? true else { return }
        AudioServicesPlaySystemSound(id)
    }

    static let tap: SystemSoundID = 1104
    static let pop: SystemSoundID = 1105
    static let success: SystemSoundID = 1025
    static let wrong: SystemSoundID = 1053
    static let magic: SystemSoundID = 1016
}
