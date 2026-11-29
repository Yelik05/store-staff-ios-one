import SwiftUI

/// 首页（Design v1.0）：红色渐变品牌头 + 白色浮层 + 通知条 + 十宫格 + 双数据卡。
struct HomeView: View {
    @ObservedObject var model: HomeViewModel
    let unreadCount: Int
    let isAdmin: Bool
    let onOpenSchedule: () -> Void
    let onOpenProfile: () -> Void
    let onOpenMessages: () -> Void
    let onOpenFeature: (String) -> Void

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
            }
        }
        .background(AppColor.background)
        .task {
            if model.snapshot == nil {
                await model.load()
            }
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
            onOpenFeature("foodSafety")
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AppColor.brandGradient)
                        .frame(width: 30, height: 30)
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                }
                Text("食安记录请于打烊前完成归档")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Color(light: 0x5C1913, dark: 0xFFD7D2))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(AppColor.primary.opacity(0.5))
            }
            .padding(.horizontal, 10)
            .frame(height: 46)
            .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var moduleGrid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5),
            spacing: 15
        ) {
            ForEach(modules) { item in
                ModuleTile(title: item.title, systemImage: item.icon, gradient: item.gradient) {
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
                quickRow("食安档案", "checkmark.shield", AppColor.moduleRed, route: "foodSafety")
                quickRow("效期检查", "clock", AppColor.moduleGold, route: "expiry")
                quickRow("健康证", "doc.text", AppColor.moduleTeal, route: "health")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: 22)
        }
        .padding(.top, 14)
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

    private func quickRow(_ title: String, _ icon: String, _ gradient: LinearGradient, route: String) -> some View {
        Button {
            open(route: route)
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(gradient)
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
        let gradient: LinearGradient
        let route: String
    }

    private var modules: [HomeModule] {
        let food = HomeModule(title: "食安档案", icon: "checkmark.shield", gradient: AppColor.moduleRed, route: "foodSafety")
        let expiry = HomeModule(title: "效期检查", icon: "clock", gradient: AppColor.moduleGold, route: "expiry")
        let health = HomeModule(title: "健康证", icon: "doc.text", gradient: AppColor.moduleTeal, route: "health")
        let attendance = HomeModule(title: "考勤打卡", icon: "qrcode.viewfinder", gradient: AppColor.moduleBlue, route: "attendance")
        let salary = HomeModule(title: "薪资单", icon: "creditcard", gradient: AppColor.moduleGold, route: "salary")
        let score = HomeModule(title: "量化分", icon: "star", gradient: AppColor.moduleBlue, route: "score")
        let contacts = HomeModule(title: "通讯录", icon: "person.2", gradient: AppColor.moduleTeal, route: "contacts")
        if isAdmin {
            return [
                HomeModule(title: "审核中心", icon: "tray.full", gradient: AppColor.moduleRed, route: "review"),
                HomeModule(title: "团队管理", icon: "person.3", gradient: AppColor.moduleOrange, route: "team"),
                HomeModule(title: "任务模板", icon: "doc.on.doc", gradient: AppColor.moduleGold, route: "taskTemplates"),
                food, expiry, health,
                HomeModule(title: "考勤管理", icon: "qrcode.viewfinder", gradient: AppColor.moduleBlue, route: "attendance"),
                salary,
                score,
                HomeModule(title: "报销审批", icon: "doc.text", gradient: AppColor.moduleOrange, route: "reimburse")
            ]
        }
        return [
            HomeModule(title: "任务中心", icon: "checklist", gradient: AppColor.moduleRed, route: "tasks"),
            HomeModule(title: "排班申请", icon: "calendar", gradient: AppColor.moduleOrange, route: "schedule"),
            food, expiry, health, attendance, salary, score,
            HomeModule(title: "报销", icon: "doc.text", gradient: AppColor.moduleOrange, route: "reimburse"),
            contacts
        ]
    }

    private func open(route: String) {
        if route == "schedule" {
            onOpenSchedule()
        } else {
            onOpenFeature(route)
        }
    }
}
