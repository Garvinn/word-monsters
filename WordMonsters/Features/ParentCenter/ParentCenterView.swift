import SwiftUI

enum ParentSection: String, CaseIterable, Identifiable {
    case overview = "概览"
    case words = "单词表"
    case time = "时长限制"
    case account = "账号与登录"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .overview: return "chart.bar.fill"
        case .words: return "text.book.closed.fill"
        case .time: return "clock.fill"
        case .account: return "person.crop.circle.fill"
        }
    }
}

enum ParentAlert: String, Identifiable {
    case logout, deleteAccount, resetProgress

    var id: String { rawValue }

    var title: String {
        switch self {
        case .logout: return "退出登录？"
        case .deleteAccount: return "注销账号？"
        case .resetProgress: return "重置学习进度？"
        }
    }

    var message: String {
        switch self {
        case .logout: return "退出后需要重新输入手机号和密码登录。"
        case .deleteAccount: return "账号信息和云端学习数据都会被永久清除，且无法恢复。"
        case .resetProgress: return "云端已学单词、怪物收藏和学习时长都会被清空，且无法恢复。"
        }
    }

    var confirm: String {
        switch self {
        case .logout: return "退出登录"
        case .deleteAccount: return "确认注销"
        case .resetProgress: return "确认重置"
        }
    }
}

