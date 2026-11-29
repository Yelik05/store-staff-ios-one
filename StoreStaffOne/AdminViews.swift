import SwiftUI
import UIKit

// MARK: - 管理端数据

struct AdminTaskItem: Identifiable {
    var id: String = ""
    var title: String = ""
    var content: String = ""
    var assignee: String = ""
    var periodDate: String = ""
    var deadline: String = ""
    var images: [String] = []
    var rejectReason: String = ""
}

struct AdminRequestItem: Identifiable {
    var id: String = ""
    var kind: String = "shift"
    var name: String = ""
    var position: String = ""
    var date: String = ""
    var month: String = ""
    var status: String = ""
    var detail: String = ""
    var reason: String = ""
    var rejectReason: String = ""
}

struct AdminReimburseItem: Identifiable {
    var id: String = ""
    var name: String = ""
    var category: String = ""
    var amount: Double = 0
    var reason: String = ""
    var status: String = ""
    var rejectReason: String = ""
}

struct AdminStaffItem: Identifiable {
    var id: String = ""
    var name: String = ""
    var position: String = ""
    var empNo: String = ""
    var phone: String = ""
    var status: String = "active"
}

struct AdminTemplateItem: Identifiable {
    var id: String = ""
    var title: String = ""
    var cycle: String = ""
    var assignee: String = ""
    var enabled: Bool = true
}

enum AdminRepository {
    static func taskInstances(status: String) async throws -> [AdminTaskItem] {
        let data = try await APIClient.shared.post("task.admin.instances", ["status": status, "month": ""])
        return data.objects("list").map { row in
            AdminTaskItem(
                id: row.str("id"),
                title: row.str("title"),
                content: row.str("content"),
                assignee: row.str("assigneeDisplayName").isEmpty ? row.str("submitterName") : row.str("assigneeDisplayName"),
                periodDate: row.str("periodDate"),
                deadline: row.str("deadlineText"),
                images: row.strList("images"),
                rejectReason: row.str("rejectReason")
            )
        }
    }

    static func shiftList(month: String, status: String) async throws -> [AdminRequestItem] {
        let data = try await APIClient.shared.post("shift.list", ["month": month, "status": status])
        return data.objects("list").map { row in
            var slots: [String] = []
            if let raw = row.array("slots") {
                for slot in raw {
                    if let dict = slot as? JSON {
                        let date = dict.str("date")
                        let start = dict.str("start")
                        let end = dict.str("end")
                        let label = dict.str("label")
                        if !label.isEmpty { slots.append(label) }
                        else { slots.append("\(date) \(start)-\(end)") }
                    } else if let text = slot as? String {
                        slots.append(text)
                    }
                }
            }
            return AdminRequestItem(
                id: row.str("id"),
                kind: "shift",
                name: row.str("staffDisplayName"),
                position: row.str("position"),
                date: row.str("month"),
                month: row.str("month"),
                status: row.str("status"),
                detail: slots.prefix(4).joined(separator: "  "),
                reason: row.str("reason"),
                rejectReason: row.str("rejectReason")
            )
        }
    }

    static func leaveList(month: String, status: String) async throws -> [AdminRequestItem] {
        let data = try await APIClient.shared.post("leave.list", ["month": month, "status": status])
        return data.objects("list").map { row in
            AdminRequestItem(
                id: row.str("id"),
                kind: "leave",
                name: row.str("staffDisplayName"),
                position: row.str("position"),
                date: row.str("date"),
                month: month,
                status: row.str("status"),
                detail: row.str("typeLabel").isEmpty ? row.str("type") : row.str("typeLabel"),
                reason: row.str("reason"),
                rejectReason: row.str("rejectReason")
            )
        }
    }

