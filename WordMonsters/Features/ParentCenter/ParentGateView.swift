import SwiftUI

/// 11 · Parent Gate：用一道加法题挡住孩子，进入家长中心。
struct ParentGateView: View {
    let onPass: () -> Void
    let onCancel: () -> Void

    @State private var challenge = ParentChallenge.random()
    @State private var answer = ""
    @State private var shake = false
    @State private var attempts = 0

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let compact = WMLayout.isPhone || h < 520
            ZStack {
                SceneBackground().ignoresSafeArea()
                Color(hex: 0x2B2350).opacity(0.32).ignoresSafeArea()

                // 顶部锁标识
                HStack {
                    Image(systemName: "lock.fill")
                        .font(.system(size: compact ? 18 : 26, weight: .bold))
                        .foregroundStyle(WMColor.orange.base)
                        .frame(width: compact ? 40 : 60, height: compact ? 40 : 60)
                        .background(.white.opacity(0.9), in: Circle())
                        .overlay(Circle().strokeBorder(WMColor.orange.base.opacity(0.4), lineWidth: 2))
                    Spacer()
                }
                .padding(.horizontal, compact ? 12 : 30)
                .padding(.top, compact ? 4 : 18)
                .frame(maxHeight: .infinity, alignment: .top)

                let keySide: CGFloat = compact ? 52 : 78
                let keyHeight: CGFloat = compact ? 40 : 68
                let keyGap: CGFloat = compact ? 8 : 14
                let rowGap: CGFloat = compact ? 5 : 12
                VStack(spacing: compact ? 4 : 10) {
                    OutlinedText(text: "家长专用",
                                 font: WMFont.rounded(compact ? 25 : 40, weight: .heavy),
                                 color: WMColor.orange.base, width: compact ? 2 : 3)
                    Text("算出答案后进入家长中心。")
                        .font(WMFont.rounded(compact ? 13 : 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)

                    // 题目卡片
                    DashedCard(padding: compact ? 8 : 18, dashColor: WMColor.orange.base.opacity(0.5)) {
                        HStack(spacing: compact ? 12 : 20) {
                            Text("\(challenge.left) + \(challenge.right) =")
                                .font(WMFont.rounded(compact ? 30 : 44, weight: .heavy))
                                .foregroundStyle(WMColor.orange.base)
                            ZStack {
                                RoundedRectangle(cornerRadius: compact ? 12 : 18, style: .continuous)
                                    .fill(WMColor.paperMuted)
                                    .overlay(RoundedRectangle(cornerRadius: compact ? 12 : 18, style: .continuous)
                                        .strokeBorder(WMColor.orange.base.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                                Text(answer.isEmpty ? "?" : answer)
                                    .font(WMFont.rounded(compact ? 32 : 48, weight: .heavy))
                                    .foregroundStyle(answer.isEmpty ? WMColor.inkTertiary : WMColor.orange.base)
                            }
                            .frame(width: compact ? 78 : 118, height: compact ? 56 : 86)
                        }
                    }
                    .frame(width: min(w * (compact ? 0.5 : 0.42), compact ? 360 : 480))
                    .modifier(WobbleModifier(active: shake))

                    // 数字键盘
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(keySide), spacing: keyGap), count: 3), spacing: rowGap) {
                        ForEach(1...9, id: \.self) { number in
                            keyButton(String(number), side: keySide, height: keyHeight) { append("\(number)") }
                        }
                        keyButton("⌫", side: keySide, height: keyHeight) { if !answer.isEmpty { answer.removeLast() } }
                        keyButton("0", side: keySide, height: keyHeight) { append("0") }
                        Button {
                            confirm()
                        } label: {
                            ZStack {
                                Circle().fill(WMColor.orange.shade).offset(y: compact ? 3 : 5)
                                Circle().fill(WMColor.orange.base)
                                Image(systemName: "arrow.right")
                                    .font(.system(size: compact ? 20 : 28, weight: .heavy))
                                    .foregroundStyle(.white)
                            }
                            .frame(width: keySide, height: keyHeight + (compact ? 4 : 14))
                        }
                        .buttonStyle(WMPressStyle())
                        .accessibilityLabel(Text("确认答案"))
                    }
                    .padding(.top, compact ? 0 : 6)

                    Button {
                        SoundFX.play(SoundFX.tap)
                        onCancel()
                    } label: {
                        Text("取消")
                            .font(WMFont.rounded(compact ? 15 : 19, weight: .bold))
                            .foregroundStyle(WMColor.inkSecondary)
                            .padding(.horizontal, compact ? 22 : 34).padding(.vertical, compact ? 7 : 12)
                            .background(.white.opacity(0.88), in: Capsule())
                    }
                    .buttonStyle(WMPressStyle())
                    .padding(.top, compact ? 0 : 8)
                    .accessibilityLabel(Text("取消并返回"))
                }
                .position(x: w * 0.5, y: h * (compact ? 0.52 : 0.52))
            }
        }
    }

    private func keyButton(_ label: String, side: CGFloat, height: CGFloat, action: @escaping () -> Void) -> some View {
        Button {
            SoundFX.play(SoundFX.tap)
            Haptic.tap()
            action()
        } label: {
            Text(label)
                .font(WMFont.rounded(label == "⌫" ? (side < 60 ? 17 : 24) : (side < 60 ? 22 : 32), weight: .heavy))
                .foregroundStyle(WMColor.ink)
                .frame(width: side, height: height)
                .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(WMColor.outline.opacity(0.55), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.12), radius: 4, y: 3)
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(label == "⌫" ? "删除" : label))
    }

    private func append(_ digit: String) {
        guard answer.count < 2 else { return }
        answer.append(digit)
    }

    private func confirm() {
        guard let value = Int(answer), challenge.isCorrect(value) else {
            SoundFX.play(SoundFX.wrong)
            Haptic.warning()
            shake = true
            answer = ""
            attempts += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                shake = false
                if attempts >= 2 {
                    challenge = ParentChallenge.random()
                    attempts = 0
                }
            }
            return
        }
        SoundFX.play(SoundFX.success)
        Haptic.success()
        onPass()
    }
}