/// 12 · Parent Center：家长中心，默认中文界面。
struct ParentCenterView: View {
    @Environment(AppState.self) private var state
    @Environment(AuthStore.self) private var auth
    @Environment(AppRouter.self) private var router
    @State private var section: ParentSection = .overview
    @State private var alert: ParentAlert?
    @State private var showAbout = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack {
                LinearGradient(colors: [Color(hex: 0xFFF8EC), Color(hex: 0xF6F4EF)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar
                    HStack(alignment: .top, spacing: 0) {
                        sidebar
                            .frame(width: WMLayout.isPhone ? 132 : min(w * 0.2, 236))
                        Divider().overlay(WMColor.outline.opacity(0.6))
                        content
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .alert(item: $alert) { item in
            Alert(
                title: Text(item.title),
                message: Text(item.message),
                primaryButton: .destructive(Text(item.confirm)) { perform(item) },
                secondaryButton: .cancel(Text("取消"))
            )
        }
        .alert("关于 Word Monsters", isPresented: $showAbout) {
            Button("好", role: .cancel) {}
        } message: {
            Text("版本 1.0.0\n儿童英语自然拼读启蒙应用\n反馈邮箱：hello@awen.life")
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        let compact = WMLayout.isPhone
        return HStack(spacing: compact ? 8 : 14) {
            SceneRoundButton(icon: "house.fill", diameter: compact ? 38 : 46, accessibility: "返回首页") {
                router.openHome()
            }
            Text("家长中心")
                .font(compact ? WMFont.adult(21, weight: .bold) : WMFont.adultTitle)
                .foregroundStyle(WMColor.ink)
            if !compact {
                Text("仅限家长使用")
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.orange.base)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(WMColor.orange.base.opacity(0.12), in: Capsule())
            }
            Spacer()
            if let child = state.child {
                HStack(spacing: compact ? 5 : 8) {
                    MonsterAvatar(code: child.avatar)
                        .frame(width: compact ? 26 : 34, height: compact ? 26 : 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(child.displayName)
                            .font(compact ? WMFont.adult(13, weight: .semibold) : WMFont.adultHeadline)
                            .foregroundStyle(WMColor.ink)
                            .lineLimit(1)
                        Text("\(child.age)岁")
                            .font(WMFont.adultCaption)
                            .foregroundStyle(WMColor.inkTertiary)
                    }
                }
                .padding(.horizontal, compact ? 8 : 12).padding(.vertical, compact ? 4 : 6)
                .background(WMColor.paper, in: Capsule())
                .overlay(Capsule().strokeBorder(WMColor.outline.opacity(0.5), lineWidth: 1))
            }
        }
        .padding(.horizontal, WMLayout.isPhone ? 10 : 26)
        .padding(.top, WMLayout.isPhone ? 10 : 16)
        .padding(.bottom, WMLayout.isPhone ? 5 : 12)
        .background(WMColor.paper.opacity(0.85))
        .overlay(alignment: .bottom) { Divider().overlay(WMColor.outline.opacity(0.5)) }
    }

    private var sidebar: some View {
        let compact = WMLayout.isPhone
        return VStack(alignment: .leading, spacing: compact ? 3 : 8) {
            BrandLogo(size: compact ? 15 : 24)
                .padding(.horizontal, compact ? 8 : 14)
                .padding(.top, compact ? 8 : 18)
                .padding(.bottom, compact ? 4 : 10)
            ForEach(ParentSection.allCases) { item in
                Button {
                    SoundFX.play(SoundFX.tap)
                    Haptic.tap()
                    withAnimation(WMMotion.quick) { section = item }
                } label: {
                    HStack(spacing: compact ? 6 : 10) {
                        Image(systemName: item.icon)
                            .font(.system(size: compact ? 13 : 16, weight: .semibold))
                            .frame(width: compact ? 18 : 22)
                        Text(item.rawValue)
                            .font(WMFont.adult(compact ? 12 : 15, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer()
                    }
                    .foregroundStyle(section == item ? WMColor.orange.base : WMColor.inkSecondary)
                    .padding(.horizontal, compact ? 7 : 14)
                    .frame(maxWidth: .infinity, minHeight: compact ? 36 : 48, alignment: .leading)
                    .background(section == item ? WMColor.orange.base.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(alignment: .leading) {
                        if section == item {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(WMColor.orange.base)
                                .frame(width: 4, height: 24)
                                .offset(x: -1)
                        }
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(section == item ? .isSelected : [])
            }
            Spacer()
            Button {
                showAbout = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                    Text("关于与支持")
                    Spacer()
                }
                .font(WMFont.adult(compact ? 10 : 12, weight: .regular))
                .foregroundStyle(WMColor.inkTertiary)
                .padding(.horizontal, compact ? 7 : 14)
                .frame(height: compact ? 30 : 44)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            .buttonStyle(.plain)
            .padding(.bottom, compact ? 4 : 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(WMColor.paper)
    }

    @ViewBuilder
    private var content: some View {
        switch section {
        case .overview: overviewTab
        case .words: wordsTab
        case .time: timeTab
        case .account: accountTab
        }
    }

    // MARK: Overview

    private var overviewTab: some View {
        let compact = WMLayout.isPhone
        return ScrollView {
            VStack(alignment: .leading, spacing: compact ? 10 : 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("概览")
                        .font(WMFont.adult(compact ? 20 : 28, weight: .bold))
                        .foregroundStyle(WMColor.ink)
                    Text("陪孩子每天进步一点点。")
                        .font(compact ? WMFont.adult(12, weight: .regular) : WMFont.adultBody)
                        .foregroundStyle(WMColor.inkSecondary)
                }

                if compact {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        statCard("已学单词", "\(state.learnedWordCount) / \(state.totalWordCount)", icon: "book.fill", color: WMColor.orange.base)
                        statCard("已掌握", "\(state.masteredWordCount)", icon: "checkmark.seal.fill", color: WMColor.green.base)
                        statCard("本周总时长", "\(state.minutesThisWeek) 分钟", icon: "clock.fill", color: WMColor.teal.base)
                        statCard("今日已学", "\(state.todayMinutes) 分钟", icon: "flame.fill", color: WMColor.pink.base)
                    }
                } else {
                    HStack(spacing: 14) {
                        statCard("已学单词", "\(state.learnedWordCount) / \(state.totalWordCount)", icon: "book.fill", color: WMColor.orange.base)
                        statCard("已掌握", "\(state.masteredWordCount)", icon: "checkmark.seal.fill", color: WMColor.green.base)
                        statCard("本周总时长", "\(state.minutesThisWeek) 分钟", icon: "clock.fill", color: WMColor.teal.base)
                        statCard("今日已学", "\(state.todayMinutes) 分钟", icon: "flame.fill", color: WMColor.pink.base)
                    }
                }

                HStack(alignment: .top, spacing: compact ? 8 : 16) {
                    // 本周柱状图
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("本周学习时长")
                                .font(WMFont.adultHeadline)
                                .foregroundStyle(WMColor.ink)
                            Spacer()
                            Text("分钟 / 天")
                                .font(WMFont.adultCaption)
                                .foregroundStyle(WMColor.inkTertiary)
                        }
                        weeklyChart
                    }
                    .padding(compact ? 10 : 18)
                    .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))

                    todayCard
                }

                // 快捷设置
                HStack(spacing: 14) {
                    Button {
                        if let child = state.child { router.push(.profile) }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "person.crop.circle").font(.system(size: 20))
                            VStack(alignment: .leading, spacing: 1) {
                                Text("孩子档案").font(WMFont.adult( 15, weight: .semibold))
                                Text(state.child?.displayName ?? "未创建")
                                    .font(WMFont.adultCaption)
                                    .foregroundStyle(WMColor.inkTertiary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(WMColor.inkTertiary)
                        }
                        .foregroundStyle(WMColor.ink)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        section = .time
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "clock").font(.system(size: 20))
                            VStack(alignment: .leading, spacing: 1) {
                                Text("时长限制").font(WMFont.adult( 15, weight: .semibold))
                                Text("每日 \(state.dailyLimitMinutes) 分钟")
                                    .font(WMFont.adultCaption)
                                    .foregroundStyle(WMColor.inkTertiary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(WMColor.inkTertiary)
                        }
                        .foregroundStyle(WMColor.ink)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(WMLayout.isPhone ? 12 : 26)
        }
        .refreshable { await state.refreshState() }
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("今日学习")
                .font(WMFont.adultHeadline)
                .foregroundStyle(WMColor.ink)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(state.todayMinutes)")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(WMColor.orange.base)
                Text("/ \(state.dailyLimitMinutes) 分钟")
                    .font(WMFont.adultBody)
                    .foregroundStyle(WMColor.inkSecondary)
            }
            ProgressView(value: todayProgress, total: dailyTotal)
                .tint(WMColor.orange.base)
                .scaleEffect(x: 1, y: 1.6)
            Text(state.isTimeLimitReached ? "已达到今日时长上限，孩子在休息中。" : "距离今日上限还有 \(max(0, state.dailyLimitMinutes - state.todayMinutes)) 分钟。")
                .font(WMFont.adultCaption)
                .foregroundStyle(WMColor.inkSecondary)
            Divider()
            HStack {
                Text("已学单词")
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.inkSecondary)
                Spacer()
                Text("\(state.learnedWordCount) 个")
                    .font(WMFont.adultCaption.weight(.semibold))
                    .foregroundStyle(WMColor.ink)
            }
            learnedPreview
            Spacer(minLength: 0)
        }
        .padding(WMLayout.isPhone ? 10 : 18)
        .frame(width: WMLayout.isPhone ? nil : 280)
        .frame(maxWidth: WMLayout.isPhone ? .infinity : nil)
        .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))
    }

    private var todayProgress: Double {
        min(Double(state.todayMinutes), dailyTotal)
    }

    private var dailyTotal: Double {
        Double(max(state.dailyLimitMinutes, 1))
    }

    @ViewBuilder
    private var learnedPreview: some View {
        if state.learnedWordCount == 0 {
            Text("还没有学习记录，去首页选一个词族开始吧。")
                .font(WMFont.adultCaption)
                .foregroundStyle(WMColor.inkTertiary)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(learnedWords) { word in
                    learnedRow(word)
                }
            }
        }
    }

    private var learnedWords: [Word] {
        Array(state.pack.allWords.filter { (state.progress[$0.id]?.status ?? 0) >= 1 }.prefix(3))
    }

    private func learnedRow(_ word: Word) -> some View {
        let status = state.progress[word.id]?.status ?? 0
        return HStack(spacing: 8) {
            Circle().fill(WMColor.orange.base.opacity(0.25)).frame(width: 8, height: 8)
            Text(word.spelling)
                .font(WMFont.adult(14, weight: .semibold))
                .foregroundStyle(WMColor.ink)
            Text(word.meaning)
                .font(WMFont.adultCaption)
                .foregroundStyle(WMColor.inkTertiary)
            Spacer()
            Text(status == 2 ? "已掌握" : "学习中")
                .font(WMFont.adult(11, weight: .semibold))
                .foregroundStyle(status == 2 ? WMColor.green.shade : WMColor.orange.shade)
        }
    }

    private func statCard(_ title: String, _ value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.inkSecondary)
                Text(value)
                    .font(WMFont.adult( 20, weight: .bold))
                    .foregroundStyle(WMColor.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))
    }

    private var weeklyChart: some View {
        let values = state.weeklyMinutes
        let maxValue = max(values.max() ?? 0, Double(state.dailyLimitMinutes), 10)
        let labels = ["一", "二", "三", "四", "五", "六", "日"]
        let todayIndex = todayWeekIndex()
        return VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 6) {
                        Text(values[i] > 0 ? "\(Int(values[i]))" : "")
                            .font(WMFont.adult(11, weight: .semibold))
                            .foregroundStyle(WMColor.inkSecondary)
                            .frame(height: 14)
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(i == todayIndex ? WMColor.orange.base : WMColor.teal.base.opacity(0.55))
                            .frame(height: max(6, CGFloat(values[i] / maxValue) * 110))
                            .frame(maxHeight: 110, alignment: .bottom)
                        Text(labels[i])
                            .font(WMFont.adult( 12, weight: i == todayIndex ? .bold : .regular))
                            .foregroundStyle(i == todayIndex ? WMColor.orange.base : WMColor.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 150, alignment: .bottom)
            Divider()
            HStack {
                Text("最高 \(Int(values.max() ?? 0)) 分钟")
                Spacer()
                Text("总计 \(state.minutesThisWeek) 分钟")
            }
            .font(WMFont.adultCaption)
            .foregroundStyle(WMColor.inkTertiary)
        }
    }

    private func todayWeekIndex() -> Int {
        let weekday = DayHelper.calendar.component(.weekday, from: Date())
        return (weekday + 5) % 7
    }

    // MARK: Words

    @State private var searchText = ""
    @State private var filter: WordFilter = .all

    private enum WordFilter: String, CaseIterable, Identifiable {
        case all = "全部"
        case learning = "学习中"
        case mastered = "已掌握"
        var id: String { rawValue }
    }

    private var wordsTab: some View {
        let filtered = state.pack.allWords.filter { word in
            let matchText = searchText.isEmpty
                || word.spelling.localizedCaseInsensitiveContains(searchText)
                || word.meaning.localizedCaseInsensitiveContains(searchText)
            let progress = state.progress[word.id]?.status ?? 0
            let matchFilter: Bool
            switch filter {
            case .all: matchFilter = true
            case .learning: matchFilter = progress == 1
            case .mastered: matchFilter = progress == 2
            }
            return matchText && matchFilter
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("单词表")
                    .font(WMFont.adult(28, weight: .bold))
                    .foregroundStyle(WMColor.ink)
                Text("共 \(state.totalWordCount) 个单词，已学 \(state.learnedWordCount) 个，已掌握 \(state.masteredWordCount) 个。")
                    .font(WMFont.adultBody)
                    .foregroundStyle(WMColor.inkSecondary)

                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(WMColor.inkTertiary)
                        TextField("搜索单词或中文意思", text: $searchText)
                            .font(WMFont.adultBody)
                            .foregroundStyle(WMColor.ink)
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: 360, minHeight: 44)
                    .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(WMColor.outline.opacity(0.5), lineWidth: 1))

                    Picker("筛选", selection: $filter) {
                        ForEach(WordFilter.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 280)
                }

                LazyVStack(spacing: 8) {
                    ForEach(filtered) { word in
                        wordRow(word)
                    }
                    if filtered.isEmpty {
                        Text("没有找到匹配的单词")
                            .font(WMFont.adultBody)
                            .foregroundStyle(WMColor.inkTertiary)
                            .padding(.vertical, 40)
                    }
                }
            }
            .padding(WMLayout.isPhone ? 12 : 26)
        }
        .refreshable { await state.refreshState() }
    }

    private func wordRow(_ word: Word) -> some View {
        let progress = state.progress[word.id]
        let status = progress?.status ?? 0
        return HStack(spacing: 14) {
            WordVisual(word: word, size: 44)
                .frame(width: 48, height: 48)
                .background(WMColor.paperMuted, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(word.spelling)
                        .font(WMFont.adult( 17, weight: .semibold))
                        .foregroundStyle(WMColor.ink)
                    Text(word.meaning)
                        .font(WMFont.adult(14))
                        .foregroundStyle(WMColor.inkSecondary)
                }
                HStack(spacing: 6) {
                    Text(status == 2 ? "已掌握" : (status == 1 ? "学习中" : "未开始"))
                        .font(WMFont.adult(11, weight: .semibold))
                        .foregroundStyle(status == 2 ? WMColor.green.shade : (status == 1 ? WMColor.orange.shade : WMColor.inkTertiary))
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background((status == 2 ? WMColor.green.base : (status == 1 ? WMColor.orange.base : WMColor.outline)).opacity(0.14), in: Capsule())
                    Text("掌握度 \(progress?.masteryScore ?? 0)%")
                        .font(WMFont.adult(11))
                        .foregroundStyle(WMColor.inkTertiary)
                }
            }
            Spacer()
            ZStack(alignment: .leading) {
                Capsule().fill(WMColor.paperMuted).frame(width: 110, height: 6)
                Capsule().fill(WMColor.orange.base).frame(width: CGFloat(progress?.masteryScore ?? 0) / 100 * 110, height: 6)
            }
            Button {
                SpeechPlayer.shared.speakWord(word)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WMColor.orange.base)
                    .frame(width: 36, height: 36)
                    .background(WMColor.orange.base.opacity(0.1), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("播放 \(word.spelling) 的发音"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(WMColor.outline.opacity(0.35), lineWidth: 1))
    }

    // MARK: Time

    private var timeTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("时长限制")
                    .font(WMFont.adult(28, weight: .bold))
                    .foregroundStyle(WMColor.ink)
                Text("达到每日时长后，孩子会看到“该休息啦”，需要家长在这里调整上限才能继续。")
                    .font(WMFont.adultBody)
                    .foregroundStyle(WMColor.inkSecondary)

                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("每日上限")
                            .font(WMFont.adultHeadline)
                            .foregroundStyle(WMColor.ink)
                        Spacer()
                        Text("\(state.dailyLimitMinutes) 分钟")
                            .font(WMFont.adult( 26, weight: .bold))
                            .foregroundStyle(WMColor.orange.base)
                    }
                    Slider(value: Binding(
                        get: { Double(state.dailyLimitMinutes) },
                        set: { newValue in
                            state.dailyLimitMinutes = Int(newValue.rounded())
                        }
                    ), in: 5...30, step: 5, onEditingChanged: { editing in
                        if !editing {
                            let value = state.dailyLimitMinutes
                            Task { await state.updateDailyLimit(value) }
                        }
                    })
                    .tint(WMColor.orange.base)
                    HStack {
                        Text("5 分钟"); Spacer(); Text("15 分钟"); Spacer(); Text("30 分钟")
                    }
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.inkTertiary)

                    HStack(spacing: 10) {
                        ForEach([10, 15, 20, 30], id: \.self) { minutes in
                            Button {
                                SoundFX.play(SoundFX.tap)
                                state.dailyLimitMinutes = minutes
                                Task { await state.updateDailyLimit(minutes) }
                            } label: {
                                Text("\(minutes) 分钟")
                                    .font(WMFont.adult(14, weight: .semibold))
                                    .foregroundStyle(state.dailyLimitMinutes == minutes ? .white : WMColor.inkSecondary)
                                    .padding(.horizontal, 16).padding(.vertical, 9)
                                    .background(state.dailyLimitMinutes == minutes ? WMColor.orange.base : WMColor.paperMuted, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(20)
                .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("今日已使用")
                            .font(WMFont.adultHeadline)
                            .foregroundStyle(WMColor.ink)
                        Spacer()
                        Text("\(state.todayMinutes) / \(state.dailyLimitMinutes) 分钟")
                            .font(WMFont.adult( 15, weight: .semibold))
                            .foregroundStyle(WMColor.inkSecondary)
                    }
                    ProgressView(value: min(Double(state.todayMinutes), Double(max(state.dailyLimitMinutes, 1))),
                                 total: Double(max(state.dailyLimitMinutes, 1)))
                        .tint(state.isTimeLimitReached ? WMColor.red.base : WMColor.green.base)
                        .scaleEffect(x: 1, y: 1.8)
                    Text(state.isTimeLimitReached ? "今日已达到上限。" : "今日还可以使用 \(max(0, state.dailyLimitMinutes - state.todayMinutes)) 分钟。")
                        .font(WMFont.adultCaption)
                        .foregroundStyle(WMColor.inkSecondary)
                }
                .padding(20)
                .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))
            }
            .padding(WMLayout.isPhone ? 12 : 26)
        }
        .refreshable { await state.refreshState() }
    }

    // MARK: Account

    private var accountTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("账号与登录")
                    .font(WMFont.adult(28, weight: .bold))
                    .foregroundStyle(WMColor.ink)

                HStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 38))
                        .foregroundStyle(WMColor.orange.base)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("家长账号")
                            .font(WMFont.adult(16, weight: .semibold))
                            .foregroundStyle(WMColor.ink)
                        Text(auth.maskedPhone)
                            .font(WMFont.adultBody)
                            .foregroundStyle(WMColor.inkSecondary)
                    }
                    Spacer()
                    Button {
                        alert = .logout
                    } label: {
                        Text("退出登录")
                            .font(WMFont.adult(14, weight: .semibold))
                            .foregroundStyle(WMColor.error)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(WMColor.error.opacity(0.08), in: Capsule())
                            .overlay(Capsule().strokeBorder(WMColor.error.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(18)
                .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))

                // 孩子与玩法
                VStack(spacing: 0) {
                    settingRow(icon: "person.fill", title: "孩子档案", subtitle: childSubtitle, trailing: "编辑") {
                        router.push(.profile)
                    }
                    Divider().padding(.leading, 50)
                    settingRow(icon: "play.circle.fill", title: "玩法引导", subtitle: "重新观看新手引导", trailing: "播放") {
                        router.path = [.tutorial]
                    }
                    Divider().padding(.leading, 50)
                    settingRow(icon: "trash.fill", title: "重置学习进度", subtitle: "清空云端单词进度、怪物收藏和学习时长", trailing: "重置", tint: WMColor.error) {
                        alert = .resetProgress
                    }
                    Divider().padding(.leading, 50)
                    settingRow(icon: "person.crop.circle.badge.xmark", title: "注销账号", subtitle: "永久删除家长账号和云端学习数据", trailing: "注销", tint: WMColor.error) {
                        alert = .deleteAccount
                    }
                }
                .background(WMColor.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(WMColor.outline.opacity(0.4), lineWidth: 1))

                Text("学习数据保存在云端 MySQL 数据库，每个操作都会立即写入；换设备登录同一账号即可同步最新进度。下拉页面可刷新服务器最新数据。")
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.inkTertiary)
            }
            .padding(WMLayout.isPhone ? 12 : 26)
        }
        .refreshable { await state.refreshState() }
    }

    private var childSubtitle: String {
        guard let child = state.child else { return "尚未创建" }
        return "\(child.displayName) · \(child.age)岁"
    }

    private func settingRow(icon: String, title: String, subtitle: String, trailing: String, tint: Color = WMColor.inkSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(tint == WMColor.error ? WMColor.error : WMColor.orange.base)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(WMFont.adult( 15, weight: .semibold))
                        .foregroundStyle(tint == WMColor.error ? WMColor.error : WMColor.ink)
                    Text(subtitle)
                        .font(WMFont.adultCaption)
                        .foregroundStyle(WMColor.inkTertiary)
                }
                Spacer()
                Text(trailing)
                    .font(WMFont.adult( 13, weight: .semibold))
                    .foregroundStyle(WMColor.orange.base)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WMColor.inkTertiary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func perform(_ item: ParentAlert) {
        switch item {
        case .logout:
            auth.logout()
        case .deleteAccount:
            Task {
                if await state.deleteAccount() {
                    auth.logout()
                }
            }
        case .resetProgress:
            Task { await state.resetProgress() }
        }
    }
}
