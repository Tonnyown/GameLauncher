import SwiftUI

/// 窗口尺寸量測用
struct WindowSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}


/// 上方焦點面板：最多兩格並排，最大寬度 900，置中；封面完整顯示、背景模糊補滿
struct FocusPanel: View {
    let games: [GameItem]
    let height: CGFloat
    let canGoBack: Bool
    let onPrev: () -> Void
    let onNext: () -> Void
    let onFocus: (UUID) -> Void
    let onEdit: (GameItem) -> Void

    private let maxPanelWidth: CGFloat = 1200

    var body: some View {
        HStack(spacing: 0) {
            navButton("chevron.left", enabled: canGoBack, action: onPrev)
                .frame(maxHeight: .infinity)

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ForEach(games) { game in
                    FocusCell(game: game,
                              height: height,
                              onFocus: { onFocus(game.id) },
                              onEdit: { onEdit(game) })
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: maxPanelWidth)

            Spacer(minLength: 0)

            navButton("chevron.right", enabled: true, action: onNext)
                .frame(maxHeight: .infinity)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
    }
    

    private func navButton(_ name: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 64)
                .background(.black.opacity(enabled ? 0.5 : 0.25), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// 單一格：背景為同一張圖的模糊放大版（補滿），前景為完整比例的封面
struct FocusCell: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject var store: GameStore

    let game: GameItem
    let height: CGFloat
    let onFocus: () -> Void
    let onEdit: () -> Void

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // 底層：模糊補底
            background

            // 中層：完整比例的封面，不裁切
            foreground
                .padding(.bottom, 0)

            // 下方漸層與文字
            LinearGradient(colors: [.clear, .black.opacity(0.8)],
                           startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)

            info
                .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.3), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .onTapGesture { onFocus() }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(game.name)
                .font(.system(size: settings.nameSize + 2, weight: .bold))
                .lineLimit(1)
            if let d = game.description, !d.isEmpty {
                Text(d)
                    .font(.system(size: settings.descSize))
                    .lineLimit(2)
            }
            HStack(spacing: 8) {
                if game.hasApp && !game.isLocked {
                    Button("APP") { store.launchApp(id: game.id) }
                        .buttonStyle(.borderedProminent).tint(.indigo)
                }
                #if FULL_VERSION
                if game.hasEXE && !game.isLocked {
                    Button("EXE") { store.launchEXE(id: game.id) }
                        .buttonStyle(.borderedProminent).tint(.blue)
                }
                #endif
                Button { onEdit() } label: {
                    Image(systemName: game.isLocked ? "lock.fill" : "pencil")
                }
                .buttonStyle(.bordered)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 底層：同圖 fill + 模糊 + 壓暗，只用來補空白
    @ViewBuilder
    private var background: some View {
        if let img = loadImage(maxPixel: 300) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .blur(radius: 18)
                .overlay(Color.black.opacity(0.35))
                .clipped()
        } else {
            Color.gray.opacity(0.2)
        }
    }

    /// 前景：完整比例顯示（scaledToFit），不裁切
    @ViewBuilder
    private var foreground: some View {
        if let img = loadImage(maxPixel: 1000) {
            Image(nsImage: img)
                .resizable()
                .scaledToFit()
        }
    }

    private func loadImage(maxPixel: CGFloat) -> NSImage? {
        guard let url = game.imageURL else { return nil }
        return ImageCache.image(at: url, maxPixel: maxPixel)
    }
}
