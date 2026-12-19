import SwiftUI
import AVFoundation

struct HomeMapView: View {
    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @State private var showBreak = false
    @State private var lockedShakeID: String?
    @State private var stationPage: Int? = 0
    @State private var swipeHintVisible = true

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let compact = WMLayout.isPhone
            ZStack {
                SceneBackground().ignoresSafeArea()

                // 草地装饰（弱化，避免分散孩子注意力）
                MeadowFlower(color: WMColor.blossomPink, scale: 0.85).opacity(0.55).position(x: w * 0.16, y: h * 0.92)
                MeadowFlower(color: WMColor.blossomYellow, scale: 0.8).opacity(0.55).position(x: w * 0.73, y: h * 0.92)
                Image(systemName: "tree.fill")
                    .font(.system(size: 78))
                    .foregroundStyle(WMColor.leafGreen)
                    .position(x: w * 0.04, y: h * 0.74)
                Image(systemName: "tree.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(WMColor.leafGreen.opacity(0.9))
                    .position(x: w * 0.3, y: h * 0.7)

                VStack(spacing: 0) {
                    topBar
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                stationArea(w: w, h: h)
                    .frame(width: w, height: h * (compact ? 0.44 : 0.58))
                    .position(x: w * 0.5, y: h * (compact ? 0.45 : 0.47))

                bottomCards
                    .padding(.horizontal, compact ? 14 : 28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, compact ? 6 : 22)

                if showBreak {
                    BreakTimeView {
                        withAnimation(.easeOut(duration: 0.25)) { showBreak = false }
                    }
                    .transition(.opacity)
                    .zIndex(5)
                }
            }
        }
    }

    private var topBar: some View {
        let compact = WMLayout.isPhone
        return HStack(alignment: .center, spacing: compact ? 10 : 16) {
            BrandLogo(size: compact ? 28 : 42)
            Spacer()
            if let child = state.child {
                HStack(spacing: compact ? 5 : 8) {
                    MonsterAvatar(code: child.avatar)
                        .frame(width: compact ? 28 : 36, height: compact ? 28 : 36)
                    Text(child.displayName)
                        .font(WMFont.rounded(compact ? 14 : 18, weight: .bold))
                        .foregroundStyle(WMColor.ink)
                        .lineLimit(1)
                }
                .padding(.horizontal, compact ? 9 : 12)
                .padding(.vertical, compact ? 4 : 6)
                .background(WMColor.paper.opacity(0.88), in: Capsule())
                .overlay(Capsule().strokeBorder(WMColor.outline.opacity(0.45), lineWidth: 1.5))
                .onTapGesture { router.push(.profile) }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(Text("孩子档案"))
            }
            SceneRoundButton(icon: "lock.fill", diameter: compact ? 42 : 56, accessibility: "家长中心") {
                SoundFX.play(SoundFX.tap)
                router.requestGate(then: .parent)
            }
        }
        .padding(.horizontal, compact ? 14 : 30)
        .padding(.top, compact ? 6 : 18)
    }

