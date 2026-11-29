import SwiftUI

/// 首页（Design v1.0）：红色渐变品牌头 + 白色浮层 + 通知条 + 十宫格 + 双数据卡。
struct HomeView: View {
    @ObservedObject var model: HomeViewModel
    let unreadCount: Int
    let isAdmin: Bool
    let isSuper: Bool
    let onOpenSchedule: () -> Void
    let onOpenProfile: () -> Void
    let onOpenMessages: () -> Void
    let onOpenFeature: (String) -> Void

    @State private var dueProducts: [ExpiryRecord] = []
    @State private var healthSoon: [FoodSafetyHealthItem] = []
    @State private var notices: [NoticeInfo] = []
    @State private var noticeIndex = 0
    @State private var remindersLoaded = false

    var body: some View {
        ZStack(alignment: .top) {
            AppColor.heroGradient
                .frame(height: 380)
                .ignoresSafeArea(edges: .top)

            ScrollView {
                VStack(spacing: 0) {
                    hero
                    panel
                }
            }
            .refreshable {
                await model.load(refresh: true)
                await loadReminders()
            }
        }
        .background(AppColor.background)
        .task {
            if model.snapshot == nil {
                await model.load()
            }
            if !remindersLoaded { await loadReminders() }
        }
    }

    // MARK: 品牌头

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 14, weight: .semibold))
                Text(storeName)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .opacity(0.75)
                Spacer(minLength: 0)
                Button(action: onOpenMessages) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bell")
                            .font(.system(size: 16, weight: .medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .background(Color.white.opacity(0.18), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
                        if unreadBadge > 0 {
                            Text(unreadBadge > 99 ? "99+" : "\(unreadBadge)")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(AppColor.primary)
                                .padding(.horizontal, 4)
                                .frame(minWidth: 15, minHeight: 15)
                                .background(Color(light: 0xFFD45E, dark: 0xFFD45E))
                                .clipShape(Capsule())
                                .offset(x: 2, y: -1)
                        }
                    }
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .foregroundColor(.white)

            HStack(spacing: 8) {
                Text(isAdmin ? "今日待办" : "今日班次")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.78))
                Text(isAdmin ? "管理视角" : "员工视角")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.20), in: Capsule())
            }
            .padding(.top, 20)

            Text(heroValue)
                .font(.ssHero)
                .foregroundColor(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.top, 5)

            Text(heroSubtitle)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(.white.opacity(0.82))
                .padding(.top, 6)
                .lineLimit(1)

            HStack(spacing: 0) {
                heroStat("\(pending)", "待办任务")
                heroStat("\(overdue)", "已逾期")
                heroStat("\(unreadBadge)", "未读通知")
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 44)
    }

    private func heroStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 19, weight: .heavy))
                .foregroundColor(.white)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroValue: String {
        if isAdmin { return "\(pending) 项" }
        guard let shift = model.snapshot?.shift, let first = shift.segments.first else { return "今日休息" }
        if first.startTime.isEmpty || first.endTime.isEmpty { return "今日休息" }
        return "\(first.startTime)–\(first.endTime)"
    }

    private var heroSubtitle: String {
        if isAdmin {
            return "其中逾期 \(overdue) 项 · 点击进入审核中心处理"
        }
        guard let snapshot = model.snapshot else { return "正在同步今日安排" }
        let position = snapshot.position.isEmpty ? "门店伙伴" : snapshot.position
        if snapshot.shift?.segments.isEmpty ?? true {
            return "\(position) · 今天没有排班"
        }
        return "\(position) · 门店营业中"
    }

    // MARK: 白色浮层

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            noticeBar
            if model.loading && model.snapshot == nil {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 240)
            } else if model.snapshot == nil {
                ErrorStateView(message: model.error ?? "加载失败") {
                    Task { await model.load(refresh: true) }
                }
                .padding(.top, 20)
            } else {
                moduleGrid
                dataCards
                reminderSection
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
        .padding(.top, -22)
    }

    private var noticeBar: some View {
        Button {
            onOpenMessages()
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AppColor.brandGradient)
                        .frame(width: 30, height: 30)
                    Image(systemName: "megaphone.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(currentNoticeTitle)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Color(light: 0x5C1913, dark: 0xFFD7D2))
                        .lineLimit(1)
                        .id("notice-\(noticeIndex)")
                        .transition(.opacity)
                    if notices.count > 1 {
                        Text("公告 \(safeNoticeIndex + 1)/\(notices.count)")
                            .font(.system(size: 9))
                            .foregroundColor(AppColor.primary.opacity(0.55))
                    }
                }
                Spacer(minLength: 4)
                HStack(spacing: 3) {
                    ForEach(0..<min(notices.count, 5), id: \.self) { index in
                        Capsule()
                            .fill(index == safeNoticeIndex ? AppColor.primary : AppColor.primary.opacity(0.22))
                            .frame(width: index == safeNoticeIndex ? 10 : 4, height: 4)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(AppColor.primary.opacity(0.5))
            }
            .padding(.horizontal, 10)
            .frame(height: 46)
            .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .task(id: notices.count) {
            guard notices.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    noticeIndex = (safeNoticeIndex + 1) % notices.count
                }
            }
        }
    }

    private var safeNoticeIndex: Int {
        guard !notices.isEmpty else { return 0 }
        return noticeIndex % notices.count
    }

    private var currentNoticeTitle: String {
        guard !notices.isEmpty else { return "暂无新公告" }
        return notices[safeNoticeIndex].title
    }

    private var moduleGrid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5),
            spacing: 15
        ) {
            ForEach(modules) { item in
                ModuleTile(title: item.title, systemImage: item.icon, color: AppColor.primary) {
                    open(route: item.route)
                }
            }
        }
        .padding(.top, 16)
    }

    private var dataCards: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("待办任务")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(AppColor.text)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(AppColor.textSecondary.opacity(0.6))
                }
                statRow(color: AppColor.primary, title: "待执行", value: pending)
                statRow(color: AppColor.brandGold, title: "已逾期", value: overdue)
                statRow(color: Sem.info, title: "未读", value: unreadBadge)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: 22)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("快捷操作")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(AppColor.text)
                    Spacer()
                }
                quickRow("食安档案", "checkmark.shield")
                quickRow("效期检查", "clock")
                quickRow("健康证", "doc.text")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: 22)
        }
        .padding(.top, 14)
    }

    // MARK: 今日提醒

    private var reminderSection: some View {
        VStack(spacing: 10) {
            dueProductsCard
            healthSoonCard
        }
        .padding(.top, 14)
    }

    private var dueProductsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(AppColor.primary).frame(width: 6, height: 6)
                Text("当天到期产品")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppColor.text)
                Spacer()
                Button("查看详情") { onOpenFeature("expiry") }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(AppColor.primary)
                    .buttonStyle(.plain)
            }
            if dueProducts.isEmpty {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(Sem.ok)
                    Text("今天没有到期产品")
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
                .padding(.vertical, 2)
            } else {
                ForEach(dueProducts.prefix(3)) { item in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.materialName.isEmpty ? "未命名物料" : item.materialName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(AppColor.text)
                            Text(item.categoryName)
                                .font(.system(size: 10.5))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        Spacer(minLength: 4)
                        Text(dueTimeText(item.dueAt))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Sem.warn)
                    }
                }
                if dueProducts.count > 3 {
                    Text("共 \(dueProducts.count) 项，点击查看详情")
                        .font(.system(size: 10.5))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
        }
        .padding(14)
        .cardSurface(radius: 22)
    }

    private var healthSoonCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(AppColor.primary).frame(width: 6, height: 6)
                Text("临期健康证提醒")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppColor.text)
                Spacer()
                Button("查看详情") { onOpenFeature("health") }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(AppColor.primary)
                    .buttonStyle(.plain)
            }
            if healthSoon.isEmpty {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(Sem.ok)
                    Text("全员健康证均在有效期内")
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
                .padding(.vertical, 2)
            } else {
                ForEach(healthSoon.prefix(3)) { item in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(AppColor.text)
                            Text(healthDetail(item))
                                .font(.system(size: 10.5))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        Spacer(minLength: 4)
                        Text(healthTag(item))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(item.state == "expired" ? Sem.bad : Sem.warn)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background((item.state == "expired" ? Sem.bad : Sem.warn).opacity(0.12), in: Capsule())
                    }
                }
                if healthSoon.count > 3 {
                    Text("共 \(healthSoon.count) 人临期或过期")
                        .font(.system(size: 10.5))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
        }
        .padding(14)
        .cardSurface(radius: 22)
    }

    private func dueTimeText(_ raw: String) -> String {
        guard let space = raw.lastIndex(of: " ") else { return raw }
        return String(raw[raw.index(after: space)...])
    }

    private func healthDetail(_ item: FoodSafetyHealthItem) -> String {
        let position = item.position.isEmpty ? "员工" : item.position
        return "\(position) · 有效期至 \(item.expiry)"
    }

    private func healthTag(_ item: FoodSafetyHealthItem) -> String {
        if item.state == "expired" { return "已过期" }
        if let days = item.days { return "剩 \(days) 天" }
        return "即将到期"
    }

    private func loadReminders() async {
        async let dueTask = try? await ExpiryRepository.dueList(date: Fmt.today())
        // 超管需用核验列表，普通健康证公示列表不含完整全员状态。
        async let healthTask = try? await (isSuper
            ? FoodSafetyRepository.healthVerifyList()
            : FoodSafetyRepository.healthList())
        async let noticeTask = try? await NoticeRepository.list()
        let (due, health, noticeList) = await (dueTask, healthTask, noticeTask)
        dueProducts = (due ?? []).filter { !$0.isProcessed && !$0.isScrapped }
        healthSoon = (health ?? [])
            .filter { $0.state == "soon" || $0.state == "expired" }
            .sorted { ($0.days ?? 999) < ($1.days ?? 999) }
        notices = Array((noticeList ?? []).prefix(5))
        remindersLoaded = true
    }

    private func statRow(color: Color, title: String, value: Int) -> some View {
        HStack(spacing: 7) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title)
                .font(.system(size: 11.5))
                .foregroundColor(AppColor.textSecondary)
            Spacer(minLength: 4)
            Text("\(value)")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(AppColor.text)
                .monospacedDigit()
        }
        .padding(.top, 11)
    }

    private func quickRow(_ title: String, _ icon: String) -> some View {
        Button {
            open(route: quickRoute(title))
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppColor.primary)
                        .frame(width: 22, height: 22)
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
                Text(title)
                    .font(.system(size: 11.5))
                    .foregroundColor(AppColor.text)
                Spacer(minLength: 2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(AppColor.textSecondary.opacity(0.5))
            }
            .padding(.top, 11)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    // MARK: 数据

    private var snapshot: HomeSnapshot? { model.snapshot }
    private var pending: Int { snapshot?.todayPending ?? 0 }
    private var overdue: Int { snapshot?.overdue ?? 0 }
    private var unreadBadge: Int { max(snapshot?.unread ?? 0, unreadCount) }
    private var storeName: String {
        let name = snapshot?.storeName ?? ""
        return name.isEmpty ? "塔斯汀门店" : name
    }

    private struct HomeModule: Identifiable {
        var id: String { title }
        let title: String
        let icon: String
        let route: String
    }

    private var modules: [HomeModule] {
        let food = HomeModule(title: "食安档案", icon: "checkmark.shield", route: "foodSafety")
        let expiry = HomeModule(title: "效期检查", icon: "clock", route: "expiry")
        let health = HomeModule(title: "健康证", icon: "doc.text", route: "health")
        let attendance = HomeModule(title: "考勤打卡", icon: "qrcode.viewfinder", route: "attendance")
        let salary = HomeModule(title: "薪资单", icon: "creditcard", route: "salary")
        let score = HomeModule(title: "量化分", icon: "star", route: "score")
        let contacts = HomeModule(title: "通讯录", icon: "person.2", route: "contacts")
        if isAdmin {
            return [
                HomeModule(title: "审核中心", icon: "tray.full", route: "review"),
                HomeModule(title: "团队管理", icon: "person.3", route: "team"),
                HomeModule(title: "任务模板", icon: "doc.on.doc", route: "taskTemplates"),
                food, expiry, health,
                HomeModule(title: "考勤管理", icon: "qrcode.viewfinder", route: "attendance"),
                salary,
                score,
                HomeModule(title: "报销审批", icon: "doc.text", route: "reimburse")
            ]
        }
        // 与网页端员工导航保持一致
        return [
            HomeModule(title: "我的考勤", icon: "clock", route: "attendance"),
            HomeModule(title: "我的日程", icon: "calendar", route: "agenda"),
            HomeModule(title: "我的报销", icon: "doc.text", route: "reimburse"),
            HomeModule(title: "门店通讯", icon: "person.2", route: "contacts"),
            food,
            HomeModule(title: "综合星级", icon: "star", route: "reviews"),
            HomeModule(title: "物料报废", icon: "shippingbox", route: "scrap"),
            HomeModule(title: "上新学习", icon: "sparkles", route: "learning"),
            HomeModule(title: "涨薪申请", icon: "arrow.up.circle", route: "raise"),
            HomeModule(title: "匿名反馈", icon: "envelope", route: "feedback")
        ]
    }

    private func quickRoute(_ title: String) -> String {
        switch title {
        case "食安档案": return "foodSafety"
        case "效期检查": return "expiry"
        default: return "health"
        }
    }

    private func open(route: String) {
        if route == "schedule" {
            onOpenSchedule()
        } else {
            onOpenFeature(route)
        }
    }
}
