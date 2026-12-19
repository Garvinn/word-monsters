import SwiftUI

/// 拼词/听读页面通用外壳：场景背景 + 顶部栏。
struct PlayShell<Content: View>: View {
    @Environment(AppRouter.self) private var router
    let family: WordFamily?
    let starsFilled: Int
    var starsTotal: Int = 3
    var showPause: Bool = false
    @ViewBuilder let content: (CGSize) -> Content
    @State private var showPauseDialog = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let compact = WMLayout.isPhone || size.height < 520
            ZStack {
                SceneBackground().ignoresSafeArea()
                VStack(spacing: 0) {
                    PlayTopBar(
                        familyTag: family?.tag,
                        starsTotal: starsTotal,
                        starsFilled: starsFilled,
                        showPause: showPause,
                        compact: compact,
                        onHome: { router.openHome() },
                        onLock: { router.requestGate(then: .parent) },
                        onPause: {
                            SoundFX.play(SoundFX.tap)
                            Haptic.tap()
                            withAnimation(.easeOut(duration: 0.18)) { showPauseDialog = true }
                        }
                    )
                    content(size)
                }
                if showPauseDialog {
                    PauseConfirmView(compact: compact) {
                        withAnimation(.easeOut(duration: 0.18)) { showPauseDialog = false }
                    } onRest: {
                        withAnimation(.easeOut(duration: 0.18)) { showPauseDialog = false }
                        SpeechPlayer.shared.stop()
                        if let family {
                            router.backToFamily(family.id)
                        } else {
                            router.openHome()
                        }
                    }
                    .transition(.opacity)
                    .zIndex(20)
                }
            }
        }
    }
}

/// 学习中途的暂停确认弹窗：进度会在各步骤入口实时保存。
struct PauseConfirmView: View {
    var compact = false
    let onContinue: () -> Void
    let onRest: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.38).ignoresSafeArea()
            VStack(spacing: compact ? 8 : 14) {
                MonsterAvatar(code: "teal")
                    .frame(width: compact ? 62 : 96, height: compact ? 62 : 96)
                    .floating(amplitude: 4, duration: 2.0)
                Text("要休息一下吗？")
                    .font(WMFont.rounded(compact ? 23 : 30, weight: .heavy))
                    .foregroundStyle(WMColor.orange.base)
                Text("进度会保存哦。")
                    .font(WMFont.rounded(compact ? 15 : 19, weight: .semibold))
                    .foregroundStyle(WMColor.inkSecondary)
                HStack(spacing: compact ? 10 : 16) {
                    KidButton(title: "继续学习", icon: "play.fill", palette: WMColor.green,
                              width: compact ? 140 : 180, height: compact ? 44 : 58,
                              action: onContinue)
                    KidButton(title: "先休息", icon: "pause.fill", palette: WMColor.orange,
                              width: compact ? 140 : 180, height: compact ? 44 : 58,
                              action: onRest)
                }
                .padding(.top, compact ? 2 : 6)
            }
            .padding(compact ? 16 : 30)
            .frame(maxWidth: 440)
            .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous)
                .strokeBorder(WMColor.orange.base.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                .padding(5))
            .shadow(color: .black.opacity(0.24), radius: 18, y: 9)
        }
    }
}

/// 游戏页左上角的标题 + 一句说明。
struct PlayHeading: View {
    let title: String
    let subtitle: String
    var width: CGFloat = 430
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 1 : 4) {
            Text(title)
                .font(WMFont.rounded(compact ? 25 : 38, weight: .heavy))
                .foregroundStyle(WMColor.orange.base)
                .shadow(color: .white.opacity(0.7), radius: 0, x: 0, y: 2)
            Text(subtitle)
                .font(WMFont.rounded(compact ? 15 : 17, weight: .semibold))
                .foregroundStyle(WMColor.ink.opacity(0.85))
        }
        .padding(.horizontal, compact ? 14 : 20)
        .padding(.vertical, compact ? 7 : 12)
        .frame(width: width, alignment: .leading)
        .background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .strokeBorder(WMColor.orange.base.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
    }
}

/// 右下角绿色大箭头按钮。
struct NextButton: View {
    let title: String
    var width: CGFloat = 200
    var compact = false
    let action: () -> Void

    var body: some View {
        KidButton(title: title, icon: "arrow.right", palette: WMColor.orange,
                  width: compact ? min(width, 168) : width,
                  height: compact ? 52 : 68, dashed: true, action: action)
    }
}

/// 拿到词族和单词，数据异常时不崩。
struct PlayWordContext {
    let family: WordFamily
    let word: Word
    let index: Int
    let learnedCount: Int

    init?(state: AppState, familyID: String, wordID: String) {
        guard let family = state.pack.family(id: familyID),
              let index = family.words.firstIndex(where: { $0.id == wordID }) else { return nil }
        self.family = family
        self.word = family.words[index]
        self.index = index
        self.learnedCount = family.words.filter { (state.progress[$0.id]?.status ?? 0) >= 1 }.count
    }

    /// 统一规则：1 个单词 = 1 颗星，已学过的单词点亮对应星星。
    var starsFilled: Int { min(learnedCount, family.words.count) }
    var starsTotal: Int { family.words.count }
    var nextWord: Word? {
        let next = index + 1
        return next < family.words.count ? family.words[next] : nil
    }
}
