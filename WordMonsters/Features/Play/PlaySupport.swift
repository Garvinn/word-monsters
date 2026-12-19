import SwiftUI

/// 拼词/听读页面通用外壳：场景背景 + 顶部栏。
struct PlayShell<Content: View>: View {
    @Environment(AppRouter.self) private var router
    let family: WordFamily?
    let starsFilled: Int
    var starsTotal: Int = 3
    @ViewBuilder let content: (CGSize) -> Content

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
                        compact: compact,
                        onHome: { router.openHome() },
                        onLock: { router.requestGate(then: .parent) }
                    )
                    content(size)
                }
            }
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
