import SwiftUI

/// 10 · Monster Album：收集到的词族怪物收藏册。
/// 未解锁怪物可点击查看解锁提示并直接去对应主题学习。
struct MonsterAlbumView: View {
    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @State private var selectedCode: String?
    @State private var promptFamilyID: String?
    @State private var featuredIndex = 0

    private var families: [WordFamily] { state.pack.families }

    private func isCollected(_ family: WordFamily) -> Bool {
        state.collectedMonsters.contains(family.monster)
    }

    private var collectedCount: Int {
        families.filter { isCollected($0) }.count
    }

    private var uncollectedFamilies: [WordFamily] {
        families.filter { !isCollected($0) }
    }

    /// 下一个最该收集的怪：优先正在学习的主题，否则按主题顺序取第一个未收集的。
    private var nextTargetFamily: WordFamily? {
        if let pos = state.learningPosition,
           let family = families.first(where: { $0.id == pos.familyID }),
           !isCollected(family) {
            return family
        }
        return uncollectedFamilies.first
    }

    /// 今日朋友轮播池：未收集时轮播“下一个目标”，全部收集后轮播已收集的怪物。
    private var featuredPool: [WordFamily] {
        let uncollected = uncollectedFamilies
        if uncollected.isEmpty { return families }
        guard let target = nextTargetFamily else { return uncollected }
        return [target] + uncollected.filter { $0.id != target.id }
    }

    private var selectedFamily: WordFamily? {
        if let selectedCode,
           let family = families.first(where: { $0.monster == selectedCode }) {
            return family
        }
        let pool = featuredPool
        guard !pool.isEmpty else { return nil }
        return pool[featuredIndex % pool.count]
    }

    private var promptFamily: WordFamily? {
        guard let promptFamilyID else { return nil }
        return families.first { $0.id == promptFamilyID }
    }

    var body: some View {
        let allFamilies = state.pack.families
        let selected = selectedFamily
        let prompt = promptFamily
        let collected = collectedCount
        let total = allFamilies.count

        // 图鉴页用标题下方的收集进度条代替顶部星星，避免星星数量与怪物数量不一致。
        PlayShell(family: nil, starsFilled: 0, starsTotal: 0) { size in
            let w = size.width
            let h = size.height
            let compact = WMLayout.isPhone || h < 500
            ZStack {
                if compact {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 8) {
                            PlayHeading(title: "怪物图鉴", subtitle: "和你的单词朋友们打个招呼吧。",
                                        width: min(w * 0.40, 320), compact: true)
                            Spacer(minLength: 4)
                            collectionBadge(collected: collected, total: total, compact: true)
                                .padding(.trailing, 14)
                        }
                        .padding(.leading, 14)
                        .padding(.top, 2)

                        HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 6) {
                                featuredCard(family: selected, w: w, h: h, compact: true)
                                helloButton(family: selected, compact: true)
                            }
                            .frame(width: min(w * 0.24, 190))

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4), spacing: 4) {
                                ForEach(allFamilies) { family in
                                    monsterCard(family, selected: selected, w: w, h: h, compact: true)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 16) {
                            PlayHeading(title: "怪物图鉴", subtitle: "和你的单词朋友们打个招呼吧。",
                                        width: min(w * 0.36, 420))
                            Spacer()
                            collectionBadge(collected: collected, total: total, compact: false)
                                .padding(.trailing, 44)
                        }
                        .padding(.leading, 40)

                        HStack(alignment: .center, spacing: 30) {
                            featuredCard(family: selected, w: w, h: h)
                                .frame(width: min(w * 0.25, 330))

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 14) {
                                ForEach(allFamilies) { family in
                                    monsterCard(family, selected: selected, w: w, h: h)
                                }
                            }
                            .frame(width: min(w * 0.62, 850))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .padding(.horizontal, 40)
                        .padding(.bottom, 64)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .overlay(alignment: .bottomTrailing) {
                        helloButton(family: selected, compact: false)
                            .padding(.trailing, 44)
                            .padding(.bottom, 16)
                    }
                }

