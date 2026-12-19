import SwiftUI

private struct SlotRectsKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// 字母长时间没有拖动或点击时，轮到的字母上下跳动一次作为提示。
private struct JumpOnceEffect: ViewModifier {
    let trigger: Int
    var enabled: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var jumpY: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(y: jumpY)
            .onChange(of: trigger) { _, value in
                guard enabled, value > 0, !reduceMotion else { return }
                run()
            }
    }

    private func run() {
        withAnimation(.easeOut(duration: 0.15)) { jumpY = -15 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(.easeIn(duration: 0.14)) { jumpY = 0 }
        }
    }
}

/// 拼一拼：每个单词先走两遍提示模式，再进入空白挑战。
/// 支持拖动或按顺序轻点字母放入，空白挑战可“已经会了，跳过”。
struct SpellingPlayView: View {
    let familyID: String
    let wordID: String
    var initialRound: Int = 1

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: SpellingModel?
    @State private var initializedWordID: String?
    @State private var dragTileID: UUID?
    @State private var dragTranslation: CGSize = .zero
    @State private var hoveredSlot: Int?
    @State private var slotFrames: [Int: CGRect] = [:]
    @State private var shakeTileID: UUID?
    @State private var wrongSlot: Int?
    @State private var showConfetti = false
    @State private var hasCelebrated = false
    @State private var cardBounce = false
    @State private var round = 1
    @State private var roundCompleted = false
    @State private var saveFailed = false
    @State private var hintTrigger = 0
    @State private var idleEpoch = 0
    @State private var guidePulse = false

    private var context: PlayWordContext? {
        PlayWordContext(state: state, familyID: familyID, wordID: wordID)
    }

    /// 固定三遍：第 1、2 遍提示模式，第 3 遍空白挑战（不论单词之前是否学过）。
    private var showsLetterHints: Bool {
        round <= 2
    }

    private var headingTitle: String {
        switch round {
        case 1: return "拼一拼"
        case 2: return "再来一遍"
        default: return "空白挑战"
        }
    }

    private var headingSubtitle: String {
        switch round {
        case 1: return "把字母拖进方框里，轻点字母也可以。"
        case 2: return "再拼一遍，记得更牢！"
        default: return "没有字母提示了，试着自己拼出来！"
        }
    }

