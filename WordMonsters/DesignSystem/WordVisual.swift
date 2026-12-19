import SwiftUI
import UIKit

/// 单词图片：优先加载服务器/数据库配置的图片，失败时回退本地资源或 emoji。
struct WordVisual: View {
    let word: Word
    var size: CGFloat = 150

    var body: some View {
        Group {
            if let url = word.imageURL {
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .transition(.opacity)
                    case .failure:
                        fallback
                    case .empty:
                        ZStack {
                            RoundedRectangle(cornerRadius: min(28, size * 0.18), style: .continuous)
                                .fill(WMColor.paper.opacity(0.7))
                            ProgressView()
                                .tint(WMColor.orange.base)
                        }
                    @unknown default:
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(Text(word.spelling))
    }

    @ViewBuilder
    private var fallback: some View {
        if !word.image.isEmpty, UIImage(named: word.image) != nil {
            Image(word.image)
                .resizable()
                .scaledToFit()
        } else if let emoji = word.emoji, !emoji.isEmpty {
            Text(emoji)
                .font(.system(size: size * 0.72))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        } else {
            Image(systemName: "photo.fill")
                .font(.system(size: size * 0.34))
                .foregroundStyle(WMColor.outline)
        }
    }
}

/// 单词小卡片（照片卡）：白底 + 虚线内框 + 投影。
struct WordPhotoCard: View {
    let word: Word
    var width: CGFloat = 170
    var height: CGFloat = 170
    var isHighlighted: Bool = false

    var body: some View {
        WordVisual(word: word, size: min(width, height) * 0.72)
            .frame(width: width, height: height)
            .background(WMColor.creamCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isHighlighted ? WMColor.orange.base : WMColor.outline.opacity(0.55),
                                  style: StrokeStyle(lineWidth: isHighlighted ? 3 : 1.5, dash: isHighlighted ? [] : [6, 5]))
                    .padding(6)
            }
            .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
    }
}

/// 舞台组件：stage_theater 背景 + 角色叠加。
struct TheaterStage<Content: View>: View {
    var width: CGFloat
    var height: CGFloat
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Image("stage_theater")
                .resizable()
                .scaledToFit()
                .frame(width: width, height: height)
            content()
                .frame(width: width * 0.56, height: height * 0.5)
                .offset(y: height * 0.035)
        }
        .frame(width: width, height: height)
    }
}

/// 小组件的呼吸浮动效果。
struct FloatingModifier: ViewModifier {
    var amplitude: CGFloat = 5
    var duration: Double = 2.4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .offset(y: up ? -amplitude : amplitude)
            .animation(reduceMotion ? nil : .easeInOut(duration: duration).repeatForever(autoreverses: true), value: up)
            .onAppear { up = true }
    }
}

extension View {
    func floating(amplitude: CGFloat = 5, duration: Double = 2.4) -> some View {
        modifier(FloatingModifier(amplitude: amplitude, duration: duration))
    }
}
