import SwiftUI

/// 09 · Review：听音找词小测验。
struct ReviewView: View {
    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var questions: [Word] = []
    @State private var options: [Word] = []
    @State private var index = 0
    @State private var wrongIDs: Set<String> = []
    @State private var solvedCurrent = false
    @State private var finished = false
    @State private var shakeID: String?
    @State private var showConfetti = false

    var body: some View {
        PlayShell(family: nil, starsFilled: index, starsTotal: max(questions.count, 1)) { size in
            let w = size.width
            let h = size.height
            ZStack {
                if questions.isEmpty {
                    ProgressView().controlSize(.large)
                } else if finished {
                    completionView(w: w, h: h)
                } else {
                    quizView(w: w, h: h)
                }

                if showConfetti {
                    ConfettiView().allowsHitTesting(false).zIndex(4)
                }
            }
            .onAppear { setupIfNeeded() }
        }
    }

    // MARK: Quiz

    private func quizView(w: CGFloat, h: CGFloat) -> some View {
        let target = questions[min(index, questions.count - 1)]
        let compact = WMLayout.isPhone || h < 480
        let card = cardSize(w: w, h: h)
        return ZStack {
            VStack(alignment: .leading, spacing: 4) {
                PlayHeading(title: "找出 \(target.spelling)！",
                            subtitle: "听一听，点出正确的图片。",
                            width: min(w * (compact ? 0.30 : 0.32), compact ? 270 : 360),
                            compact: compact)
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, compact ? 16 : 40)
            .padding(.top, compact ? 2 : 8)

            // 右上重听按钮
            Button {
                SoundFX.play(SoundFX.pop)
                SpeechPlayer.shared.speakWord(target)
            } label: {
                ZStack {
                    Circle().fill(WMColor.yellow.shade).offset(y: 5)
                    Circle().fill(WMColor.yellow.base)
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: compact ? 20 : 28, weight: .bold))
                        .foregroundStyle(WMColor.yellow.onBase)
                }
                .frame(width: compact ? 48 : 68, height: compact ? 52 : 72)
            }
            .buttonStyle(WMPressStyle())
            .accessibilityLabel(Text("再听一次"))
            .position(x: w * 0.92, y: h * (compact ? 0.22 : 0.25))

            // 四个选项卡片
            let gap: CGFloat = compact ? 10 : 22
            let columns = [GridItem(.fixed(card), spacing: compact ? 12 : 26),
                           GridItem(.fixed(card), spacing: compact ? 12 : 26)]
            LazyVGrid(columns: columns, spacing: gap) {
                ForEach(options) { option in
                    Button {
                        choose(option, target: target)
                    } label: {
                        WordPhotoCard(word: option, width: card, height: card,
                                      isHighlighted: solvedCurrent && option.id == target.id)
                            .opacity(wrongIDs.contains(option.id) ? 0.45 : 1)
                            .modifier(ShuffleShake(active: shakeID == option.id))
                    }
                    .buttonStyle(WMPressStyle())
                    .disabled(solvedCurrent)
                    .accessibilityLabel(Text(option.spelling))
                }
            }
            .position(x: w * (compact ? 0.58 : 0.55), y: h * (compact ? 0.58 : 0.56))