    var body: some View {
        if let context {
            PlayShell(family: context.family, starsFilled: context.starsFilled, starsTotal: context.starsTotal, showPause: true) { size in
                let w = size.width
                let h = size.height
                let compact = WMLayout.isPhone || h < 480
                ZStack {
                    HStack(alignment: .center, spacing: compact ? 12 : 26) {
                        // 左侧：舞台 + 木制拼词板
                        VStack(alignment: .leading, spacing: compact ? 4 : 10) {
                            PlayHeading(title: headingTitle, subtitle: headingSubtitle,
                                        width: min(w * (compact ? 0.42 : 0.44), compact ? 340 : 470),
                                        compact: compact)
                            ZStack {
                                TheaterStage(width: compact ? min(320, w * 0.36) : min(500, w * 0.44),
                                             height: compact ? min(h * 0.32, 104) : min(390, h * 0.48)) {
                                    Color.clear
                                }
                                WordPhotoCard(word: context.word,
                                              width: compact ? min(w * 0.14, 100) : min(190, w * 0.19),
                                              height: compact ? min(w * 0.14, 100) : min(190, w * 0.19))
                                    .rotationEffect(.degrees(-6))
                                    .offset(x: compact ? -min(w * 0.10, 82) : -min(w * 0.13, 135),
                                            y: compact ? min(h * 0.04, 14) : min(h * 0.08, 58))
                                    .scaleEffect(cardBounce ? 1.03 : 1)
                                    .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: cardBounce)
                                MonsterAvatar(code: context.family.monsterImage)
                                    .frame(width: compact ? min(w * 0.13, 92) : min(160, w * 0.18),
                                           height: compact ? min(w * 0.13, 92) : min(160, w * 0.18))
                                    .offset(x: compact ? min(w * 0.11, 88) : min(w * 0.15, 170),
                                            y: compact ? min(h * 0.05, 16) : min(h * 0.09, 62))
                                    .floating(amplitude: 4, duration: 2.0)
                            }
                            .frame(width: compact ? min(w * 0.42, 330) : min(520, w * 0.46),
                                   height: compact ? min(h * 0.34, 112) : min(400, h * 0.49))

                            if let model {
                                slotBoard(model: model,
                                          maxWidth: min(w * (compact ? 0.44 : 0.5), compact ? 350 : 560) - 12,
                                          compact: compact)
                                    .padding(.leading, compact ? 0 : 8)
                            }
                        }
                        .frame(width: min(w * (compact ? 0.45 : 0.5), compact ? 380 : 560), alignment: .leading)

                        Spacer(minLength: 0)

                        // 右侧：字母游乐场
                        if let model {
                            playground(model: model,
                                       width: min(w * (compact ? 0.42 : 0.38), compact ? 340 : 470),
                                       height: compact ? h - 64 : min(h * 0.66, 560),
                                       compact: compact)
                        }
                    }
                    .padding(.horizontal, compact ? 14 : 34)
                    .padding(.top, compact ? 2 : 6)
                    .padding(.bottom, compact ? 0 : 0)

                    if showConfetti {
                        ConfettiView()
                            .allowsHitTesting(false)
                            .transition(.opacity)
                            .zIndex(4)
                    }

                    if round == 3 && !roundCompleted && !saveFailed {
                        HStack {
                            Button {
                                SoundFX.play(SoundFX.tap)
                                Haptic.tap()
                                SpeechPlayer.shared.stop()
                                router.push(.trace(familyID: familyID, wordID: wordID))
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "forward.end.fill")
                                    Text("已经会了，跳过")
                                }
                                .font(WMFont.rounded(compact ? 14 : 18, weight: .heavy))
                                .foregroundStyle(WMColor.inkSecondary)
                                .padding(.horizontal, compact ? 12 : 18)
                                .padding(.vertical, compact ? 8 : 11)
                                .background(WMColor.paper.opacity(0.92), in: Capsule())
                                .overlay(Capsule().strokeBorder(WMColor.outline.opacity(0.65), lineWidth: 1.5))
                            }
                            .buttonStyle(WMPressStyle())
                            Spacer()
                        }
                        .padding(.horizontal, compact ? 14 : 42)
                        .padding(.bottom, compact ? 8 : 28)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .zIndex(5)
                    }

                    if roundCompleted || saveFailed {
                        HStack {
                            Spacer()
                            NextButton(title: bottomButtonTitle,
                                       width: round < 3 && !saveFailed ? 240 : 200,
                                       compact: compact) {
                                bottomButtonAction(context: context)
                            }
                        }
                        .padding(.horizontal, compact ? 14 : 42)
                        .padding(.bottom, compact ? 4 : 18)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                        .zIndex(5)
                    }
                }
                .coordinateSpace(name: "spellRoot")
                .onPreferenceChange(SlotRectsKey.self) { slotFrames = $0 }
                .onAppear {
                    if initializedWordID != wordID {
                        initializedWordID = wordID
                        round = min(3, max(1, initialRound))
                        setupRound(context: context)
                    }
                    cardBounce = true
                    guidePulse = true
                }
                .task(id: "\(wordID)-\(round)-\(idleEpoch)") {
                    while !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: 5_500_000_000)
                        if Task.isCancelled { return }
                        guard let model,
                              model.phase == .spell,
                              dragTileID == nil,
                              model.filled.contains(where: { $0 == nil }) else { continue }
                        hintTrigger += 1
                    }
                }
                .onChange(of: model?.phase) { _, phase in
                    guard phase == .celebrate, !hasCelebrated else { return }
                    hasCelebrated = true
                    saveRound(context: context)
                }
            }
        } else {
            Text("找不到这个单词")
        }
    }

    private var bottomButtonTitle: String {
        if saveFailed { return "再试一次" }
        switch round {
        case 1: return "再来一遍吧"
        case 2: return "开始挑战"
        default: return "下一步"
        }
    }

    private func bottomButtonAction(context: PlayWordContext) {
        SoundFX.play(SoundFX.tap)
        Haptic.tap()
        if saveFailed {
            saveFailed = false
            saveRound(context: context)
            return
        }
        if round < 3 {
            let nextRound = round + 1
            withAnimation(.easeInOut(duration: 0.22)) {
                round = nextRound
                setupRound(context: context)
            }
        } else {
            router.push(.trace(familyID: familyID, wordID: wordID))
        }
    }

    private func setupRound(context: PlayWordContext) {
        // 干扰字母每次随机选取，并且不与当前单词的任何字母重复（忽略大小写）。
        let alphabet: [Character] = Array("abcdefghijklmnopqrstuvwxyz")
        let usedLetters = Set(context.word.letters.map { Character(String($0).lowercased()) })
        let distractor = alphabet.filter { !usedLetters.contains($0) }.randomElement()
        model = SpellingModel(word: context.word, distractor: distractor)
        hasCelebrated = false
        roundCompleted = false
        saveFailed = false
        showConfetti = false
        dragTileID = nil
        dragTranslation = .zero
        hoveredSlot = nil
        wrongSlot = nil
        shakeTileID = nil
        hintTrigger = 0
        idleEpoch += 1
        guidePulse = false
        DispatchQueue.main.async { guidePulse = true }
        let stage = stageForRound(round)
        Task { await state.saveLearningPosition(familyID: familyID, wordID: wordID, stage: stage) }
    }

    private func stageForRound(_ value: Int) -> Int {
        // 2 = 第 1 遍提示，3 = 第 2 遍提示，4 = 空白挑战
        min(4, max(2, value + 1))
    }

    private func saveRound(context: PlayWordContext) {
        Task {
            let ok = await state.recordAttempt(wordID: wordID, correct: true, stage: 2)
            guard ok else {
                saveFailed = true
                return
            }
            saveFailed = false
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                roundCompleted = true
            }
            SoundFX.play(SoundFX.success)
            Haptic.success()
            if !reduceMotion {
                withAnimation(.easeIn(duration: 0.15)) { showConfetti = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
                    withAnimation(.easeOut(duration: 0.3)) { showConfetti = false }
                }
            }
            // 先让字母音和完成音效响完，再播报语音提示，避免几个声音叠在一起听不清
            SpeechPlayer.shared.speakUI("great_job", fallback: "你完成啦！真棒！", delay: 0.8)
        }
    }

    // MARK: Board

    private func slotBoard(model: SpellingModel, maxWidth: CGFloat, compact: Bool = false) -> some View {
        let count = max(1, model.filled.count)
        let spacing: CGFloat = compact ? (count > 7 ? 3 : (count > 5 ? 5 : 8))
            : (count > 8 ? 4 : (count > 6 ? 6 : (count > 4 ? 8 : 12)))
        let usable = maxWidth - (compact ? 20 : 40)
        let rawSize = (usable - spacing * CGFloat(count - 1)) / CGFloat(count)
        let slotSize = min(compact ? 58 : WMSizing.letterSlot, max(compact ? 26 : 30, rawSize))
        return HStack(spacing: spacing) {
            ForEach(Array(model.filled.enumerated()), id: \.offset) { index, letter in
                LetterSlot(letter: letter,
                           hint: showsLetterHints ? model.word.letters[index] : nil,
                           isHighlighted: hoveredSlot == index || wrongSlot == index,
                           size: slotSize)
                    .scaleEffect(index == wrongSlot ? 1.04 : 1)
                    .background {
                        GeometryReader { geo in
                            Color.clear.preference(key: SlotRectsKey.self,
                                                   value: [index: geo.frame(in: .named("spellRoot"))])
                        }
                    }
            }
        }
        .padding(.horizontal, compact ? 10 : 20)
        .padding(.vertical, compact ? 7 : 14)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [WMColor.woodLight, WMColor.wood], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(WMColor.woodDark.opacity(0.4), lineWidth: 2))
                .shadow(color: .black.opacity(0.14), radius: 8, y: 5)
        )
    }

    // MARK: Playground

    private func playground(model: SpellingModel, width: CGFloat, height: CGFloat, compact: Bool = false) -> some View {
        let cardPadding: CGFloat = compact ? 10 : 20
        return DashedCard(padding: cardPadding, fill: WMColor.creamCard.opacity(0.96)) {
            VStack(spacing: compact ? 6 : 18) {
                HStack {
                    Text("字母乐园")
                        .font(WMFont.rounded(compact ? 19 : 25, weight: .heavy))
                        .foregroundStyle(WMColor.ink)
                    Spacer()
                    Button {
                        SoundFX.play(SoundFX.pop)
                        SpeechPlayer.shared.speakWord(model.word)
                    } label: {
                        ZStack {
                            Circle().fill(WMColor.teal.shade).offset(y: 4)
                            Circle().fill(WMColor.teal.base)
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: compact ? 16 : 22, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: compact ? 38 : 52, height: compact ? 42 : 56)
                    }
                    .buttonStyle(WMPressStyle())
                    .accessibilityLabel(Text("听单词发音"))
                }

                Text(showsLetterHints ? "把字母拖进方框，轻点字母要按顺序哦" : "没有字母提示了，按顺序点或拖字母试试")
                    .font(WMFont.rounded(compact ? 12 : 15, weight: .heavy))
                    .foregroundStyle(WMColor.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 0)

                let totalTiles = model.tiles.count
                let columnCount = totalTiles > 8 ? 4 : (totalTiles > 4 ? 3 : 2)
                let tileSize: CGFloat = compact
                    ? (columnCount == 4 ? 54 : (columnCount == 3 ? 64 : 78))
                    : (columnCount == 4 ? 68 : (columnCount == 3 ? 80 : 96))
                let columns = Array(repeating: GridItem(.flexible(), spacing: compact ? 8 : 12), count: columnCount)
                let nextEmptySlot = model.filled.firstIndex(where: { $0 == nil })
                let nextNeededLetter = nextEmptySlot.map { model.word.letters[$0] }
                let nextTileID = nextNeededLetter.flatMap { needed in
                    model.tiles.first(where: { !$0.isPlaced && $0.letter == needed })?.id
                }
                LazyVGrid(columns: columns, spacing: compact ? (columnCount == 4 ? 8 : 12) : (columnCount == 4 ? 14 : 20)) {
                    // 已放好的字母保留空位，不再从字母池里删除，避免剩余字母上移/重叠。
                    ForEach(model.tiles) { tile in
                        if tile.isPlaced {
                            Color.clear
                                .frame(width: tileSize, height: tileSize)
                        } else {
                            let isDragging = dragTileID == tile.id
                            let isGuide = tile.id == nextTileID && dragTileID == nil && !roundCompleted
                            LetterTile(letter: tile.letter,
                                       isLifted: isDragging,
                                       isShaking: shakeTileID == tile.id,
                                       size: tileSize)
                                .modifier(JumpOnceEffect(trigger: hintTrigger, enabled: tile.id == nextTileID && !roundCompleted))
                                .scaleEffect(isDragging ? 1.12 : (isGuide ? (guidePulse ? 1.09 : 0.98) : 1.04))
                                .animation(isGuide ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : nil, value: guidePulse)
                                .offset(isDragging ? dragTranslation : .zero)
                                .zIndex(isDragging ? 20 : 1)
                                .gesture(
                                    DragGesture(minimumDistance: 0, coordinateSpace: .named("spellRoot"))
                                        .onChanged { value in
                                            let distance = hypot(value.translation.width, value.translation.height)
                                            guard distance > 4 else { return }
                                            dragTileID = tile.id
                                            dragTranslation = value.translation
                                            hoveredSlot = hitSlot(at: value.location, model: model)
                                            if hoveredSlot != nil && hoveredSlot != wrongSlot {
                                                wrongSlot = nil
                                            }
                                        }
                                        .onEnded { value in
                                            let distance = hypot(value.translation.width, value.translation.height)
                                            if dragTileID == nil || distance <= 4 {
                                                dragTileID = nil
                                                dragTranslation = .zero
                                                hoveredSlot = nil
                                                placeByTap(tile, model: model)
                                            } else {
                                                finishDrag(tile: tile, at: value.location, model: model)
                                            }
                                        }
                                )
                                .accessibilityLabel(Text("字母 \(String(tile.letter))"))
                                .accessibilityHint(Text("拖到或轻点放入对应的方框里"))
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                Spacer(minLength: 0)

                Text(statusText(model: model))
                    .font(WMFont.rounded(compact ? 12 : 16, weight: .bold))
                    .foregroundStyle(WMColor.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: width - cardPadding * 2, height: height - cardPadding * 2)
        }
        .frame(width: width, height: height)
    }

    private func statusText(model: SpellingModel) -> String {
        if roundCompleted {
            switch round {
            case 1: return "第一遍完成，再来一遍吧！"
            case 2: return "第二遍完成，准备空白挑战！"
            default: return "空白挑战完成，真棒！"
            }
        }
        let filledCount = model.filled.compactMap { $0 }.count
        let mode = showsLetterHints ? "提示模式" : "空白挑战"
        return "第 \(round)/3 遍 · 已拼好 \(filledCount)/\(model.word.letters.count) · \(mode)"
    }

    private func hitSlot(at point: CGPoint, model: SpellingModel) -> Int? {
        slotFrames.first { index, rect in
            rect.insetBy(dx: -14, dy: -14).contains(point) && model.filled[index] == nil
        }?.key
    }

    private func finishDrag(tile: SpellingModel.Tile, at point: CGPoint, model: SpellingModel) {
        defer {
            dragTileID = nil
            dragTranslation = .zero
            hoveredSlot = nil
            idleEpoch += 1
        }
        guard let slot = hitSlot(at: point, model: model) else { return }
        if model.drop(tile, intoSlot: slot) {
            successFeedback(tile: tile)
        } else {
            wrongFeedback(tile: tile, slot: slot)
        }
    }

    /// 点击模式：只能按单词字母顺序点击，点错会抖动提示并重新计时。
    private func placeByTap(_ tile: SpellingModel.Tile, model: SpellingModel) {
        guard dragTileID == nil, model.phase == .spell, !tile.isPlaced else { return }
        idleEpoch += 1
        if model.dropNext(tile) {
            successFeedback(tile: tile)
        } else {
            wrongFeedback(tile: tile, slot: model.nextEmptySlot)
        }
    }

    private func successFeedback(tile: SpellingModel.Tile) {
        SoundFX.play(SoundFX.pop)
        Haptic.success()
        SpeechPlayer.shared.speakLetter(tile.letter)
        // 下一个待拼字母重新开始呼吸提示
        guidePulse = false
        DispatchQueue.main.async { guidePulse = true }
    }

    private func wrongFeedback(tile: SpellingModel.Tile, slot: Int?) {
        SoundFX.play(SoundFX.wrong)
        Haptic.warning()
        Task { await state.recordAttempt(wordID: wordID, correct: false, stage: 2) }
        wrongSlot = slot
        shakeTileID = tile.id
        SpeechPlayer.shared.speakUI("try_again", fallback: "再试一次")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            shakeTileID = nil
            wrongSlot = nil
        }
    }
}