    private func stationArea(w: CGFloat, h: CGFloat) -> some View {
        let families = state.pack.families
        let compact = WMLayout.isPhone
        let pageSize = compact ? 3 : 8
        let pageWidth = compact ? max(240, w - 76) : max(600, w - 136)
        let contentHeight: CGFloat = compact ? min(h * 0.35, 142) : min(h * 0.47, 480)
        let pages: [[WordFamily]] = stride(from: 0, to: families.count, by: pageSize).map {
            Array(families[$0..<min($0 + pageSize, families.count)])
        }
        let current = stationPage ?? 0
        let cols = Array(repeating: GridItem(.flexible(), spacing: compact ? 0 : 6, alignment: .center), count: 4)
        return VStack(spacing: compact ? 2 : 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .center, spacing: compact ? 20 : 34) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { pageIndex, list in
                        Group {
                            if compact {
                                HStack(alignment: .center, spacing: 0) {
                                    ForEach(list) { family in
                                        stationItem(family, compact: true, large: false)
                                            .frame(width: pageWidth / 3)
                                    }
                                }
                            } else {
                                LazyVGrid(columns: cols, spacing: 8) {
                                    ForEach(list) { family in
                                        stationItem(family, compact: false, large: true)
                                            .frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                        .frame(width: pageWidth, height: contentHeight, alignment: .center)
                        .id(pageIndex)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, compact ? 22 : 40, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $stationPage)
            .frame(height: contentHeight)

            if pages.count > 1 {
                ZStack {
                    HStack(spacing: compact ? 8 : 10) {
                        if !compact {
                            pageArrow(direction: -1, disabled: current <= 0, count: pages.count)
                        }
                        HStack(spacing: compact ? 6 : 8) {
                            ForEach(0..<pages.count, id: \.self) { index in
                                Button {
                                    SoundFX.play(SoundFX.tap)
                                    withAnimation(.easeInOut(duration: 0.28)) {
                                        stationPage = index
                                    }
                                } label: {
                                    Capsule()
                                        .fill(index == current ? WMColor.orange.base : WMColor.paper.opacity(0.75))
                                        .frame(width: index == current ? (compact ? 20 : 26) : (compact ? 8 : 10),
                                               height: compact ? 8 : 10)
                                        .overlay(Capsule().strokeBorder(WMColor.orange.base.opacity(0.45), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("第 \(index + 1) 页主题"))
                            }
                        }
                        if !compact {
                            pageArrow(direction: 1, disabled: current >= pages.count - 1, count: pages.count)
                        }
                    }
                    if compact {
                        HStack {
                            Spacer()
                            if current == 0 && swipeHintVisible {
                                HStack(spacing: 4) {
                                    Text("滑动查看更多")
                                        .font(WMFont.rounded(12, weight: .heavy))
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 11, weight: .heavy))
                                }
                                .foregroundStyle(WMColor.orange.base)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(WMColor.paper.opacity(0.88), in: Capsule())
                                .overlay(Capsule().strokeBorder(WMColor.orange.base.opacity(0.35), lineWidth: 1))
                                .transition(.opacity)
                            }
                        }
                        .padding(.trailing, 10)
                    }
                }
                .frame(height: compact ? 20 : 30)
                .onChange(of: stationPage) { _, newValue in
                    if (newValue ?? 0) > 0 {
                        withAnimation(.easeOut(duration: 0.2)) { swipeHintVisible = false }
                    }
                }
            }
        }
    }

    private func stationItem(_ family: WordFamily, compact: Bool, large: Bool) -> some View {
        HomeStationView(
            family: family,
            index: state.pack.families.firstIndex(where: { $0.id == family.id }) ?? 0,
            isUnlocked: state.isFamilyUnlocked(family),
            isCompleted: state.isFamilyCompleted(family),
            isShaking: lockedShakeID == family.id,
            compact: compact,
            large: large
        ) {
            select(family)
        }
    }

    private func pageArrow(direction: Int, disabled: Bool, count: Int) -> some View {
        Button {
            guard !disabled else { return }
            SoundFX.play(SoundFX.tap)
            let next = min(count - 1, max(0, (stationPage ?? 0) + direction))
            withAnimation(.easeInOut(duration: 0.28)) { stationPage = next }
        } label: {
            Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(disabled ? WMColor.inkTertiary.opacity(0.5) : WMColor.orange.base)
                .frame(width: 28, height: 28)
                .background(WMColor.paper.opacity(disabled ? 0.55 : 0.92), in: Circle())
                .overlay(Circle().strokeBorder(WMColor.orange.base.opacity(disabled ? 0.15 : 0.4), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(Text(direction < 0 ? "上一页主题" : "下一页主题"))
    }

    private var bottomCards: some View {
        let compact = WMLayout.isPhone
        return HStack(alignment: .bottom, spacing: compact ? 8 : 22) {
            // Review
            Button {
                SoundFX.play(SoundFX.tap)
                Haptic.tap()
                router.push(.review)
            } label: {
                HStack(spacing: compact ? 6 : 12) {
                    MonsterAvatar(code: "purple")
                        .frame(width: compact ? 50 : 82, height: compact ? 50 : 82)
                        .floating(amplitude: 4, duration: 2.0)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("复习")
                            .font(WMFont.rounded(compact ? 18 : 24, weight: .heavy))
                            .foregroundStyle(WMColor.purple.base)
                        Text(state.dueReviewWords.isEmpty ? "练习单词" : "\(state.dueReviewWords.count) 个待复习")
                            .font(WMFont.rounded(compact ? 11 : 14, weight: .semibold))
                            .foregroundStyle(WMColor.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: compact ? 22 : 34))
                        .foregroundStyle(WMColor.purple.base)
                }
                .padding(.horizontal, compact ? 10 : 16)
                .frame(width: compact ? 230 : 300, height: compact ? 72 : 104)
                .background(WMColor.paper.opacity(0.95), in: RoundedRectangle(cornerRadius: compact ? 20 : 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: compact ? 20 : 26, style: .continuous).strokeBorder(.white, lineWidth: compact ? 2 : 3))
                .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
            }
            .buttonStyle(WMPressStyle())

            Spacer(minLength: 0)

            // My monsters shelf
            Button {
                SoundFX.play(SoundFX.tap)
                Haptic.tap()
                router.push(.album)
            } label: {
                VStack(alignment: .leading, spacing: compact ? 3 : 8) {
                    HStack(alignment: .firstTextBaseline, spacing: compact ? 6 : 10) {
                        Text("我的小怪物")
                            .font(WMFont.rounded(compact ? 15 : 20, weight: .heavy))
                            .foregroundStyle(WMColor.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .layoutPriority(1)
                        Spacer(minLength: 0)
                        Text("\(state.collectedMonsters.count)/\(state.pack.families.count)")
                            .font(WMFont.rounded(compact ? 12 : 15, weight: .bold))
                            .foregroundStyle(WMColor.orange.base)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    HStack(spacing: compact ? 5 : 8) {
                        ForEach(state.pack.families.prefix(4)) { family in
                            let collected = state.collectedMonsters.contains(family.monster)
                            ZStack {
                                Circle()
                                    .fill(collected ? WMColor.yellow.base : WMColor.paperMuted)
                                    .overlay(Circle().strokeBorder(collected ? WMColor.orange.base : WMColor.outline.opacity(0.55),
                                                                   style: StrokeStyle(lineWidth: 2, dash: collected ? [] : [4, 4])))
                                MonsterAvatar(code: family.monsterImage, isLocked: !collected)
                                    .padding(compact ? 3 : 4)
                            }
                            .frame(width: compact ? 36 : 54, height: compact ? 36 : 54)
                        }
                        if state.pack.families.count > 4 {
                            Text("+\(state.pack.families.count - 4)")
                                .font(WMFont.rounded(compact ? 12 : 16, weight: .heavy))
                                .foregroundStyle(WMColor.inkSecondary)
                                .frame(width: compact ? 30 : 46, height: compact ? 30 : 46)
                                .background(WMColor.paperMuted, in: Circle())
                                .overlay(Circle().strokeBorder(WMColor.outline.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [4, 4])))
                        }
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, compact ? 10 : 18)
                .padding(.vertical, compact ? 6 : 13)
                .frame(width: compact ? 304 : 388, height: compact ? 72 : nil)
                .background(WMColor.paper.opacity(0.96), in: RoundedRectangle(cornerRadius: compact ? 20 : 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: compact ? 20 : 28, style: .continuous).strokeBorder(.white, lineWidth: compact ? 2 : 3))
                .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
            }
            .buttonStyle(WMPressStyle())
        }
    }

    private func select(_ family: WordFamily) {
        SoundFX.play(SoundFX.tap)
        Haptic.tap()
        guard state.isFamilyUnlocked(family) else {
            SoundFX.play(SoundFX.wrong)
            Haptic.warning()
            lockedShakeID = family.id
            SpeechPlayer.shared.speakUI("home_locked", fallback: "先完成前面的单词主题吧。")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if lockedShakeID == family.id { lockedShakeID = nil }
            }
            return
        }
        if state.isTimeLimitReached {
            withAnimation(.easeOut(duration: 0.2)) { showBreak = true }
            return
        }
        router.push(.family(familyID: family.id))
    }
}

// MARK: - Station

struct HomeStationView: View {
    let family: WordFamily
    let index: Int
    let isUnlocked: Bool
    let isCompleted: Bool
    let isShaking: Bool
    var compact = false
    var large = false
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false

    var body: some View {
        HStack(alignment: .bottom, spacing: -10) {
            if index.isMultiple(of: 2) {
                monster
                sign
            } else {
                sign
                monster
            }
        }
        .modifier(WobbleModifier(active: isShaking))
        .onAppear {
            guard isUnlocked, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                bounce = true
            }
        }
    }

    private var monster: some View {
        let size: CGFloat = compact ? 92 : (large ? 140 : 128)
        return MonsterAvatar(code: family.monsterImage, isLocked: !isUnlocked)
            .frame(width: size, height: size)
            .overlay(alignment: .bottom) {
                Ellipse()
                    .fill(Color.black.opacity(0.12))
                    .frame(width: compact ? 58 : (large ? 86 : 78), height: compact ? 10 : 14)
                    .offset(y: 2)
                    .zIndex(-1)
            }
            .offset(y: bounce ? -5 : 2)
            .zIndex(1)
    }

    private var sign: some View {
        Button(action: action) {
            VStack(spacing: -4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(signShade)
                        .offset(y: 6)
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(signFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(.white.opacity(isUnlocked ? 0.5 : 0.25), lineWidth: 2)
                                .padding(5)
                        }
                    HStack(spacing: 4) {
                        if !isUnlocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 16, weight: .bold))
                        }
                        VStack(spacing: -2) {
                            Text(family.tag)
                                .font(WMFont.rounded(compact ? 19 : (large ? 33 : 27), weight: .heavy))
                                .minimumScaleFactor(0.45)
                                .lineLimit(1)
                            if !family.titleCN.isEmpty {
                                Text(family.title)
                                    .font(WMFont.rounded(compact ? 9 : (large ? 15 : 12), weight: .bold))
                                    .opacity(0.88)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                        }
                        .frame(maxWidth: compact ? 74 : (large ? 128 : 104))
                        if isCompleted {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: large ? 21 : 17, weight: .bold))
                                .foregroundStyle(WMColor.gold)
                        }
                    }
                    .padding(.horizontal, 6)
                    .foregroundStyle(isUnlocked ? .white : WMColor.inkSecondary)
                    .shadow(color: isUnlocked ? WMColor.woodDark.opacity(0.45) : .clear, radius: 0, x: 0, y: 2)
                }
                .frame(width: compact ? 102 : (large ? 170 : 140), height: compact ? 60 : (large ? 102 : 82))
                // 木桩
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: [WMColor.woodLight, WMColor.woodDark], startPoint: .leading, endPoint: .trailing))
                    .frame(width: compact ? 14 : (large ? 24 : 20), height: compact ? 42 : (large ? 70 : 58))
                    .zIndex(-1)
            }
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(isUnlocked ? "单词主题 \(family.tag)" : "尚未解锁的主题 \(family.tag)"))
    }

    private var signFill: Color {
        if !isUnlocked { return WMColor.disabled }
        return isCompleted ? WMColor.green.base : WMColor.orange.base
    }

    private var signShade: Color {
        if !isUnlocked { return Color(hex: 0xA8A193) }
        return isCompleted ? WMColor.green.shade : WMColor.orange.shade
    }
}

