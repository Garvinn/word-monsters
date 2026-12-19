import SwiftUI

/// 描一描：手指沿字母描写。
struct TraceAndSayView: View {
    let familyID: String
    let wordID: String

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @State private var strokes: [[CGPoint]] = []
    @State private var currentStroke: [CGPoint] = []
    @State private var didSpeak = false

    private var context: PlayWordContext? {
        PlayWordContext(state: state, familyID: familyID, wordID: wordID)
    }

    var body: some View {
        if let context {
            PlayShell(family: context.family, starsFilled: context.starsFilled, starsTotal: context.starsTotal, showPause: true) { size in
                let w = size.width
                let h = size.height
                let compact = WMLayout.isPhone || h < 480
                let controlSize: CGFloat = compact ? 56 : 78
                let labelWidth: CGFloat = compact ? 82 : 104
                ZStack {
                    VStack(alignment: .leading, spacing: 8) {
                        PlayHeading(title: "描一描", subtitle: "用手指顺着字母描一描。",
                                    width: min(w * (compact ? 0.36 : 0.36), compact ? 290 : 410),
                                    compact: compact)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, compact ? 16 : 40)
                    .padding(.top, compact ? 2 : 8)

                    // 描写纸
                    tracingPaper(word: context.word,
                                 width: min(w * (compact ? 0.46 : 0.55), compact ? 360 : 690),
                                 height: min(h * (compact ? 0.74 : 0.66), compact ? 250 : 500))
                        .position(x: w * (compact ? 0.52 : 0.52), y: h * (compact ? 0.50 : 0.52))

                    // 左侧装饰：小怪物
                    MonsterAvatar(code: context.family.monsterImage)
                        .frame(width: compact ? min(w * 0.10, 76) : min(w * 0.17, 200),
                               height: compact ? min(w * 0.10, 76) : min(w * 0.17, 200))
                        .position(x: w * (compact ? 0.075 : 0.14), y: h * (compact ? 0.42 : 0.62))
                        .floating(amplitude: 5, duration: 2.1)

                    // 底部控制：听一听 + 下一步
                    HStack(alignment: .top, spacing: compact ? 10 : 18) {
                        VStack(spacing: compact ? 4 : 6) {
                            Button {
                                Haptic.tap()
                                SoundFX.play(SoundFX.pop)
                                SpeechPlayer.shared.speakWord(context.word)
                            } label: {
                                ZStack {
                                    Circle().fill(WMColor.orange.shade).offset(y: compact ? 4 : 6)
                                    Circle().fill(WMColor.orange.base)
                                    Image(systemName: "speaker.wave.2.fill")
                                        .font(.system(size: compact ? 22 : 30, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .frame(width: controlSize, height: controlSize + 6)
                            }
                            .buttonStyle(WMPressStyle())
                            .accessibilityLabel(Text("听发音"))

                            Text("听一听")
                                .font(WMFont.rounded(compact ? 13 : 16, weight: .heavy))
                                .foregroundStyle(WMColor.orange.base)
                                .lineLimit(1)
                                .frame(width: labelWidth, height: compact ? 24 : 30)
                                .background(.white.opacity(0.9), in: Capsule())
                        }
                        .frame(width: labelWidth)

                        Spacer()

                        NextButton(title: "下一步", compact: compact) {
                            router.push(.read(familyID: familyID, wordID: wordID))
                        }
                        .padding(.top, compact ? 2 : 8)
                    }
                    .padding(.horizontal, compact ? 16 : 44)
                    .padding(.bottom, compact ? 4 : 20)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .onAppear {
                    guard !didSpeak else { return }
                    didSpeak = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        SpeechPlayer.shared.speakWord(context.word)
                    }
                }
                .task(id: "position-\(familyID)-\(wordID)-5") {
                    await state.saveLearningPosition(familyID: familyID, wordID: wordID, stage: 5)
                }
            }
        } else {
            Text("找不到这个单词")
        }
    }

    private func tracingPaper(word: Word, width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(WMColor.creamCard)
                .overlay {
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .strokeBorder(WMColor.outline.opacity(0.75), style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
                        .padding(7)
                }
                .shadow(color: .black.opacity(0.16), radius: 14, y: 8)

            // 字母底稿（长单词/短语自动缩放，只描字母）
            let letters = Array(word.letters)
            let count = max(1, letters.count)
            let spacing: CGFloat = count > 7 ? 4 : (count > 5 ? 7 : 12)
            let fitted = min(width * 0.29, height * 0.58, (width - 72 - spacing * CGFloat(count - 1)) / CGFloat(count) * 1.25)
            HStack(spacing: spacing) {
                ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                    // 小写 a 使用儿童手写体（单层 a），与中国汉语拼音“a”的写法一致
                    let glyphFont: Font = letter == "a"
                        ? .custom("ChalkboardSE-Bold", size: max(24, fitted))
                        : WMFont.rounded(max(24, fitted), weight: .heavy)
                    Text(String(letter))
                        .font(glyphFont)
                        .foregroundStyle(WMColor.orange.base.opacity(0.18))
                        .overlay {
                            Text(String(letter))
                                .font(glyphFont)
                                .foregroundStyle(.clear)
                                .overlay {
                                    Text(String(letter))
                                        .font(glyphFont)
                                        .foregroundStyle(WMColor.orange.base.opacity(0.25))
                                        .blendMode(.destinationOver)
                                }
                        }
                        .minimumScaleFactor(0.5)
                }
            }
            .padding(.horizontal, 24)

            // 手指笔迹
            Canvas { ctx, _ in
                for stroke in strokes + [currentStroke] where !stroke.isEmpty {
                    var path = Path()
                    path.move(to: stroke[0])
                    for point in stroke.dropFirst() { path.addLine(to: point) }
                    if stroke.count == 1 {
                        path.addEllipse(in: CGRect(x: stroke[0].x - 7, y: stroke[0].y - 7, width: 14, height: 14))
                    }
                    ctx.stroke(path, with: .color(WMColor.orange.base.opacity(0.82)),
                               style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if currentStroke.isEmpty {
                            currentStroke = [value.location]
                        } else {
                            currentStroke.append(value.location)
                        }
                    }
                    .onEnded { _ in
                        if !currentStroke.isEmpty {
                            strokes.append(currentStroke)
                            currentStroke = []
                        }
                    }
            )

            // 清除按钮
            VStack {
                HStack {
                    Spacer()
                    Button {
                        SoundFX.play(SoundFX.pop)
                        Haptic.tap()
                        withAnimation(.easeOut(duration: 0.2)) {
                            strokes = []
                            currentStroke = []
                        }
                    } label: {
                        Image(systemName: "eraser.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(WMColor.inkSecondary)
                            .frame(width: 46, height: 46)
                            .background(.white, in: Circle())
                            .overlay(Circle().strokeBorder(WMColor.outline.opacity(0.7), lineWidth: 1.5))
                    }
                    .buttonStyle(WMPressStyle())
                    .accessibilityLabel(Text("擦除笔迹"))
                    .padding(14)
                }
                Spacer()
                Text("\(word.spelling) · \(word.meaning)")
                    .font(WMFont.rounded(20, weight: .heavy))
                    .foregroundStyle(WMColor.inkSecondary)
                    .padding(.horizontal, 18).padding(.vertical, 7)
                    .background(.white.opacity(0.88), in: Capsule())
                    .padding(.bottom, 16)
            }
        }
        .frame(width: width, height: height)
    }
}


/// 读一读 + 喂一喂（合并）：听标准发音，大声读给小怪兽听，读完小怪兽吃掉并打勾奖励。
struct ReadAloudView: View {
    let familyID: String
    let wordID: String

    @Environment(AppState.self) private var state
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var recorder = AudioRecorder()
    @State private var didSpeak = false
    @State private var fed = false
    @State private var eatBounce = false
    @State private var checkPop = false
    @State private var showConfetti = false

    private var context: PlayWordContext? {
        PlayWordContext(state: state, familyID: familyID, wordID: wordID)
    }

    var body: some View {
        if let context {
            PlayShell(family: context.family, starsFilled: context.starsFilled, starsTotal: context.starsTotal, showPause: true) { size in
                let w = size.width
                let h = size.height
                let compact = WMLayout.isPhone || h < 480
                let controlSize: CGFloat = compact ? 54 : 76
                let labelWidth: CGFloat = compact ? 82 : 104
                let monsterSize: CGFloat = compact ? min(w * 0.16, 126) : min(w * 0.24, 280)
                ZStack {
                    VStack(alignment: .leading, spacing: 4) {
                        PlayHeading(title: "读一读",
                                    subtitle: fed ? "小怪兽吃饱啦，读得真棒！" : "大声读一遍，喂给小怪兽！",
                                    width: min(w * (compact ? 0.42 : 0.36), compact ? 340 : 430),
                                    compact: compact)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, compact ? 16 : 40)
                    .padding(.top, compact ? 2 : 8)

                    HStack(alignment: .center, spacing: compact ? 16 : 36) {
                        ZStack {
                            // 吃完后冒出的爱心和打勾奖励
                            if fed {
                                ForEach(0..<4, id: \.self) { i in
                                    Image(systemName: i.isMultiple(of: 2) ? "heart.fill" : "star.fill")
                                        .font(.system(size: compact ? 16 : 24, weight: .bold))
                                        .foregroundStyle(i.isMultiple(of: 2) ? WMColor.pink.base : WMColor.gold)
                                        .offset(x: CGFloat(i - 1) * (compact ? 22 : 34),
                                                y: eatBounce ? (compact ? -54 : -92) : (compact ? 22 : 36))
                                        .opacity(eatBounce ? 0.15 : 0.95)
                                        .animation(reduceMotion ? nil : .easeOut(duration: 1.0), value: eatBounce)
                                }
                            }

                            MonsterAvatar(code: context.family.monsterImage)
                                .frame(width: monsterSize, height: monsterSize)
                                .scaleEffect(eatBounce ? 1.15 : 1.0)
                                .rotationEffect(.degrees(eatBounce ? -7 : 0))
                                .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.5), value: eatBounce)
                                .floating(amplitude: 5, duration: 2.1)

                            if fed {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: compact ? 34 : 50, weight: .heavy))
                                    .foregroundStyle(WMColor.green.base)
                                    .background(Circle().fill(.white).padding(3))
                                    .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                                    .offset(x: monsterSize * 0.32, y: monsterSize * 0.30)
                                    .scaleEffect(checkPop ? 1 : 0.2)
                                    .opacity(checkPop ? 1 : 0)
                                    .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.55), value: checkPop)
                                    .accessibilityLabel(Text("读得真棒"))
                            }
                        }
                        .frame(width: compact ? min(w * 0.20, 150) : min(w * 0.27, 320),
                               height: compact ? min(h * 0.52, 170) : min(h * 0.56, 360))

                        DashedCard(padding: compact ? 10 : 20, fill: WMColor.paper.opacity(0.95)) {
                            HStack(spacing: compact ? 14 : 28) {
                                WordPhotoCard(word: context.word,
                                              width: compact ? min(w * 0.17, 130) : min(w * 0.23, 230),
                                              height: compact ? min(w * 0.17, 130) : min(w * 0.23, 230))
                                    .rotationEffect(.degrees(-4))
                                VStack(alignment: .leading, spacing: compact ? 4 : 8) {
                                    Text(context.word.spelling)
                                        .font(WMFont.rounded(compact ? 46 : 76, weight: .heavy))
                                        .foregroundStyle(WMColor.orange.base)
                                        .minimumScaleFactor(0.5)
                                        .lineLimit(1)
                                        .shadow(color: WMColor.orange.shade.opacity(0.35), radius: 0, x: 0, y: 5)
                                    Text(context.word.meaning)
                                        .font(WMFont.rounded(compact ? 16 : 24, weight: .bold))
                                        .foregroundStyle(WMColor.inkSecondary)
                                    Button {
                                        Haptic.tap()
                                        SoundFX.play(SoundFX.pop)
                                        SpeechPlayer.shared.speakWord(context.word, slow: true)
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "tortoise.fill")
                                            Text("听慢一点")
                                        }
                                        .font(WMFont.rounded(compact ? 14 : 18, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, compact ? 12 : 16)
                                        .padding(.vertical, compact ? 6 : 8)
                                        .background(WMColor.green.base, in: Capsule())
                                    }
                                    .buttonStyle(WMPressStyle())
                                }
                            }
                        }
                    }
                    .padding(.horizontal, compact ? 16 : 40)
                    .padding(.top, compact ? 2 : 18)
                    .padding(.bottom, compact ? 56 : 60)
                    .frame(maxWidth: min(w * (compact ? 0.8 : 0.72), compact ? 700 : 920),
                           maxHeight: .infinity, alignment: .center)

                    HStack(alignment: .top, spacing: compact ? 12 : 20) {
                        VStack(spacing: compact ? 4 : 6) {
                            Button {
                                Haptic.tap()
                                SoundFX.play(SoundFX.pop)
                                SpeechPlayer.shared.speakWord(context.word)
                            } label: {
                                ZStack {
                                    Circle().fill(WMColor.orange.shade).offset(y: compact ? 4 : 6)
                                    Circle().fill(WMColor.orange.base)
                                    Image(systemName: "speaker.wave.2.fill")
                                        .font(.system(size: compact ? 21 : 29, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .frame(width: controlSize, height: controlSize + 6)
                            }
                            .buttonStyle(WMPressStyle())
                            .accessibilityLabel(Text("听一听"))

                            Text("听一听")
                                .font(WMFont.rounded(compact ? 13 : 16, weight: .heavy))
                                .foregroundStyle(WMColor.orange.base)
                                .lineLimit(1)
                                .frame(width: labelWidth, height: compact ? 24 : 30)
                                .background(.white.opacity(0.9), in: Capsule())
                        }
                        .frame(width: labelWidth)

                        VStack(spacing: compact ? 4 : 6) {
                            Button {
                                Haptic.tap()
                                let wasRecording = recorder.isRecording
                                if !wasRecording {
                                    fed = false
                                    checkPop = false
                                    eatBounce = false
                                    showConfetti = false
                                }
                                Task {
                                    await recorder.toggle()
                                    if wasRecording && !recorder.isRecording {
                                        feedReward()
                                    }
                                }
                            } label: {
                                ZStack {
                                    Circle().fill(WMColor.purple.shade).offset(y: compact ? 4 : 6)
                                    Circle().fill(WMColor.purple.base)
                                    Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                                        .font(.system(size: compact ? 21 : 29, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .frame(width: controlSize, height: controlSize + 6)
                                .overlay {
                                    if recorder.isRecording {
                                        Circle()
                                            .stroke(WMColor.pink.base.opacity(0.45), lineWidth: 5)
                                            .frame(width: controlSize, height: controlSize)
                                            .scaleEffect(recorder.isRecording ? 1.2 : 1)
                                            .opacity(recorder.isRecording ? 0 : 1)
                                            .animation(.easeOut(duration: 1).repeatForever(autoreverses: false), value: recorder.isRecording)
                                            .allowsHitTesting(false)
                                    }
                                }
                            }
                            .buttonStyle(WMPressStyle())
                            .accessibilityLabel(Text(recorder.isRecording ? "停止录音" : "读一读"))

                            Text(recorder.isRecording ? "正在听…" : (fed ? "再读一遍" : "读一读"))
                                .font(WMFont.rounded(compact ? 13 : 16, weight: .heavy))
                                .foregroundStyle(WMColor.purple.base)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(width: labelWidth, height: compact ? 24 : 30)
                                .background(.white.opacity(0.9), in: Capsule())
                        }
                        .frame(width: labelWidth)

                        Spacer()

                        NextButton(title: context.nextWord == nil ? "完成" : "下一步", compact: compact) {
                            recorder.stop()
                            SpeechPlayer.shared.stop()
                            if let next = context.nextWord {
                                router.push(.look(familyID: familyID, wordID: next.id))
                            } else {
                                router.push(.complete(familyID: familyID))
                            }
                        }
                        .padding(.top, compact ? 2 : 8)
                    }
                    .padding(.horizontal, compact ? 16 : 44)
                    .padding(.bottom, compact ? 4 : 20)
                    .frame(maxHeight: .infinity, alignment: .bottom)

                    if showConfetti {
                        ConfettiView()
                            .allowsHitTesting(false)
                            .transition(.opacity)
                            .zIndex(4)
                    }
                }
                .onAppear {
                    guard !didSpeak else { return }
                    didSpeak = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        SpeechPlayer.shared.speakWord(context.word)
                    }
                }
                .onDisappear {
                    recorder.stop()
                    SpeechPlayer.shared.stop()
                }
                .task(id: "position-\(familyID)-\(wordID)-6") {
                    await state.saveLearningPosition(familyID: familyID, wordID: wordID, stage: 6)
                }
            }
        } else {
            Text("找不到这个单词")
        }
    }

    /// 读完一遍：小怪兽吃掉单词、打勾并撒花奖励。
    private func feedReward() {
        guard !fed else { return }
        withAnimation(.easeIn(duration: 0.15)) {
            fed = true
            showConfetti = true
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) {
            eatBounce = true
            checkPop = true
        }
        SoundFX.play(SoundFX.success)
        Haptic.success()
        SpeechPlayer.shared.speakUI("great_job", fallback: "读得真棒！小怪兽吃饱啦！", delay: 0.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) { eatBounce = false }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation(.easeOut(duration: 0.3)) { showConfetti = false }
        }
    }
}
