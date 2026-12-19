import SwiftUI
import AudioToolbox

/// 03 · Look and Listen：看图片、听发音、跟读。
struct LookAndListenView: View {
    let familyID: String
    let wordID: String

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @State private var pulse = false
    @State private var cardTilt = -3.0

    private var context: PlayWordContext? {
        PlayWordContext(state: state, familyID: familyID, wordID: wordID)
    }

    var body: some View {
        if let context {
            PlayShell(family: context.family, starsFilled: context.starsFilled, starsTotal: context.starsTotal, showPause: true) { size in
                let w = size.width
                let h = size.height
                let compact = WMLayout.isPhone || h < 480
                ZStack {
                    HStack(alignment: .center, spacing: compact ? 12 : 24) {
                        // 左侧：标题 + 舞台 + 播放控制
                        VStack(alignment: .leading, spacing: compact ? 11 : 14) {
                            PlayHeading(title: "听一听", subtitle: "点蓝色小喇叭可以多听几遍。",
                                        width: min(w * (compact ? 0.44 : 0.52), compact ? 375 : 560),
                                        compact: compact)
                            TheaterStage(width: compact ? min(350, w * 0.385) : min(510, w * 0.46),
                                         height: compact ? min(h * 0.40, 142) : min(430, h * 0.56)) {
                                WordVisual(word: context.word, size: compact ? min(104, h * 0.27) : min(210, h * 0.29))
                                    .floating(amplitude: 5, duration: 2.2)
                            }
                            .shadow(color: .black.opacity(0.10), radius: 12, y: 8)

                            HStack(spacing: compact ? 12 : 22) {
                                audioControl(icon: "tortoise.fill", palette: WMColor.green, label: "听慢一点", compact: compact) {
                                    SpeechPlayer.shared.speakWord(context.word, slow: true)
                                }
                                audioControl(icon: "speaker.wave.2.fill", palette: WMColor.blue, label: "听读音", compact: compact) {
                                    SpeechPlayer.shared.speakWord(context.word)
                                }
                                audioControl(icon: "hare.fill", palette: WMColor.pink, label: "再听一遍", compact: compact) {
                                    SpeechPlayer.shared.speakWord(context.word)
                                }
                            }
                            .padding(.leading, compact ? 2 : 10)
                        }
                        .frame(width: min(w * (compact ? 0.44 : 0.52), compact ? 380 : 560), alignment: .leading)

                        Spacer(minLength: 0)

                        // 右侧：大单词 + 照片卡 + 怪物
                        ZStack {
                            RoundedRectangle(cornerRadius: compact ? 26 : 40, style: .continuous)
                                .fill(WMColor.paper.opacity(0.94))
                                .frame(width: compact ? min(w * 0.34, 290) : min(w * 0.36, 420),
                                       height: compact ? min(h * 0.76, 250) : min(h * 0.5, 360))
                                .overlay {
                                    RoundedRectangle(cornerRadius: compact ? 22 : 36, style: .continuous)
                                        .strokeBorder(.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
                                        .padding(compact ? 5 : 8)
                                }

                            WordPhotoCard(word: context.word,
                                          width: compact ? min(w * 0.15, 118) : min(w * 0.2, 210),
                                          height: compact ? min(w * 0.15, 118) : min(w * 0.2, 210))
                                .rotationEffect(.degrees(cardTilt))
                                .offset(x: compact ? -min(w * 0.095, 78) : -min(w * 0.11, 120),
                                        y: compact ? min(h * 0.16, 52) : min(h * 0.16, 120))

                            VStack(spacing: 2) {
                                Text(context.word.spelling)
                                    .font(WMFont.rounded(compact ? 50 : 82, weight: .heavy))
                                    .foregroundStyle(WMColor.orange.base)
                                    .minimumScaleFactor(0.55)
                                    .lineLimit(1)
                                    .shadow(color: WMColor.orange.shade.opacity(0.35), radius: 0, x: 0, y: 5)
                                Text(context.word.meaning)
                                    .font(WMFont.rounded(compact ? 15 : 22, weight: .bold))
                                    .foregroundStyle(WMColor.inkSecondary)
                            }
                            .offset(y: compact ? -min(h * 0.16, 48) : -min(h * 0.14, 110))

                            MonsterAvatar(code: context.family.monsterImage)
                                .frame(width: compact ? min(w * 0.14, 110) : min(w * 0.2, 230),
                                       height: compact ? min(w * 0.14, 110) : min(w * 0.2, 230))
                                .offset(x: compact ? min(w * 0.10, 76) : min(w * 0.13, 140),
                                        y: compact ? min(h * 0.20, 68) : min(h * 0.24, 180))
                                .floating(amplitude: 5, duration: 1.9)
                        }
                        .frame(width: min(w * (compact ? 0.36 : 0.42), compact ? 320 : 480),
                               height: min(h * (compact ? 0.76 : 0.62), compact ? 260 : 460))
                    }
                    .padding(.horizontal, compact ? 16 : 36)
                    .padding(.top, compact ? 0 : 8)
                    .padding(.bottom, compact ? 58 : 0)

                    HStack {
                        Spacer()
                        NextButton(title: "下一步", compact: compact) {
                            router.push(.spell(familyID: familyID, wordID: wordID, round: 1))
                        }
                    }
                    .padding(.horizontal, compact ? 16 : 38)
                    .padding(.bottom, compact ? 4 : 4)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        SpeechPlayer.shared.speakWord(context.word)
                        SoundFX.play(SoundFX.pop)
                        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
                    }
                }
                .task(id: "position-\(familyID)-\(wordID)") {
                    await state.saveLearningPosition(familyID: familyID, wordID: wordID, stage: 1)
                }
            }
        } else {
            Text("找不到这个单词")
        }
    }

    private func audioControl(icon: String, palette: WMPalette, label: String, compact: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.tap()
            SoundFX.play(SoundFX.pop)
            action()
        } label: {
            ZStack {
                Circle().fill(palette.shade).offset(y: 5)
                Circle().fill(palette.base)
                Image(systemName: icon)
                    .font(.system(size: compact ? 19 : 24, weight: .bold))
                    .foregroundStyle(palette.onBase)
            }
            .frame(width: compact ? 48 : 62, height: compact ? 48 : 62)
            .scaleEffect(pulse ? 1.04 : 1)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(label))
    }
}