struct WobbleModifier: ViewModifier {
    let active: Bool
    @State private var offsetX: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offsetX)
            .onChange(of: active) { _, on in
                guard on else { offsetX = 0; return }
                withAnimation(.easeInOut(duration: 0.08).repeatCount(5, autoreverses: true)) { offsetX = 10 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { offsetX = 0 }
            }
    }
}

// MARK: - Break time

struct BreakTimeView: View {
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            let compact = WMLayout.isPhone
            VStack(spacing: compact ? 8 : 16) {
                MonsterAvatar(code: "teal")
                    .frame(width: compact ? 84 : 145, height: compact ? 84 : 145)
                    .floating(amplitude: 4, duration: 2.2)
                Text("休息一下吧！")
                    .font(WMFont.rounded(compact ? 24 : 32, weight: .heavy))
                    .foregroundStyle(WMColor.orange.base)
                Text("今天已经很棒了，看看远处，等会儿再来玩吧！")
                    .font(WMFont.rounded(compact ? 14 : 18, weight: .semibold))
                    .foregroundStyle(WMColor.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                KidButton(title: "好的", icon: "hand.wave.fill", palette: WMColor.green,
                          width: compact ? 180 : 220, height: compact ? 46 : 62) {
                    onDismiss()
                }
                .padding(.top, compact ? 0 : 6)
            }
            .padding(compact ? 14 : 32)
            .frame(maxWidth: 470)
            .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(WMColor.orange.base.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .padding(6))
            .shadow(color: .black.opacity(0.25), radius: 20, y: 10)
        }
        .onAppear { SpeechPlayer.shared.speakUI("home_break", fallback: "休息一下吧！今天你已经很棒了。") }
    }
}