    static func reimburseList() async throws -> [AdminReimburseItem] {
        let data = try await APIClient.shared.post("reimburse.admin.list", ["status": "all"])
        return data.objects("list").map { row in
            AdminReimburseItem(
                id: row.str("id"),
                name: row.str("staffName"),
                category: row.str("categoryName"),
                amount: row.doubleVal("amount"),
                reason: row.str("reason"),
                status: row.str("status"),
                rejectReason: row.str("rejectReason")
            )
        }
    }

    static func staffList() async throws -> [AdminStaffItem] {
        let data = try await APIClient.shared.post("staff.list", [:])
        let rows = data.objects("list").isEmpty ? data.objects("staff") : data.objects("list")
        return rows.map { row in
            AdminStaffItem(
                id: row.str("id"),
                name: row.str("name"),
                position: row.str("position"),
                empNo: row.str("empNo").isEmpty ? row.str("emp_no") : row.str("empNo"),
                phone: row.str("phone"),
                status: row.str("status").isEmpty ? "active" : row.str("status")
            )
        }
    }

    static func templates() async throws -> [AdminTemplateItem] {
        let data = try await APIClient.shared.post("task.admin.templates", [:])
        return data.objects("list").map { row in
            AdminTemplateItem(
                id: row.str("id").isEmpty ? row.str("templateId") : row.str("id"),
                title: row.str("title"),
                cycle: row.str("cycleLabel").isEmpty ? row.str("cycle") : row.str("cycleLabel"),
                assignee: row.str("assigneeDisplayName").isEmpty ? "全员" : row.str("assigneeDisplayName"),
                enabled: row.str("status").isEmpty ? true : row.str("status") == "enabled"
            )
        }
    }

    static func reviewTask(id: String, action: String, reason: String) async throws {
        _ = try await APIClient.shared.post("task.admin.review", ["id": id, "action": action, "reason": reason])
    }

    static func reviewRequest(kind: String, id: String, action: String, reason: String) async throws {
        let api = kind == "leave" ? "leave.review" : "shift.review"
        _ = try await APIClient.shared.post(api, ["id": id, "action": action, "reason": reason])
    }

    static func reviewReimburse(id: String, action: String, reason: String) async throws {
        _ = try await APIClient.shared.post("reimburse.review", ["id": id, "action": action, "reason": reason])
    }

    static func payReimburse(id: String) async throws {
        _ = try await APIClient.shared.post("reimburse.pay", ["id": id])
    }

    static func toggleTemplate(id: String, enabled: Bool) async throws {
        _ = try await APIClient.shared.post("task.admin.template.toggle", ["id": id, "enabled": enabled])
    }
}

// MARK: - 审核中心

@MainActor
final class AdminReviewModel: ObservableObject {
    @Published var tasks: [AdminTaskItem] = []
    @Published var shifts: [AdminRequestItem] = []
    @Published var leaves: [AdminRequestItem] = []
    @Published var reimburse: [AdminReimburseItem] = []
    @Published var loading = false
    @Published var error: String?
    @Published var toast: String?

    private var loaded = false

    func load(force: Bool = false) async {
        if loaded && !force { return }
        loaded = true
        loading = true
        error = nil
        do {
            async let taskResult = AdminRepository.taskInstances(status: "submitted")
            async let shiftResult = AdminRepository.shiftList(month: Fmt.currentMonth(), status: "pending")
            async let leaveResult = AdminRepository.leaveList(month: Fmt.currentMonth(), status: "pending")
            let (t, s, l) = try await (taskResult, shiftResult, leaveResult)
            tasks = t
            shifts = s
            leaves = l
            loading = false
        } catch is SessionExpiredError {
            loading = false
        } catch {
            loading = false
            self.error = ErrText.readable(error)
        }
    }

    func loadReimburse() async {
        do {
            reimburse = try await AdminRepository.reimburseList()
        } catch {
            self.error = ErrText.readable(error)
        }
    }

    func approveTask(_ item: AdminTaskItem) async {
        await run { try await AdminRepository.reviewTask(id: item.id, action: "approve", reason: "") }
    }

