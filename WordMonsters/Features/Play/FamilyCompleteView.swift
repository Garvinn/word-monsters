import SwiftUI

/// 08 · Family Complete：通关一个词族，收集小怪物。
struct FamilyCompleteView: View {
    let familyID: String

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showConfetti = false
    @State private var appeared = false
    @State private var collected = false
    @State private var collecting = false

    private var family: WordFamily? { state.pack.family(id: familyID) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let compact = WMLayout.isPhone || h < 500
            ZStack {
                SceneBackground().ignoresSafeArea()

                if let family {
                    // 顶部标题
                    VStack(spacing: compact ? 0 : 6) {
                        ZStack {
                            ForEach(0..<3, id: \.self) { i in
                                Image(systemName: "star.fill")
                                    .font(.system(size: compact ? 26 : 54))
                                    .foregroundStyle(WMColor.gold)
                                    .shadow(color: WMColor.orange.base.opacity(0.4), radius: 4, y: 3)
                                    .scaleEffect(appeared ? 1 : 0.3)
                                    .rotationEffect(.degrees(appeared ? 0 : -30))
                                    .animation(reduceMotion ? nil : Animation.spring(response: 0.5, dampingFraction: 0.55).delay(Double(i) * 0.12), value: appeared)
                            }
                        }
                        .offset(y: compact ? -6 : -4)
                        OutlinedText(text: "太棒了，完成啦！",
                                     font: WMFont.rounded(compact ? 28 : 50, weight: .heavy),
                                     color: WMColor.orange.base, width: compact ? 2.5 : 4)
                    }
                    .position(x: w * 0.5, y: h * (compact ? 0.13 : 0.13))

                    // 白色大卡片
                    DashedCard(padding: compact ? 10 : 26, dashColor: WMColor.orange.base.opacity(0.5)) {
                        VStack(spacing: compact ? 4 : 14) {
                            Text("\(family.tag)主题完成！")
                                .font(WMFont.rounded(compact ? 18 : 24, weight: .heavy))
                                .foregroundStyle(WMColor.ink)

                            Text("你学会了 \(family.words.count) 个单词！")
                                .font(WMFont.rounded(compact ? 14 : 18, weight: .bold))
                                .foregroundStyle(WMColor.inkSecondary)

                            HStack(alignment: .center, spacing: compact ? 8 : 18) {
                                MonsterAvatar(code: family.monsterImage)
                                    .frame(width: compact ? min(w * 0.14, 110) : min(w * 0.23, 250),
                                           height: compact ? min(w * 0.14, 110) : min(w * 0.23, 250))
                                    .scaleEffect(appeared ? 1 : 0.75)
                                    .floating(amplitude: 4, duration: 2.0)

                                HStack(spacing: compact ? 6 : 12) {
                                    ForEach(Array(family.words.prefix(3))) { word in
                                        VStack(spacing: compact ? 2 : 6) {
                                            WordPhotoCard(word: word,
                                                          width: compact ? min(w * 0.12, 86) : min(w * 0.14, 150),
                                                          height: compact ? min(w * 0.12, 86) : min(w * 0.14, 150))
                                            Text(word.spelling)
                                                .font(WMFont.rounded(compact ? 14 : 22, weight: .heavy))
                                                .foregroundStyle(WMColor.orange.base)
                                                .minimumScaleFactor(0.6)
                                                .lineLimit(1)
                                                .frame(maxWidth: compact ? min(w * 0.12, 86) : min(w * 0.14, 150))
                                        }
                                    }
                                    if family.words.count > 3 {
                                        Text("+\(family.words.count - 3)")
                                            .font(WMFont.rounded(compact ? 18 : 26, weight: .heavy))
                                            .foregroundStyle(WMColor.orange.base)
                                            .frame(width: compact ? 44 : 72, height: compact ? 44 : 72)
                                            .background(WMColor.creamCard, in: Circle())
                                            .overlay(Circle().strokeBorder(WMColor.orange.base.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                                    }
                                }
                            }

                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundStyle(WMColor.green.base)
                                Text("\(family.monsterName) 会住进你的图鉴里！")
                                    .font(WMFont.rounded(compact ? 13 : 18, weight: .bold))
                                    .foregroundStyle(WMColor.inkSecondary)
                            }

                            KidButton(title: collected ? "已收集" : (collecting ? "保存中…" : "收集"),
                                      icon: collected ? "checkmark" : "gift.fill",
                                      palette: WMColor.green,
                                      width: compact ? 200 : 320,
                                      height: compact ? 48 : 68, dashed: true) {
                                collect(family)
                            }
                            .disabled(collected || collecting)
                            .padding(.top, compact ? 0 : 2)
                        }
                        .padding(.horizontal, compact ? 10 : 20)
                    }
                    .frame(width: min(w * (compact ? 0.66 : 0.68), compact ? 560 : 900))
                    .scaleEffect(appeared ? 1 : 0.85)
                    .opacity(appeared ? 1 : 0)
                    .position(x: w * 0.5, y: h * (compact ? 0.59 : 0.54))
                } else {
                    Text("找不到这个主题")
                }

                if showConfetti {
                    ConfettiView().allowsHitTesting(false)
                }
            }
            .onAppear {
                withAnimation(WMMotion.bounce) { appeared = true }
                if !reduceMotion {
                    withAnimation(.easeIn(duration: 0.15)) { showConfetti = true }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    SoundFX.play(SoundFX.success)
                    Haptic.success()
                    SpeechPlayer.shared.speakUI("great_job", fallback: "你完成啦！真棒！", delay: 0.7)
                }
            }
        }
    }

    private func collect(_ family: WordFamily) {
        guard !collected, !collecting else { return }
        collecting = true
        Task {
            let ok = await state.completeFamily(family)
            collecting = false
            guard ok else { return }
            collected = true
            SoundFX.play(SoundFX.magic)
            Haptic.success()
            withAnimation(.easeIn(duration: 0.12)) { showConfetti = true }
            SpeechPlayer.shared.speakUI("collect_done", fallback: "太棒了！新朋友收集成功！", delay: 0.45)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                router.openHome()
            }
        }
    }
}