// MARK: - Family word list

/// 点击首页分类后先进入该分类的单词列表：展示每个单词的学习进度，
/// 可以点某个单词从“听一听”开始，也可以点右下角“开始学习”继续上次的位置或学习未学过的单词。
struct FamilyWordsView: View {
    let familyID: String

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @State private var showBreak = false
    @State private var didLoad = false
    @State private var showMicPrimer = false
    @State private var pendingWord: Word?
    @State private var pendingStage: Int = 1

    private var family: WordFamily? { state.pack.family(id: familyID) }

    var body: some View {
        if let family {
            // 在 body 顶层读取学习位置，确保点击单词返回后“开始学习”的目标会立即刷新。
            let target = resumeTarget(family)
            PlayShell(family: family, starsFilled: learnedCount(family), starsTotal: family.words.count) { size in
                let w = size.width
                let h = size.height
                let compact = WMLayout.isPhone || h < 500
                let columnCount = compact ? 4 : 5
                let columns = Array(repeating: GridItem(.flexible(), spacing: compact ? 8 : 14), count: columnCount)
                ZStack {
                    VStack(alignment: .leading, spacing: compact ? 4 : 10) {
                        if compact {
                            compactHeader(family)
                                .padding(.horizontal, 14)
                                .padding(.top, 2)
                        } else {
                            HStack(alignment: .center, spacing: 18) {
                                PlayHeading(title: "\(family.titleCN) · \(family.title)",
                                            subtitle: "已学 \(learnedCount(family))/\(family.words.count) · 已掌握 \(masteredCount(family))/\(family.words.count)",
                                            width: min(w * 0.46, 560),
                                            compact: false)
                                Spacer()
                                progressBadge(family, compact: false)
                            }
                            .padding(.horizontal, 34)
                            .padding(.top, 4)
                        }

                        ScrollView {
                            LazyVGrid(columns: columns, spacing: compact ? 8 : 14) {
                                ForEach(family.words) { word in
                                    Button {
                                        start(word: word, stage: 1)
                                    } label: {
                                        WordProgressCard(word: word,
                                                         progress: state.progress[word.id],
                                                         compact: compact)
                                    }
                                    .buttonStyle(WMPressStyle())
                                    .accessibilityLabel(Text("\(word.spelling) \(word.meaning) \(statusLabel(word))"))
                                }
                            }
                            .padding(.horizontal, compact ? 14 : 34)
                            .padding(.top, compact ? 2 : 4)
                            .padding(.bottom, compact ? 8 : 12)
                        }
                        .refreshable { await state.refreshState() }

                        HStack(spacing: compact ? 8 : 12) {
                            if compact && family.words.count > 8 {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.down.circle.fill")
                                        .font(.system(size: 14, weight: .bold))
                                    Text("共 \(family.words.count) 个 · 下滑查看更多")
                                        .font(WMFont.rounded(12, weight: .heavy))
                                }
                                .foregroundStyle(WMColor.orange.base)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(WMColor.paper.opacity(0.85), in: Capsule())
                            }
                            Spacer()
                            Text("继续：\(target.word.spelling)")
                                .font(WMFont.rounded(compact ? 13 : 16, weight: .heavy))
                                .foregroundStyle(WMColor.inkSecondary)
                                .lineLimit(1)
                                .padding(.horizontal, compact ? 12 : 16)
                                .padding(.vertical, compact ? 6 : 8)
                                .background(WMColor.paper.opacity(0.92), in: Capsule())
                                .overlay(Capsule().strokeBorder(WMColor.orange.base.opacity(0.4), lineWidth: 1.5))
                            NextButton(title: "开始学习",
                                       width: compact ? 176 : 220,
                                       compact: compact) {
                                start(word: target.word, stage: target.stage)
                            }
                        }
                        .padding(.horizontal, compact ? 14 : 34)
                        .padding(.bottom, compact ? 4 : 14)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                    if showMicPrimer {
                        MicPrimerView(compact: compact) {
                            acknowledgeMicPrimer()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                        .zIndex(6)
                    }

                    if showBreak {
                        BreakTimeView {
                            withAnimation(.easeOut(duration: 0.25)) { showBreak = false }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                        .zIndex(5)
                    }
                }
            }
            .task(id: "family-\(familyID)") {
                if !didLoad {
                    didLoad = true
                    _ = await state.refreshState()
                }
            }
        } else {
            Text("找不到这个主题")
        }
    }

    private func compactHeader(_ family: WordFamily) -> some View {
        let learned = learnedCount(family)
        let total = max(1, family.words.count)
        let ratio = min(1, max(0, Double(learned) / Double(total)))
        return HStack(spacing: 10) {
            Text("\(family.titleCN) · \(family.title)")
                .font(WMFont.rounded(22, weight: .heavy))
                .foregroundStyle(WMColor.orange.base)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 3) {
                Text("已学 \(learned)/\(family.words.count) · 已掌握 \(masteredCount(family))/\(family.words.count)")
                    .font(WMFont.rounded(12, weight: .heavy))
                    .foregroundStyle(WMColor.inkSecondary)
                    .lineLimit(1)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(WMColor.paperMuted)
                        Capsule().fill(WMColor.green.base)
                            .frame(width: max(7, geo.size.width * ratio))
                    }
                }
                .frame(width: 138, height: 8)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(WMColor.paper.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(WMColor.orange.base.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
    }

    private func progressBadge(_ family: WordFamily, compact: Bool) -> some View {
        let learned = learnedCount(family)
        let total = max(1, family.words.count)
        let ratio = min(1, max(0, Double(learned) / Double(total)))
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: "book.fill")
                    .foregroundStyle(WMColor.orange.base)
                Text("学习进度 \(learned)/\(family.words.count)")
                    .font(WMFont.rounded(compact ? 13 : 16, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(WMColor.paperMuted)
                    Capsule().fill(WMColor.green.base)
                        .frame(width: max(8, geo.size.width * ratio))
                }
            }
            .frame(width: compact ? 150 : 220, height: compact ? 10 : 13)
        }
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, compact ? 6 : 9)
        .background(WMColor.paper.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(WMColor.orange.base.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .shadow(color: .black.opacity(0.07), radius: 5, y: 3)
    }

    private func learnedCount(_ family: WordFamily) -> Int {
        family.words.filter { (state.progress[$0.id]?.status ?? 0) >= 1 }.count
    }

    private func masteredCount(_ family: WordFamily) -> Int {
        family.words.filter { (state.progress[$0.id]?.status ?? 0) == 2 }.count
    }

    private func statusLabel(_ word: Word) -> String {
        let p = state.progress[word.id]
        switch p?.status ?? 0 {
        case 2: return "已掌握"
        case 1: return "学习中 \(p?.masteryScore ?? 0)%"
        default: return "未学"
        }
    }

    /// 优先续上次保存的单词和环节；但已掌握的单词不再作为“开始学习”的目标，
    /// 会自动继续下一个未学过或学习中的单词。
    private func resumeTarget(_ family: WordFamily) -> (word: Word, stage: Int) {
        if let pos = state.learningPosition,
           pos.familyID == family.id,
           let word = family.words.first(where: { $0.id == pos.wordID }),
           (state.progress[word.id]?.status ?? 0) < 2 {
            return (word, min(7, max(1, pos.stage)))
        }
        if let unlearned = family.words.first(where: { (state.progress[$0.id]?.status ?? 0) == 0 }) {
            return (unlearned, 1)
        }
        if let learning = family.words.first(where: { (state.progress[$0.id]?.status ?? 0) == 1 }) {
            return (learning, 1)
        }
        return (family.words[0], 1)
    }

    private func start(word: Word, stage: Int) {
        SoundFX.play(SoundFX.tap)
        Haptic.tap()
        // 点击任意单词时立刻把“继续学习”的目标记到这个单词，返回后再点“开始学习”继续它。
        state.learningPosition = LearningPosition(familyID: familyID, wordID: word.id, stage: min(7, max(1, stage)))
        if state.isTimeLimitReached {
            withAnimation(.easeOut(duration: 0.2)) { showBreak = true }
            return
        }
        // 麦克风授权前置：只在系统尚未询问过时，先向家长/孩子说明一次。
        if AVAudioApplication.shared.recordPermission == .undetermined {
            pendingWord = word
            pendingStage = stage
            withAnimation(.easeOut(duration: 0.2)) { showMicPrimer = true }
            return
        }
        performStart(word: word, stage: stage)
    }

    private func acknowledgeMicPrimer() {
        SoundFX.play(SoundFX.tap)
        Haptic.tap()
        let word = pendingWord
        let stage = pendingStage
        pendingWord = nil
        withAnimation(.easeOut(duration: 0.18)) { showMicPrimer = false }
        Task {
            if #available(iOS 17.0, *) {
                _ = await AVAudioApplication.requestRecordPermission()
            } else {
                _ = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                    AVAudioSession.sharedInstance().requestRecordPermission { ok in
                        continuation.resume(returning: ok)
                    }
                }
            }
            await MainActor.run {
                if let word {
                    performStart(word: word, stage: stage)
                }
            }
        }
    }

