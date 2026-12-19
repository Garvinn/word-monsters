import SwiftUI

/// 喂一喂：把学会的单词喂给怪物，庆祝完成整个六步学习。
struct FeedMonsterView: View {
    let familyID: String
    let wordID: String

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false
    @State private var showConfetti = false
    @State private var cardIn = false
    @State private var hearts = false

    private var context: PlayWordContext? {
        PlayWordContext(state: state, familyID: familyID, wordID: wordID)
    }

    var body: some View {
        if let context {
            PlayShell(family: context.family, starsFilled: context.starsFilled, starsTotal: context.starsTotal) { size in
                let w = size.width
                let h = size.height
                let compact = WMLayout.isPhone || h < 480
                ZStack {
                    // 标题
                    VStack(alignment: .leading, spacing: 4) {
                        PlayHeading(title: "喂一喂", subtitle: "啊呜啊呜，把单词喂给小怪物吧！",
                                    width: min(w * (compact ? 0.36 : 0.34), compact ? 300 : 390),
                                    compact: compact)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, compact ? 16 : 42)
                    .padding(.top, compact ? 2 : 12)

                    HStack(alignment: .center, spacing: compact ? 8 : 20) {
                        // 左侧：吃东西的怪物
                        ZStack {
                            ForEach(0..<5, id: \.self) { i in
                                Image(systemName: i.isMultiple(of: 2) ? "heart.fill" : "star.fill")
                                    .font(.system(size: compact ? 18 : (i.isMultiple(of: 2) ? 30 : 24)))
                                    .foregroundStyle(i.isMultiple(of: 2) ? WMColor.pink.base : WMColor.gold)
                                    .offset(x: CGFloat(i - 2) * (compact ? 26 : 42),
                                            y: hearts ? (compact ? -52 - CGFloat(i % 2) * 12 : -90 - CGFloat(i % 2) * 20) : (compact ? 10 : 20))
                                    .opacity(hearts ? 0.0 : 0.9)
                                    .animation(reduceMotion ? nil : .easeOut(duration: 1.4).repeatForever(autoreverses: false).delay(Double(i) * 0.18), value: hearts)
                            }
                            MonsterAvatar(code: context.family.monsterImage)
                                .frame(width: compact ? min(w * 0.24, 180) : min(w * 0.3, 360),
                                       height: compact ? min(w * 0.24, 180) : min(w * 0.3, 360))
                                .scaleEffect(bounce ? 1.06 : 0.96)
                                .rotationEffect(.degrees(bounce ? 3 : -3))
                                .shadow(color: .black.opacity(0.12), radius: 12, y: 10)
                        }
                        .frame(width: compact ? min(w * 0.28, 230) : min(w * 0.36, 430),
                               height: compact ? min(h * 0.56, 190) : min(h * 0.62, 470))

                        Spacer(minLength: 0)

                        // 右侧：单词卡片
                        ZStack {
                            WordPhotoCard(word: context.word,
                                          width: compact ? min(w * 0.17, 126) : min(w * 0.24, 260),
                                          height: compact ? min(w * 0.17, 126) : min(w * 0.24, 260))
                                .rotationEffect(.degrees(-5))
                                .offset(x: compact ? min(w * 0.04, 30) : min(w * 0.06, 55),
                                        y: compact ? -min(h * 0.12, 38) : -min(h * 0.1, 70))
                                .scaleEffect(cardIn ? 1 : 0.6)
                                .opacity(cardIn ? 1 : 0)

                            VStack(spacing: compact ? 2 : 8) {
                                Text(context.word.spelling)
                                    .font(WMFont.rounded(compact ? 46 : 74, weight: .heavy))
                                    .foregroundStyle(WMColor.orange.base)
                                    .minimumScaleFactor(0.6)
                                    .lineLimit(1)
                                    .shadow(color: WMColor.orange.shade.opacity(0.35), radius: 0, x: 0, y: 5)
                                Text("\(context.word.spelling) / \(context.word.meaning)")
                                    .font(WMFont.rounded(compact ? 13 : 19, weight: .bold))
                                    .foregroundStyle(WMColor.inkSecondary)
                                    .padding(.horizontal, compact ? 12 : 18).padding(.vertical, compact ? 3 : 6)
                                    .background(.white.opacity(0.85), in: Capsule())
                            }
                            .offset(y: compact ? min(h * 0.19, 62) : min(h * 0.19, 140))

                            Image(systemName: "hand.point.up.fill")
                                .font(.system(size: compact ? 26 : 42))
                                .foregroundStyle(WMColor.orange.base.opacity(0.85))
                                .rotationEffect(.degrees(-12))
                                .offset(x: compact ? -min(w * 0.10, 74) : -min(w * 0.12, 120),
                                        y: compact ? min(h * 0.04, 10) : min(h * 0.05, 35))
                                .opacity(cardIn ? 1 : 0)
                        }
                        .frame(width: min(w * (compact ? 0.38 : 0.42), compact ? 320 : 480),
                               height: min(h * (compact ? 0.64 : 0.64), compact ? 230 : 500))
                    }
                    .padding(.horizontal, compact ? 16 : 48)
                    .padding(.top, compact ? 52 : 70)
                    .padding(.bottom, compact ? 54 : 0)

                    // 底部按钮
                    HStack {
                        Button {
                            SoundFX.play(SoundFX.pop)
                            Haptic.tap()
                            SpeechPlayer.shared.speakWord(context.word)
                            withAnimation(WMMotion.pop) { cardIn.toggle() }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "speaker.wave.2.fill")
                                Text("听一听")
                            }
                            .font(WMFont.rounded(compact ? 18 : 22, weight: .heavy))
                            .foregroundStyle(WMColor.purple.base)
                            .padding(.horizontal, compact ? 16 : 24).padding(.vertical, compact ? 8 : 13)
                            .background(.white.opacity(0.92), in: Capsule())
                            .overlay(Capsule().strokeBorder(WMColor.purple.base.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                        }
                        .buttonStyle(WMPressStyle())

                        Spacer()

                        NextButton(title: "下一步", compact: compact) {
                            if let next = context.nextWord {
                                router.push(.look(familyID: familyID, wordID: next.id))
                            } else {
                                router.push(.complete(familyID: familyID))
                            }
                        }
                    }
                    .padding(.horizontal, compact ? 16 : 42)
                    .padding(.bottom, compact ? 4 : 20)
                    .frame(maxHeight: .infinity, alignment: .bottom)

                    if showConfetti {
                        ConfettiView().allowsHitTesting(false).zIndex(4)
                    }
                }
                .task(id: "position-\(familyID)-\(wordID)-7") {
                    await state.saveLearningPosition(familyID: familyID, wordID: wordID, stage: 7)
                }
                .onAppear {
                    if !reduceMotion {
                        withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) { bounce = true }
                        withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { hearts = true }
                        withAnimation(.easeIn(duration: 0.12)) { showConfetti = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            withAnimation(.easeOut(duration: 0.3)) { showConfetti = false }
                        }
                    } else {
                        cardIn = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        withAnimation(WMMotion.bounce) { cardIn = true }
                        SpeechPlayer.shared.speakWord(context.word)
                        SoundFX.play(SoundFX.success)
                    }
                }
            }
        } else {
            Text("找不到这个单词")
        }
    }
}