    func rejectTask(_ item: AdminTaskItem, reason: String) async {
        await run { try await AdminRepository.reviewTask(id: item.id, action: "reject", reason: reason) }
    }

    func approveRequest(_ item: AdminRequestItem) async {
        await run { try await AdminRepository.reviewRequest(kind: item.kind, id: item.id, action: "approve", reason: "") }
    }

    func rejectRequest(_ item: AdminRequestItem, reason: String) async {
        await run { try await AdminRepository.reviewRequest(kind: item.kind, id: item.id, action: "reject", reason: reason) }
    }

    func approveReimburse(_ item: AdminReimburseItem) async {
        await run { try await AdminRepository.reviewReimburse(id: item.id, action: "approve", reason: "") }
    }

    func rejectReimburse(_ item: AdminReimburseItem, reason: String) async {
        await run { try await AdminRepository.reviewReimburse(id: item.id, action: "reject", reason: reason) }
    }

    func payReimburse(_ item: AdminReimburseItem) async {
        await run { try await AdminRepository.payReimburse(id: item.id) }
    }

    private func run(_ work: () async throws -> Void) async {
        do {
            try await work()
            toast = "操作成功"
            loaded = false
            await load(force: true)
            await loadReimburse()
        } catch {
            toast = ErrText.readable(error)
        }
    }
}

struct ReviewCenterView: View {
    let role: String

    @StateObject private var model = AdminReviewModel()
    @State private var segment = 0
    @State private var pendingTask: AdminTaskItem?
    @State private var pendingRequest: AdminRequestItem?
    @State private var pendingReimburse: AdminReimburseItem?
    @State private var rejectReason = ""

    private var isSuper: Bool { role == "superadmin" }
    private var segments: [String] { isSuper ? ["任务", "排班", "排休", "报销"] : ["任务", "排班", "排休"] }

    private var pendingReimburseList: [AdminReimburseItem] {
        model.reimburse.filter { $0.status == "pending" }
    }