    private func performStart(word: Word, stage: Int) {
        state.sessionStars = 0
        switch stage {
        case 7, 6:
            router.push(.read(familyID: familyID, wordID: word.id))
        case 5:
            router.push(.trace(familyID: familyID, wordID: word.id))
        case 4:
            router.push(.spell(familyID: familyID, wordID: word.id, round: 3))
        case 3:
            router.push(.spell(familyID: familyID, wordID: word.id, round: 2))
        case 2:
            router.push(.spell(familyID: familyID, wordID: word.id, round: 1))
        default:
            router.push(.look(familyID: familyID, wordID: word.id))
        }
    }
}

/// 进入主题前的麦克风说明卡：先解释再触发系统授权，避免孩子朗读中途被打断。
struct MicPrimerView: View {
    var compact = false
    let onAcknowledge: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.38).ignoresSafeArea()
            VStack(spacing: compact ? 8 : 14) {
                ZStack {
                    Circle().fill(WMColor.purple.shade).offset(y: compact ? 3 : 5)
                    Circle().fill(WMColor.purple.base)
                    Image(systemName: "mic.fill")
                        .font(.system(size: compact ? 24 : 34, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: compact ? 52 : 76, height: compact ? 52 : 76)
                Text("接下来的小游戏要用麦克风\n听你读单词。")
                    .font(WMFont.rounded(compact ? 20 : 27, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                Text("点「知道啦」后，系统会问一次，选「允许」就好。")
                    .font(WMFont.rounded(compact ? 14 : 18, weight: .semibold))
                    .foregroundStyle(WMColor.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, compact ? 6 : 10)
                KidButton(title: "知道啦", icon: "checkmark", palette: WMColor.green,
                          width: compact ? 166 : 210, height: compact ? 44 : 58,
                          action: onAcknowledge)
                    .padding(.top, compact ? 2 : 6)
            }
            .padding(compact ? 16 : 30)
            .frame(maxWidth: compact ? 430 : 520)
            .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous)
                .strokeBorder(WMColor.purple.base.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                .padding(5))
            .shadow(color: .black.opacity(0.24), radius: 18, y: 9)
        }
    }
}