                if let prompt {
                    LockedMonsterPromptView(family: prompt, compact: compact) {
                        withAnimation(.easeOut(duration: 0.18)) {
                            promptFamilyID = nil
                            selectedCode = nil
                        }
                    } onLearn: {
                        SoundFX.play(SoundFX.tap)
                        Haptic.tap()
                        withAnimation(.easeOut(duration: 0.18)) {
                            promptFamilyID = nil
                            selectedCode = nil
                        }
                        SpeechPlayer.shared.stop()
                        router.replaceTop(.family(familyID: prompt.id))
                    }
                    .transition(.opacity)
                    .zIndex(30)
                }
            }
            .task {
                // 自动轮播“下一个最该收集的怪”，用户点选某个怪物后暂停轮播。
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 4_500_000_000)
                    if Task.isCancelled { return }
                    guard selectedCode == nil, promptFamilyID == nil, featuredPool.count > 1 else { continue }
                    withAnimation(.easeInOut(duration: 0.45)) { featuredIndex += 1 }
                }
            }
        }
    }

    // MARK: - Header progress

    private func collectionBadge(collected: Int, total: Int, compact: Bool) -> some View {
        let ratio = total > 0 ? min(1, max(0, Double(collected) / Double(total))) : 0
        return VStack(alignment: .leading, spacing: compact ? 3 : 6) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: compact ? 11 : 16, weight: .bold))
                    .foregroundStyle(WMColor.orange.base)
                Text("已收集 \(collected)/\(total)")
                    .font(WMFont.rounded(compact ? 12 : 18, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
                    .lineLimit(1)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(WMColor.paperMuted)
                    Capsule()
                        .fill(LinearGradient(colors: [WMColor.green.base, WMColor.teal.base],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * max(0.03, ratio)))
                }
            }
            .frame(width: compact ? 118 : 230, height: compact ? 7 : 12)
        }
        .padding(.horizontal, compact ? 10 : 16)
        .padding(.vertical, compact ? 5 : 10)
        .background(WMColor.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(WMColor.orange.base.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
        .shadow(color: .black.opacity(0.06), radius: 5, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("已收集 \(collected) 只，共 \(total) 只小怪物"))
    }

    // MARK: - Featured card

    private func featuredCard(family: WordFamily?, w: CGFloat, h: CGFloat, compact: Bool = false) -> some View {
        let collected = family.map { isCollected($0) } ?? false
        let monsterSize: CGFloat = compact ? min(w * 0.13, 96) : min(w * 0.17, 200)
        return Button {
            guard let family else { return }
            if collected {
                SoundFX.play(SoundFX.pop)
                Haptic.tap()
                selectedCode = family.monster
                SpeechPlayer.shared.speakUI("album_hello", fallback: "你好！我是\(family.monsterName)。我最喜欢\(family.tag)主题啦！")
            } else {
                openPrompt(for: family)
            }
        } label: {
            DashedCard(padding: compact ? 10 : 20, dashColor: WMColor.orange.base.opacity(0.4)) {
                VStack(spacing: compact ? 2 : 6) {
                    HStack {
                        Text(collected ? "今日朋友" : "下一个新朋友")
                            .font(WMFont.rounded(compact ? 14 : 21, weight: .heavy))
                            .foregroundStyle(collected ? WMColor.orange.base : WMColor.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 2)
                        Image(systemName: collected ? "heart.fill" : "sparkles")
                            .font(.system(size: compact ? 12 : 17, weight: .bold))
                            .foregroundStyle(collected ? WMColor.pink.base : WMColor.orange.base)
                    }
                    Spacer(minLength: 0)
                    if let family {
                        MonsterAvatar(code: family.monsterImage, isLocked: !collected)
                            .frame(width: monsterSize, height: monsterSize)
                            .floating(amplitude: 5, duration: 2.1)
                        Text(collected ? family.monsterName : family.tag)
                            .font(WMFont.rounded(compact ? 20 : 32, weight: .heavy))
                            .foregroundStyle(WMColor.orange.base)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(collected ? "喜欢“\(family.tag)”主题" : "完成「\(family.tag)」主题就能收集它！")
                            .font(WMFont.rounded(compact ? 11 : 17, weight: .bold))
                            .foregroundStyle(WMColor.inkSecondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(compact ? 2 : nil)
                            .minimumScaleFactor(0.75)
                        if !collected {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.right.circle.fill")
                                Text("点这里去学习")
                            }
                            .font(WMFont.rounded(compact ? 11 : 15, weight: .heavy))
                            .foregroundStyle(WMColor.green.base)
                            .padding(.horizontal, compact ? 10 : 14)
                            .padding(.vertical, compact ? 4 : 7)
                            .background(WMColor.green.base.opacity(0.14), in: Capsule())
                            .padding(.top, compact ? 2 : 4)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: compact ? min(w * 0.19, 150) : min(w * 0.22, 290),
                       height: compact ? min(h * 0.44, 150) : min(h * 0.57, 430))
            }
        }
        .buttonStyle(WMPressStyle())
        .frame(height: compact ? min(h * 0.47, 166) : min(h * 0.64, 490))
        .accessibilityLabel(Text(family.map { collected ? "\($0.monsterName)，已收集" : "下一个目标，\($0.tag)主题" } ?? "怪物图鉴"))
    }

    // MARK: - Monster grid card

    private func monsterCard(_ family: WordFamily, selected: WordFamily?, w: CGFloat, h: CGFloat, compact: Bool = false) -> some View {
        let collected = isCollected(family)
        let isSelected = selected?.id == family.id
        let monsterSize: CGFloat = compact ? min(w * 0.04, 28) : min(w * 0.068, 78)
        return Button {
            if collected {
                SoundFX.play(SoundFX.pop)
                Haptic.tap()
                withAnimation(WMMotion.pop) {
                    selectedCode = family.monster
                    featuredIndex = 0
                }
                SpeechPlayer.shared.speakUI("album_hello", fallback: "你好，我是\(family.monsterName)！")
            } else {
                openPrompt(for: family)
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: compact ? 14 : 26, style: .continuous)
                    .fill(collected ? WMColor.creamCard : WMColor.paper.opacity(0.58))
                RoundedRectangle(cornerRadius: compact ? 12 : 22, style: .continuous)
                    .strokeBorder(isSelected ? WMColor.orange.base : (collected ? WMColor.yellow.base : WMColor.outline.opacity(0.6)),
                                  style: StrokeStyle(lineWidth: isSelected ? 3 : 2, dash: collected ? [] : [7, 6]))
                    .padding(compact ? 3 : 6)
                VStack(spacing: compact ? 0 : 2) {
                    MonsterAvatar(code: family.monsterImage, isLocked: !collected)
                        .frame(width: monsterSize, height: monsterSize)
                        .floating(amplitude: collected ? 2.4 : 0, duration: 2.2)
                    if collected {
                        Text(family.monsterName)
                            .font(WMFont.rounded(compact ? 10 : 18, weight: .heavy))
                            .foregroundStyle(WMColor.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Text(family.tag)
                            .font(WMFont.rounded(compact ? 8 : 12, weight: .bold))
                            .foregroundStyle(WMColor.orange.base)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    } else {
                        // 只保留锁图标 + 主题名，不再重复写“未解锁”。
                        Text(family.tag)
                            .font(WMFont.rounded(compact ? 9 : 16, weight: .heavy))
                            .foregroundStyle(WMColor.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                }
                .padding(.horizontal, 4)
                if !collected {
                    Image(systemName: "lock.fill")
                        .font(.system(size: compact ? 8 : 15, weight: .bold))
                        .foregroundStyle(WMColor.inkSecondary)
                        .padding(compact ? 3 : 7)
                        .background(.white.opacity(0.88), in: Circle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(compact ? 2 : 8)
                } else if isSelected {
                    Image(systemName: "heart.fill")
                        .font(.system(size: compact ? 8 : 14, weight: .bold))
                        .foregroundStyle(WMColor.pink.base)
                        .padding(compact ? 3 : 6)
                        .background(.white.opacity(0.9), in: Circle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(compact ? 2 : 8)
                }
            }
            .frame(height: compact ? 52 : min(h * 0.16, 140))
            .shadow(color: .black.opacity(collected ? 0.13 : 0.06), radius: 6, y: 4)
            .scaleEffect(isSelected && collected ? 1.03 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(collected ? "\(family.monsterName)，\(family.tag)，已收集" : "\(family.tag)主题，尚未解锁，点按查看解锁方法"))
    }

    // MARK: - Greeting button

    private func helloButton(family: WordFamily?, compact: Bool) -> some View {
        let collected = family.map { isCollected($0) } ?? false
        return Button {
            SoundFX.play(SoundFX.pop)
            Haptic.tap()
            if let family {
                if collected {
                    SpeechPlayer.shared.speakUI("album_hello", fallback: "你好！我是\(family.monsterName)。我最喜欢\(family.tag)主题啦！")
                } else {
                    SpeechPlayer.shared.speakUI("album_locked", fallback: "完成\(family.tag)主题，就能收集这只小怪物哦。")
                }
            }
        } label: {
            HStack(spacing: compact ? 6 : 8) {
                Image(systemName: "speaker.wave.2.fill")
                Text("打个招呼")
            }
            .font(WMFont.rounded(compact ? 16 : 22, weight: .heavy))
            .foregroundStyle(WMColor.purple.base)
            .padding(.horizontal, compact ? 16 : 28)
            .padding(.vertical, compact ? 8 : 14)
            .background(.white.opacity(0.94), in: Capsule())
            .overlay(Capsule().strokeBorder(WMColor.purple.base.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text("听怪物打招呼"))
    }

    private func openPrompt(for family: WordFamily) {
        SoundFX.play(SoundFX.pop)
        Haptic.tap()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
            selectedCode = family.monster
            featuredIndex = 0
            promptFamilyID = family.id
        }
        SpeechPlayer.shared.speakUI("album_locked", fallback: "完成\(family.tag)主题，就能收集这只小怪物哦。")
    }
}

// MARK: - Locked prompt

/// 点击未解锁怪物后的提示卡：说明解锁条件，并提供“去学习”入口。
private struct LockedMonsterPromptView: View {
    let family: WordFamily
    var compact = false
    let onClose: () -> Void
    let onLearn: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.38)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { } // 遮罩不响应点击，防止误触关闭
            VStack(spacing: compact ? 8 : 14) {
                MonsterAvatar(code: family.monsterImage, isLocked: true)
                    .frame(width: compact ? 66 : 118, height: compact ? 66 : 118)
                Text("还没解锁哦")
                    .font(WMFont.rounded(compact ? 23 : 31, weight: .heavy))
                    .foregroundStyle(WMColor.orange.base)
                Text("完成「\(family.tag)」主题，就能收集这只小怪物哦！")
                    .font(WMFont.rounded(compact ? 15 : 20, weight: .semibold))
                    .foregroundStyle(WMColor.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .padding(.horizontal, compact ? 4 : 10)
                HStack(spacing: compact ? 10 : 16) {
                    KidButton(title: "再逛逛", icon: "arrow.left",
                              palette: WMPalette(base: WMColor.paperMuted, shade: WMColor.outline.opacity(0.7), onBase: WMColor.inkSecondary),
                              width: compact ? 130 : 180, height: compact ? 44 : 58,
                              action: onClose)
                    KidButton(title: "去学习", icon: "book.fill", palette: WMColor.green,
                              width: compact ? 140 : 190, height: compact ? 44 : 58,
                              action: onLearn)
                }
                .padding(.top, compact ? 2 : 6)
            }
            .padding(compact ? 16 : 30)
            .frame(maxWidth: compact ? 440 : 500)
            .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous)
                .strokeBorder(WMColor.orange.base.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                .padding(5))
            .shadow(color: .black.opacity(0.24), radius: 18, y: 9)
        }
        .accessibilityElement(children: .contain)
    }
}