    private var badgeCounts: [Int] {
        [model.tasks.count, model.shifts.count, model.leaves.count, isSuper ? pendingReimburseList.count : 0]
    }

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(
                title: "审核中心",
                subtitle: "任务、排班、排休与报销审批"
            ) {
                HStack(spacing: 6) {
                    Text(isSuper ? "超级管理员" : "管理员")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.92))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.20), in: Capsule())
                    Button {
                        Task {
                            await model.load(force: true)
                            if isSuper { await model.loadReimburse() }
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Color.white.opacity(0.18), in: Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            WhitePanel {
                VStack(spacing: 0) {
                    PillSegmentedControl(options: segments, selection: $segment, counts: badgeCounts)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)

                    ScrollView {
                        VStack(spacing: 10) {
                            if model.loading {
                                ProgressView().padding(.top, 60)
                            } else if let error = model.error {
                                ErrorStateView(message: error) { Task { await model.load(force: true) } }
                            } else {
                                content
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 110)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .screenBackground()
        .task {
            await model.load()
            if isSuper { await model.loadReimburse() }
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                ToastBanner(flash: Flash(text: toast))
                    .padding(.bottom, 90)
                    .task {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        model.toast = nil
                    }
            }
        }
        .alert("驳回原因", isPresented: Binding(
            get: { pendingTask != nil || pendingRequest != nil || pendingReimburse != nil },
            set: { if !$0 { clearPending() } }
        )) {
            TextField("至少填写 5 个字", text: $rejectReason)
            Button("取消", role: .cancel) { clearPending() }
            Button("确认驳回", role: .destructive) {
                let reason = rejectReason
                let task = pendingTask
                let request = pendingRequest
                let claim = pendingReimburse
                clearPending()
                Task {
                    if let task = task { await model.rejectTask(task, reason: reason) }
                    if let request = request { await model.rejectRequest(request, reason: reason) }
                    if let claim = claim { await model.rejectReimburse(claim, reason: reason) }
                }
            }
        }
    }

    private var segmentBar: some View {
        HStack(spacing: 4) {
            ForEach(segments.indices, id: \.self) { index in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { segment = index }
                } label: {
                    HStack(spacing: 5) {
                        Text(segments[index])
                            .font(.system(size: 13, weight: segment == index ? .semibold : .regular))
                        Text("\(badgeCount(index))")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(segment == index ? .white.opacity(0.85) : AppColor.textSecondary)
                    }
                    .foregroundColor(segment == index ? .white : AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        Capsule(style: .continuous)
                            .fill(segment == index ? AnyShapeStyle(AppColor.brandGradient) : AnyShapeStyle(Color.clear))
                    )
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(5)
        .background(.ultraThinMaterial, in: Capsule(style: .continuous))
        .background(AppColor.surface.opacity(0.55), in: Capsule(style: .continuous))
        .overlay(Capsule(style: .continuous).strokeBorder(AppColor.glassEdge, lineWidth: 0.8))
    }

    private func badgeCount(_ index: Int) -> Int {
        switch index {
        case 0: return model.tasks.count
        case 1: return model.shifts.count
        case 2: return model.leaves.count
        default: return pendingReimburseList.count
        }
    }

    @ViewBuilder
    private var content: some View {
        switch segment {
        case 0:
            if model.tasks.isEmpty { empty("没有待审核的任务提交") }
            ForEach(model.tasks) { item in taskCard(item) }
        case 1:
            if model.shifts.isEmpty { empty("没有待审批的排班申请") }
            ForEach(model.shifts) { item in requestCard(item) }
        case 2:
            if model.leaves.isEmpty { empty("没有待审批的排休申请") }
            ForEach(model.leaves) { item in requestCard(item) }
        default:
            if pendingReimburseList.isEmpty { empty("没有待审核的报销单") }
            ForEach(pendingReimburseList) { item in reimburseCard(item) }
        }
    }

    private func taskCard(_ item: AdminTaskItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.title)
                    .font(.ssTitle4)
                    .foregroundColor(AppColor.text)
                Spacer()
                Text("待审核")
                    .font(.ssCaption)
                    .foregroundColor(Sem.warn)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Sem.warnTint, in: Capsule())
            }
            Text("\(item.assignee) · \(item.periodDate)")
                .font(.ssCaption)
                .foregroundColor(AppColor.textSecondary)
            if !item.deadline.isEmpty {
                Text("截止 \(item.deadline)")
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
            if !item.images.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(item.images, id: \.self) { key in
                            RemoteImage(key: key, corner: 12)
                                .frame(width: 74, height: 74)
                        }
                    }
                }
            }
            HStack(spacing: 10) {
                actionButton("驳回", color: Sem.bad, filled: false) {
                    rejectReason = ""
                    pendingTask = item
                }
                actionButton("通过", color: Sem.ok, filled: true) {
                    Task { await model.approveTask(item) }
                }
            }
        }
        .padding(15)
        .cardSurface()
    }

    private func requestCard(_ item: AdminRequestItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.name)
                    .font(.ssTitle4)
                    .foregroundColor(AppColor.text)
                Text(item.position)
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
                Spacer()
                Text("待审批")
                    .font(.ssCaption)
                    .foregroundColor(Sem.warn)
            }
            Text(item.kind == "shift" ? "排班月份 \(item.date)" : "排休日期 \(item.date)")
                .font(.ssSmall)
                .foregroundColor(AppColor.text)
            if !item.detail.isEmpty {
                Text(item.detail)
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
                    .lineLimit(2)
            }
            if !item.reason.isEmpty {
                Text("原因：\(item.reason)")
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
            HStack(spacing: 10) {
                actionButton("驳回", color: Sem.bad, filled: false) {
                    rejectReason = ""
                    pendingRequest = item
                }
                actionButton("通过", color: Sem.ok, filled: true) {
                    Task { await model.approveRequest(item) }
                }
            }
        }
        .padding(15)
        .cardSurface()
    }

    private func reimburseCard(_ item: AdminReimburseItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.name)
                    .font(.ssTitle4)
                    .foregroundColor(AppColor.text)
                Text(item.category)
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
                Spacer()
                Text("¥\(String(format: "%.2f", item.amount))")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.primary)
            }
            if !item.reason.isEmpty {
                Text(item.reason)
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
            HStack(spacing: 10) {
                actionButton("驳回", color: Sem.bad, filled: false) {
                    rejectReason = ""
                    pendingReimburse = item
                }
                actionButton("通过", color: Sem.ok, filled: true) {
                    Task { await model.approveReimburse(item) }
                }
            }
        }
        .padding(15)
        .cardSurface()
    }

    private func actionButton(_ title: String, color: Color, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(filled ? .white : color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(filled ? color : color.opacity(0.1), in: Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private func empty(_ text: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 26))
                .foregroundColor(Sem.ok)
            Text(text)
                .font(.ssBody)
                .foregroundColor(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
        .cardSurface()
    }

    private func clearPending() {
        pendingTask = nil
        pendingRequest = nil
        pendingReimburse = nil
        rejectReason = ""
    }
}

// MARK: - 团队

@MainActor
final class AdminTeamModel: ObservableObject {
    @Published var staff: [AdminStaffItem] = []
    @Published var loading = false
    @Published var error: String?
    @Published var query = ""

    var filtered: [AdminStaffItem] {
        guard !query.isEmpty else { return staff }
        return staff.filter { $0.name.contains(query) || $0.position.contains(query) || $0.empNo.contains(query) }
    }

    func load(force: Bool = false) async {
        if !staff.isEmpty && !force { return }
        loading = true
        error = nil
        do {
            staff = try await AdminRepository.staffList()
            loading = false
        } catch is SessionExpiredError {
            loading = false
        } catch {
            loading = false
            self.error = ErrText.readable(error)
        }
    }
}

struct TeamView: View {
    let role: String

    @StateObject private var model = AdminTeamModel()
    @State private var showTemplates = false
    @State private var showHealth = false

    private var isSuper: Bool { role == "superadmin" }

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(
                title: "团队管理",
                subtitle: "员工名册与管理入口"
            ) {
                Text("\(model.staff.count) 人")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.20), in: Capsule())
            }

            WhitePanel {
                VStack(spacing: 0) {
                    searchBar
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                    HStack(spacing: 10) {
                        quickEntry("任务模板", icon: "doc.text") { showTemplates = true }
                        if isSuper {
                            quickEntry("健康证核验", icon: "checkmark.seal") { showHealth = true }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                    ScrollView {
                        VStack(spacing: 8) {
                            if model.loading {
                                ProgressView().padding(.top, 40)
                            } else if let error = model.error {
                                ErrorStateView(message: error) { Task { await model.load(force: true) } }
                            } else {
                                ForEach(model.filtered) { member in
                                    memberRow(member)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 110)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .screenBackground()
        .task { await model.load() }
        .sheet(isPresented: $showTemplates) {
            TaskTemplatesSheet()
        }
        .sheet(isPresented: $showHealth) {
            HealthVerifyAdminSheet()
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundColor(AppColor.textSecondary)
            TextField("搜索姓名 / 岗位 / 工号", text: $model.query)
                .font(.ssBody14)
            if !model.query.isEmpty {
                Button { model.query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(AppColor.textSecondary)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(AppColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                .strokeBorder(AppColor.outline.opacity(0.8), lineWidth: 0.7)
        )
    }

    private func quickEntry(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundColor(AppColor.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(AppColor.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private func memberRow(_ member: AdminStaffItem) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(AppColor.primaryContainer)
                Text(String(member.name.prefix(1)))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppColor.primary)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(member.name)
                    .font(.ssBody)
                    .foregroundColor(AppColor.text)
                Text([member.position, member.empNo].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
            Spacer()
            Text(member.status == "active" ? "在职" : member.status)
                .font(.ssCaption)
                .foregroundColor(Sem.ok)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Sem.okTint, in: Capsule())
        }
        .padding(12)
        .cardSurface(radius: 18)
    }
}

// MARK: - 任务模板

@MainActor
final class TaskTemplateModel: ObservableObject {
    @Published var items: [AdminTemplateItem] = []
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        do {
            items = try await AdminRepository.templates()
            loading = false
        } catch {
            loading = false
            self.error = ErrText.readable(error)
        }
    }

    func toggle(_ item: AdminTemplateItem) async {
        do {
            try await AdminRepository.toggleTemplate(id: item.id, enabled: !item.enabled)
            await load()
        } catch {
            self.error = ErrText.readable(error)
        }
    }
}

struct TaskTemplatesSheet: View {
    @StateObject private var model = TaskTemplateModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 10) {
                    if model.loading {
                        ProgressView().padding(.top, 60)
                    } else if let error = model.error {
                        ErrorStateView(message: error) { Task { await model.load() } }
                    } else {
                        ForEach(model.items) { item in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.ssBody)
                                        .foregroundColor(AppColor.text)
                                    Text("\(item.cycle) · \(item.assignee)")
                                        .font(.ssCaption)
                                        .foregroundColor(AppColor.textSecondary)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { item.enabled },
                                    set: { _ in Task { await model.toggle(item) } }
                                ))
                                .labelsHidden()
                            }
                            .padding(14)
                            .cardSurface(radius: 18)
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 30)
            }
            .screenBackground()
            .navigationBarTitle("任务模板", displayMode: .inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .task { await model.load() }
    }
}

// MARK: - 健康证核验

struct HealthVerifyAdminSheet: View {
    @StateObject private var model = HealthAdminModel()
    @Environment(\.dismiss) private var dismiss
    @State private var target: FoodSafetyHealthItem?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 10) {
                    if model.loading {
                        ProgressView().padding(.top, 60)
                    } else if let error = model.error {
                        ErrorStateView(message: error) { Task { await model.load() } }
                    } else if model.items.isEmpty {
                        Text("暂无健康证数据")
                            .font(.ssBody)
                            .foregroundColor(AppColor.textSecondary)
                            .padding(.top, 40)
                    } else {
                        ForEach(model.items) { item in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(.ssBody)
                                        .foregroundColor(AppColor.text)
                                    Text("\(item.position) · \(item.expiry.isEmpty ? "未登记" : item.expiry)")
                                        .font(.ssCaption)
                                        .foregroundColor(AppColor.textSecondary)
                                }
                                Spacer()
                                Button {
                                    target = item
                                } label: {
                                    Text(item.verifyStatus == "pass" ? "已通过" : (item.verifyStatus == "reject" ? "未通过" : "核验"))
                                        .font(.ssCaption)
                                        .foregroundColor(item.verifyStatus == "pass" ? Sem.ok : (item.verifyStatus == "reject" ? Sem.bad : .white))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(
                                            item.verifyStatus == "pass" ? Sem.ok.opacity(0.12) :
                                                (item.verifyStatus == "reject" ? Sem.bad.opacity(0.12) : AppColor.primary),
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                            .padding(14)
                            .cardSurface(radius: 18)
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 30)
            }
            .screenBackground()
            .navigationBarTitle("健康证核验", displayMode: .inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .task { await model.load() }
        .sheet(item: $target) { item in
            HealthVerifySheet(item: item) {
                target = nil
                Task { await model.load() }
            }
        }
    }
}

@MainActor
final class HealthAdminModel: ObservableObject {
    @Published var items: [FoodSafetyHealthItem] = []
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        do {
            items = try await FoodSafetyRepository.healthVerifyList()
            loading = false
        } catch {
            loading = false
            self.error = ErrText.readable(error)
        }
    }
}