private struct WordProgressCard: View {
    let word: Word
    let progress: WordProgress?
    let compact: Bool

    private var status: Int { progress?.status ?? 0 }

    var body: some View {
        let imageSize: CGFloat = compact ? 42 : 84
        VStack(spacing: compact ? 0.5 : 5) {
            ZStack(alignment: .topTrailing) {
                WordPhotoCard(word: word, width: imageSize, height: imageSize)
                Image(systemName: statusIcon)
                    .font(.system(size: compact ? 11 : 15, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: compact ? 22 : 30, height: compact ? 22 : 30)
                    .background(statusColor, in: Circle())
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                    .offset(x: 4, y: -4)
            }
            Text(word.spelling)
                .font(WMFont.rounded(compact ? 15 : 21, weight: .heavy))
                .foregroundStyle(status == 2 ? WMColor.green.base : WMColor.orange.base)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            Text(word.meaning)
                .font(WMFont.rounded(compact ? 10 : 14, weight: .bold))
                .foregroundStyle(WMColor.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(statusText)
                .font(WMFont.rounded(compact ? 9 : 13, weight: .heavy))
                .foregroundStyle(status == 0 ? WMColor.inkTertiary : statusColor)
                .lineLimit(1)
                .padding(.horizontal, compact ? 7 : 10)
                .padding(.vertical, compact ? 1.5 : 3)
                .background(status == 0 ? WMColor.paperMuted.opacity(0.8) : statusColor.opacity(0.16), in: Capsule())
        }
        .padding(.horizontal, compact ? 6 : 10)
        .padding(.vertical, compact ? 4 : 11)
        .frame(maxWidth: .infinity)
        .background(WMColor.paper.opacity(0.94), in: RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous)
                .strokeBorder(status == 0 ? WMColor.outline.opacity(0.35) : statusColor.opacity(0.55),
                              style: StrokeStyle(lineWidth: 2, dash: status == 0 ? [5, 4] : []))
        }
        .shadow(color: .black.opacity(0.08), radius: 5, y: 3)
    }

    private var statusText: String {
        switch status {
        case 2: return "已掌握"
        case 1: return "学习中 \(progress?.masteryScore ?? 0)%"
        default: return "未学"
        }
    }

    private var statusIcon: String {
        switch status {
        case 2: return "checkmark"
        case 1: return "play.fill"
        default: return "star.fill"
        }
    }

    private var statusColor: Color {
        switch status {
        case 2: return WMColor.green.base
        case 1: return WMColor.orange.base
        default: return WMColor.inkTertiary
        }
    }
}
