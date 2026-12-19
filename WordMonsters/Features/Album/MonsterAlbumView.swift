import SwiftUI

/// 10 · Monster Album：收集到的词族怪物收藏册。
struct MonsterAlbumView: View {
    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @State private var selectedCode: String?
    @State private var lockedShake: String?

    private var selectedFamily: WordFamily? {
        let collected = state.pack.families.first(where: { state.collectedMonsters.contains($0.monster) })
        let code = selectedCode ?? collected?.monster ?? state.pack.families.first?.monster
        return state.pack.families.first { $0.monster == code }
    }

    var body: some View {
        PlayShell(family: nil, starsFilled: state.collectedMonsters.count, starsTotal: state.pack.families.count) { size in
            let w = size.width
            let h = size.height
            let compact = WMLayout.isPhone || h < 480
            ZStack {
                if compact {
                    VStack(alignment: .leading, spacing: 4) {
                        PlayHeading(title: "怪物图鉴", subtitle: "和你的单词朋友们打个招呼吧。",
                                    width: min(w * 0.38, 320), compact: true)
                            .padding(.leading, 14)
                            .padding(.top, 2)

                        HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 6) {
                                featuredCard(w: w, h: h, compact: true)
                                Button {
                                    SoundFX.play(SoundFX.pop)
                                    Haptic.tap()
                                    if let selectedFamily {
                                        SpeechPlayer.shared.speakUI("album_hello", fallback: "你好！我是\(selectedFamily.monsterName)。我最喜欢\(selectedFamily.tag)主题啦！")
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "mic.fill")
                                        Text("打个招呼")
                                    }
                                    .font(WMFont.rounded(16, weight: .heavy))
                                    .foregroundStyle(WMColor.purple.base)
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(.white.opacity(0.94), in: Capsule())
                                    .overlay(Capsule().strokeBorder(WMColor.purple.base.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                                }
                                .buttonStyle(WMPressStyle())
                                .accessibilityLabel(Text("听怪物自我介绍"))
                            }
                            .frame(width: min(w * 0.24, 190))

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4), spacing: 4) {
                                ForEach(state.pack.families) { family in
                                    monsterCard(family, w: w, h: h, compact: true)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        PlayHeading(title: "怪物图鉴", subtitle: "和你的单词朋友们打个招呼吧。",
                                    width: min(w * 0.36, 400))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 40)
                    .padding(.top, 8)

                    HStack(alignment: .center, spacing: 28) {
                        // 左：今日朋友大卡片
                        featuredCard(w: w, h: h)

                        // 右：16 个怪物格子
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                            ForEach(state.pack.families) { family in
                                monsterCard(family, w: w, h: h)
                            }
                        }
                        .frame(width: min(w * 0.42, 500))
                    }
                    .padding(.horizontal, 44)
                    .padding(.top, 6)

                    HStack {
                        Spacer()
                        Button {
                            SoundFX.play(SoundFX.pop)
                            Haptic.tap()
                            if let selectedFamily {
                                SpeechPlayer.shared.speakUI("album_hello", fallback: "你好！我是\(selectedFamily.monsterName)。我最喜欢\(selectedFamily.tag)主题啦！")
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "mic.fill")
                                Text("打个招呼")
                            }
                            .font(WMFont.rounded(22, weight: .heavy))
                            .foregroundStyle(WMColor.purple.base)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(.white.opacity(0.94), in: Capsule())
                            .overlay(Capsule().strokeBorder(WMColor.purple.base.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                            .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
                        }
                        .buttonStyle(WMPressStyle())
                        .accessibilityLabel(Text("听怪物自我介绍"))
                    }
                    .padding(.horizontal, 44)
                    .padding(.bottom, 18)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
    }

    private func featuredCard(w: CGFloat, h: CGFloat, compact: Bool = false) -> some View {
        let family = selectedFamily
        let collected = family.map { state.collectedMonsters.contains($0.monster) } ?? false
        return DashedCard(padding: compact ? 10 : 20, dashColor: WMColor.orange.base.opacity(0.4)) {
            VStack(spacing: 2) {
                HStack {
                    Text("今日朋友")
                        .font(WMFont.rounded(compact ? 14 : 20, weight: .heavy))
                        .foregroundStyle(WMColor.inkSecondary)
                    Spacer()
                    Image(systemName: collected ? "heart.fill" : "lock.fill")
                        .font(.system(size: compact ? 12 : 16))
                        .foregroundStyle(collected ? WMColor.pink.base : WMColor.inkTertiary)
                }
                Spacer(minLength: 0)
                if let family {
                    MonsterAvatar(code: family.monsterImage, isLocked: !collected)
                        .frame(width: compact ? min(w * 0.13, 96) : min(w * 0.22, 240),
                               height: compact ? min(w * 0.13, 96) : min(w * 0.22, 240))
                        .floating(amplitude: 5, duration: 2.1)
                    Text(collected ? family.monsterName : "新朋友")
                        .font(WMFont.rounded(compact ? 20 : 30, weight: .heavy))
                        .foregroundStyle(WMColor.orange.base)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(collected ? "喜欢“\(family.tag)”主题" : "完成“\(family.tag)”主题就能收集它！")
                        .font(WMFont.rounded(compact ? 11 : 17, weight: .bold))
                        .foregroundStyle(WMColor.inkSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(compact ? 2 : nil)
                        .minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
            }
            .frame(width: compact ? min(w * 0.19, 150) : min(w * 0.31, 360),
                   height: compact ? 150 : min(h * 0.56, 410))
        }
        .frame(width: compact ? min(w * 0.22, 172) : min(w * 0.35, 400),
               height: compact ? 172 : min(h * 0.62, 450))
    }

    private func monsterCard(_ family: WordFamily, w: CGFloat, h: CGFloat, compact: Bool = false) -> some View {
        let collected = state.collectedMonsters.contains(family.monster)
        let isSelected = collected && selectedFamily?.id == family.id
        return Button {
            if collected {
                SoundFX.play(SoundFX.pop)
                Haptic.tap()
                withAnimation(WMMotion.pop) { selectedCode = family.monster }
                SpeechPlayer.shared.speakUI("album_hello", fallback: "你好，我是\(family.monsterName)！")
            } else {
                SoundFX.play(SoundFX.wrong)
                Haptic.warning()
                lockedShake = family.monster
                SpeechPlayer.shared.speakUI("album_locked", fallback: "完成\(family.tag)主题就能收集我啦。")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    if lockedShake == family.monster { lockedShake = nil }
                }
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(collected ? WMColor.creamCard : WMColor.paper.opacity(0.65))
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isSelected ? WMColor.orange.base : (collected ? WMColor.yellow.base : WMColor.outline.opacity(0.65)),
                                  style: StrokeStyle(lineWidth: isSelected ? 3 : 2, dash: collected ? [] : [7, 6]))
                    .padding(6)
                VStack(spacing: 0) {
                    MonsterAvatar(code: family.monsterImage, isLocked: !collected)
                        .frame(width: compact ? min(w * 0.04, 28) : min(w * 0.064, 66),
                               height: compact ? min(w * 0.04, 28) : min(w * 0.064, 66))
                    Text(collected ? family.monsterName : "未解锁")
                        .font(WMFont.rounded(compact ? 9 : 15, weight: .heavy))
                        .foregroundStyle(collected ? WMColor.ink : WMColor.inkTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(family.tag)
                        .font(WMFont.rounded(compact ? 7.5 : 11, weight: .bold))
                        .foregroundStyle(collected ? WMColor.orange.base : WMColor.inkTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                if !collected {
                    Image(systemName: "lock.fill")
                        .font(.system(size: compact ? 8 : 18, weight: .bold))
                        .foregroundStyle(WMColor.inkTertiary)
                        .padding(compact ? 3 : 8)
                        .background(.white.opacity(0.85), in: Circle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(compact ? 2 : 8)
                }
            }
            .frame(height: compact ? 52 : min(h * 0.145, 124))
            .shadow(color: .black.opacity(0.1), radius: 6, y: 4)
            .modifier(WobbleModifier(active: lockedShake == family.monster))
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(collected ? "\(family.monsterName)，\(family.tag)" : "尚未解锁的\(family.tag)怪物"))
    }
}
