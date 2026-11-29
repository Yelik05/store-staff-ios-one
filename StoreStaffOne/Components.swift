import SwiftUI

// MARK: - 设计稿组件（v1.0）

/// 首页宫格入口：渐变圆角方块 + 白色线性图标。
struct ModuleTile: View {
    let title: String
    let systemImage: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
                        .fill(color)
                        .frame(width: 46, height: 46)
                        .shadow(color: Color.black.opacity(0.10), radius: 6, x: 0, y: 3)
                    Image(systemName: systemImage)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                }
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(AppColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

/// 红色品牌页头：标题 + 副标题 + 右侧角色/操作。
struct RedPageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    let trailing: Trailing

    init(title: String, subtitle: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.ssHeadline)
                    .foregroundColor(.white)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.78))
                }
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 36)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.heroGradient.ignoresSafeArea(edges: .top))
    }
}

/// 白色浮层容器：顶部 28 圆角，向上叠加 22pt。
struct WhitePanel<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AppColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
        .padding(.top, -22)
    }
}

/// 分段胶囊：红色选中态，可带数量角标。
struct PillSegmentedControl: View {
    let options: [String]
    @Binding var selection: Int
    var counts: [Int] = []

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options.indices, id: \.self) { index in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        selection = index
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(options[index])
                            .font(.system(size: 12, weight: selection == index ? .semibold : .regular))
                        if index < counts.count && counts[index] > 0 {
                            Text("\(counts[index])")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(selection == index ? .white.opacity(0.85) : AppColor.textSecondary)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.white.opacity(selection == index ? 0.22 : 0.55), in: Capsule())
                        }
                    }
                    .foregroundColor(selection == index ? .white : AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(selection == index ? AnyShapeStyle(AppColor.brandGradient) : AnyShapeStyle(Color.clear))
                    )
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(4)
        .background(Color(light: 0xF1EFEB, dark: 0x232322), in: Capsule(style: .continuous))
    }
}

// MARK: - 轻提示

struct Flash: Equatable {
    var text: String
    var error: Bool = false
}

struct ToastBanner: View {
    let flash: Flash

    var body: some View {
        Text(flash.text)
            .font(.ssBody14)
            .foregroundColor(flash.error ? Sem.bad : AppColor.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(AppColor.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(flash.error ? Sem.bad.opacity(0.4) : AppColor.outline, lineWidth: 0.6))
            .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 4)
            .padding(.horizontal, 32)
            .padding(.bottom, 28)
    }
}

// MARK: - 状态徽章

enum BadgeKind {
    case ok, warn, info, bad, neutral

    var foreground: Color {
        switch self {
        case .ok: return Sem.ok
        case .warn: return Sem.warn
        case .info: return Sem.info
        case .bad: return Sem.bad
        case .neutral: return Sem.neutral
        }
    }

    var background: Color {
        switch self {
        case .ok: return Sem.okTint
        case .warn: return Sem.warnTint
        case .info: return Sem.infoTint
        case .bad: return Sem.badTint
        case .neutral: return Sem.neutralTint
        }
    }
}

struct StatusBadge: View {
    let text: String
    let kind: BadgeKind

    var body: some View {
        Text(text)
            .font(.ssCaption)
            .foregroundColor(kind.foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(kind.background)
            .clipShape(Capsule())
            .lineLimit(1)
    }
}

// MARK: - 空态 / 错误态 / 加载更多

struct EmptyStateView: View {
    let title: String
    var hint: String = ""

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.ssTitle4)
                .foregroundColor(AppColor.text)
                .multilineTextAlignment(.center)
            if !hint.isEmpty {
                Text(hint)
                    .font(.ssSmall)
                    .foregroundColor(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .padding(.horizontal, 24)
    }
}

struct ErrorStateView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("加载失败")
                .font(.ssTitle4)
                .foregroundColor(AppColor.onPrimaryContainer)
            Text(message)
                .font(.ssSmall)
                .foregroundColor(AppColor.onPrimaryContainer)
            Button("重试", action: onRetry)
                .font(.ssBody14)
                .foregroundColor(AppColor.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(AppColor.primaryContainer)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .padding(16)
    }
}

struct LoadMoreRow: View {
    let remaining: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("加载更多（剩余 \(remaining) 项）")
                .font(.ssBody14)
                .foregroundColor(AppColor.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}

// MARK: - 图片

func fileURL(_ key: String) -> URL? {
    let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.isEmpty { return nil }
    if value.hasPrefix("http://") || value.hasPrefix("https://") { return URL(string: value) }
    if value.hasPrefix("demo/") { return nil }
    if value.hasPrefix("uploads/") { return URL(string: AppConfig.baseURL + value) }
    return URL(string: AppConfig.baseURL + "uploads/" + value.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
}

struct RemoteImage: View {
    let key: String
    var corner: CGFloat = Radius.badge
    var contentMode: ContentMode = .fill
    var onTap: (() -> Void)?

    var body: some View {
        ZStack {
            AppColor.surfaceVariant
            if let url = fileURL(key) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: contentMode)
                    case .failure:
                        Text("图片")
                            .font(.ssCaption)
                            .foregroundColor(AppColor.textSecondary)
                    case .empty:
                        ProgressView().scaleEffect(0.6)
                    @unknown default:
                        EmptyView()
                    }
                }
            } else {
                Text("图片")
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
    }
}

struct Dot: View {
    var color: Color
    var size: CGFloat = 6

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

// MARK: - 今日排班卡

struct ShiftTodayCardView: View {
    let shift: ShiftToday?
    let dateText: String
    var onTap: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 15, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundColor(AppColor.primary)
                    .frame(width: 34, height: 34)
                    .background(AppColor.primary.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text("今日排班")
                        .font(.ssTitle4)
                        .foregroundColor(AppColor.text)
                    Text(Fmt.execDate(dateText.isEmpty ? (shift?.date ?? "") : dateText))
                        .font(.ssCaption)
                        .foregroundColor(AppColor.textSecondary)
                }
                Spacer(minLength: 0)
                if onTap != nil {
                    Text("查看")
                        .font(.ssCaption)
                        .foregroundColor(AppColor.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(AppColor.primary.opacity(0.1), in: Capsule())
                }
            }

            let segments = shift?.segments ?? []
            if segments.isEmpty {
                Text("今日暂无排班")
                    .font(.ssBody14)
                    .foregroundColor(AppColor.textSecondary)
            } else {
                ForEach(segments.indices, id: \.self) { index in
                    let segment = segments[index]
                    if index > 0 {
                        Divider().background(AppColor.outlineVariant)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(segment.startTime)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(AppColor.text)
                            Text("至 \(segment.endTime)")
                                .font(.ssCaption)
                                .foregroundColor(AppColor.textSecondary)
                        }
                        .frame(width: 64, alignment: .leading)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(segment.stationName.isEmpty ? "岗位待定" : segment.stationName)
                                .font(.ssBody)
                                .foregroundColor(AppColor.text)
                            if !segment.task.isEmpty {
                                Text(segment.task)
                                    .font(.ssSmall)
                                    .foregroundColor(AppColor.textSecondary)
                                    .lineLimit(2)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            let reminder = shift?.reminder ?? ""
            if !reminder.isEmpty {
                Divider().background(AppColor.outlineVariant)
                Text(reminder)
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
    }
}

// MARK: - 通用分组标题

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.ssTitle4)
            .foregroundColor(AppColor.text)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