            // 左下：小怪物与篮子
            HStack(spacing: 0) {
                ZStack {
                    MonsterAvatar(code: "purple")
                        .frame(width: compact ? min(w * 0.12, 100) : min(w * 0.19, 230),
                               height: compact ? min(w * 0.12, 100) : min(w * 0.19, 230))
                        .floating(amplitude: 5, duration: 2.0)
                    Text("🧺")
                        .font(.system(size: compact ? min(w * 0.045, 38) : min(w * 0.07, 84)))
                        .offset(x: compact ? min(w * 0.055, 46) : min(w * 0.09, 108),
                                y: compact ? min(h * 0.07, 26) : min(h * 0.09, 68))
                }
                Spacer()
                Text("\(index + 1) / \(questions.count)")
                    .font(WMFont.rounded(compact ? 16 : 24, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
                    .padding(.horizontal, compact ? 14 : 22).padding(.vertical, compact ? 6 : 10)
                    .background(.white.opacity(0.9), in: Capsule())
            }
            .padding(.horizontal, compact ? 16 : 40)
            .padding(.bottom, compact ? 4 : 18)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    private func cardSize(w: CGFloat, h: CGFloat) -> CGFloat {
        if WMLayout.isPhone || h < 480 {
            return max(88, min(w * 0.12, h * 0.27, 112))
        }
        return max(140, min(w * 0.16, h * 0.25, 210))
    }

    // MARK: Completion

    private func completionView(w: CGFloat, h: CGFloat) -> some View {
        let compact = WMLayout.isPhone || h < 480
        return ZStack {
            DashedCard(padding: compact ? 12 : 30, dashColor: WMColor.orange.base.opacity(0.5)) {
                VStack(spacing: compact ? 5 : 14) {
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { _ in
                            Image(systemName: "star.fill")
                                .font(.system(size: compact ? 24 : 44))
                                .foregroundStyle(WMColor.gold)
                        }
                    }
                    Text("太棒了，复习完成！")
                        .font(WMFont.rounded(compact ? 26 : 42, weight: .heavy))
                        .foregroundStyle(WMColor.orange.base)
                    Text("你找对了全部 \(questions.count) 个单词！")
                        .font(WMFont.rounded(compact ? 14 : 20, weight: .bold))
                        .foregroundStyle(WMColor.inkSecondary)
                    HStack(spacing: compact ? 8 : 16) {
                        ForEach(questions) { word in
                            WordPhotoCard(word: word, width: compact ? 72 : 132, height: compact ? 72 : 132)
                        }
                    }
                    KidButton(title: "回到首页", icon: "house.fill", palette: WMColor.green,
                              width: compact ? 200 : 280, height: compact ? 48 : 66, dashed: true) {
                        router.openHome()
                    }
                }
                .padding(.horizontal, compact ? 8 : 16)
            }
            .frame(width: min(w * (compact ? 0.60 : 0.62), compact ? 560 : 840))
            .position(x: w * 0.5, y: h * (compact ? 0.55 : 0.52))
        }
    }

    // MARK: Logic

    private func setupIfNeeded() {
        guard questions.isEmpty else { return }
        let learned = state.pack.allWords.filter { (state.progress[$0.id]?.status ?? 0) >= 1 }
        let due = state.dueReviewWords
        var base = due
        if base.count < 4 {
            for word in learned.shuffled() where !base.contains(where: { $0.id == word.id }) && base.count < 4 {
                base.append(word)
            }
        }
        if base.count < 4 {
            for word in state.pack.allWords.shuffled() where !base.contains(where: { $0.id == word.id }) && base.count < 4 {
                base.append(word)
            }
        }
        questions = Array(base.prefix(4))
        index = 0
        prepareOptions()
        speakPrompt()
    }

    private func prepareOptions() {
        guard index < questions.count else { return }
        let target = questions[index]
        let pool = state.pack.allWords.filter { $0.id != target.id }
        var picks = Array(pool.shuffled().prefix(3))
        while picks.count < 3, let extra = pool.first(where: { candidate in !picks.contains(where: { $0.id == candidate.id }) }) {
            picks.append(extra)
        }
        options = ([target] + picks).shuffled()
        wrongIDs = []
        solvedCurrent = false
        shakeID = nil
    }

    private func speakPrompt() {
        guard index < questions.count else { return }
        let target = questions[index]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            SpeechPlayer.shared.speakWord(target)
        }
    }

    private func choose(_ option: Word, target: Word) {
        guard !solvedCurrent else { return }
        if option.id == target.id {
            solvedCurrent = true
            Task {
                let ok = await state.recordAttempt(wordID: target.id, correct: true, stage: 5)
                guard ok else {
                    solvedCurrent = false
                    return
                }
                SoundFX.play(SoundFX.success)
                Haptic.success()
                SpeechPlayer.shared.speakUI("review_correct", fallback: "答对啦！", delay: 0.65)
                if !reduceMotion {
                    withAnimation(.easeIn(duration: 0.12)) { showConfetti = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        withAnimation(.easeOut(duration: 0.25)) { showConfetti = false }
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                    if index + 1 >= questions.count {
                        Task {
                            let saved = await state.recordPlay(minutes: 1)
                            guard saved else { return }
                            withAnimation(WMMotion.standard) { finished = true }
                            SpeechPlayer.shared.speakUI("review_done", fallback: "太棒了，复习完成！")
                        }
                    } else {
                        index += 1
                        withAnimation(WMMotion.standard) {
                            prepareOptions()
                        }
                        speakPrompt()
                    }
                }
            }
        } else {
            Task { await state.recordAttempt(wordID: target.id, correct: false, stage: 5) }
            wrongIDs.insert(option.id)
            shakeID = option.id
            SoundFX.play(SoundFX.wrong)
            Haptic.warning()
            SpeechPlayer.shared.speakUI("try_again", fallback: "再试一次。")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if shakeID == option.id { shakeID = nil }
            }
        }
    }
}

struct ShuffleShake: ViewModifier {
    let active: Bool
    @State private var offsetX: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offsetX)
            .onChange(of: active) { _, on in
                guard on else { offsetX = 0; return }
                withAnimation(.easeInOut(duration: 0.07).repeatCount(5, autoreverses: true)) { offsetX = 9 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { offsetX = 0 }
            }
    }
}
