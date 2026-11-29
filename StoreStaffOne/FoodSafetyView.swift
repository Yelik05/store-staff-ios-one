import SwiftUI
import UIKit

// MARK: - 食安数据

struct FoodSafetyRecord: Identifiable {
    var id: String = ""
    var type: String = ""
    var date: String = ""
    var summary: String = ""
    var note: String = ""
    var operatorName: String = ""
    var canDelete: Bool = false
    var data: [String: Any] = [:]
}

struct FoodSafetyHealthItem: Identifiable {
    var id: String { staffId }
    var staffId: String = ""
    var name: String = ""
    var position: String = ""
    var expiry: String = ""
    var days: Int?
    var state: String = "none"
    var certKey: String = ""
    var hasCert: Bool { !certKey.isEmpty }
    var verifyStatus: String = ""
    var remark: String = ""
}

private let fsDayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "yyyy-MM-dd"
    return f
}()

private let fsDateTimeFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = "yyyy-MM-dd'T'HH:mm"
    return f
}()

private func fsDate(_ raw: String) -> Date {
    fsDayFormatter.date(from: String(raw.prefix(10))) ?? Date()
}

// MARK: - Repository

enum FoodSafetyRepository {
    static func list(type: String, month: String) async throws -> [FoodSafetyRecord] {
        var payload: JSON = ["type": type]
        if !month.isEmpty { payload["month"] = month }
        let data = try await APIClient.shared.post("foodSafety.list", payload)
        return data.objects("list").map { row in
            FoodSafetyRecord(
                id: row.str("id"),
                type: row.str("type"),
                date: row.str("date"),
                summary: row.str("summary"),
                note: row.str("note"),
                operatorName: row.str("operator"),
                canDelete: row.boolVal("canDelete") || row.boolVal("can_delete"),
                data: row.dict("data") ?? [:]
            )
        }
    }

    static func save(type: String, date: String, summary: String, note: String, operatorName: String, data: [String: Any]) async throws {
        var payload: JSON = [
            "type": type,
            "date": date,
            "summary": summary,
            "note": note,
            "operator": operatorName,
            "data": data
        ]
        if type == "sample", let sampledAt = data["sampledAt"] as? String, !sampledAt.isEmpty {
            payload["date"] = String(sampledAt.prefix(10))
        }
        _ = try await APIClient.shared.post("foodSafety.save", payload)
    }

    static func remove(type: String, id: String) async throws {
        _ = try await APIClient.shared.post("foodSafety.remove", ["type": type, "id": id])
    }

    /// 全员健康证公示（所有登录用户可见）。
    static func healthList() async throws -> [FoodSafetyHealthItem] {
        let data = try await APIClient.shared.post("foodSafety.healthList")
        return parseHealth(data)
    }

    /// 超管健康证核验列表，带核验结果。
    static func healthVerifyList() async throws -> [FoodSafetyHealthItem] {
        let data = try await APIClient.shared.post("health.verify.list")
        return parseHealth(data)
    }

    private static func parseHealth(_ data: JSON) -> [FoodSafetyHealthItem] {
        data.objects("list").map { row in
            var item = FoodSafetyHealthItem()
            item.staffId = row.str("staffId")
            item.name = row.str("name")
            item.position = row.str("position")
            item.expiry = row.str("expiry")
            if !row.str("days").isEmpty { item.days = row.intVal("days") }
            item.state = row.str("expiryState").isEmpty ? "none" : row.str("expiryState")
            item.certKey = row.str("certKey")
            item.verifyStatus = row.str("verifyStatus")
            item.remark = row.str("remark")
            return item
        }
    }

    static func verify(staffId: String, result: String, remark: String) async throws {
        _ = try await APIClient.shared.post("health.verify.save", [
            "staffId": staffId,
            "result": result,
            "remark": remark
        ])
    }
}

// MARK: - ViewModel

struct FSModule: Identifiable {
    let id: String
    let title: String
    let short: String
    let icon: String
    let desc: String
    let monthFilter: Bool
}

@MainActor
final class FoodSafetyViewModel: ObservableObject {
    static let modules: [FSModule] = [
        FSModule(id: "ice", title: "制冰机消毒记录", short: "制冰机", icon: "snowflake", desc: "除垢 / 消毒", monthFilter: true),
        FSModule(id: "oil", title: "测油换油记录", short: "测油", icon: "drop.fill", desc: "各炸炉处理", monthFilter: true),
        FSModule(id: "filter", title: "滤芯更换记录", short: "滤芯", icon: "line.3.horizontal.decrease.circle", desc: "更换与截图", monthFilter: false),
        FSModule(id: "sample", title: "产品留样记录", short: "留样", icon: "shippingbox", desc: "留样与保存", monthFilter: true),
        FSModule(id: "additive", title: "食品添加剂使用记录", short: "添加剂", icon: "sparkles", desc: "使用量与用途", monthFilter: true)
    ]

    @Published var type = "ice"
    @Published var month = Fmt.currentMonth()
    @Published var records: [FoodSafetyRecord] = []
    @Published var health: [FoodSafetyHealthItem] = []
    @Published var loading = false
    @Published var error: String?
    @Published var toast: String?

    private var loaded = false

    var module: FSModule { Self.modules.first { $0.id == type } ?? Self.modules[0] }

    func loadAll(isSuper: Bool, force: Bool = false) async {
        if loaded && !force { return }
        loaded = true
        await loadRecords()
        await loadHealth(isSuper: isSuper)
    }

    func loadRecords() async {
        loading = true
        error = nil
        do {
            records = try await FoodSafetyRepository.list(type: type, month: module.monthFilter ? month : "")
            loading = false
        } catch is SessionExpiredError {
            loading = false
        } catch {
            loading = false
            self.error = ErrText.readable(error)
        }
    }

    func loadHealth(isSuper: Bool) async {
        do {
            health = isSuper ? try await FoodSafetyRepository.healthVerifyList() : try await FoodSafetyRepository.healthList()
        } catch {
            // 健康证失败不阻塞档案
        }
    }

    func switchType(_ value: String) async {
        guard value != type else { return }
        type = value
        records = []
        await loadRecords()
    }

    func shiftMonth(_ delta: Int) async {
        let parts = month.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let m = Int(parts[1]) else { return }
        var newMonth = m + delta
        var newYear = year
        if newMonth < 1 { newMonth = 12; newYear -= 1 }
        if newMonth > 12 { newMonth = 1; newYear += 1 }
        month = String(format: "%04d-%02d", newYear, newMonth)
        await loadRecords()
    }

    func delete(_ record: FoodSafetyRecord) async {
        do {
            try await FoodSafetyRepository.remove(type: record.type, id: record.id)
            toast = "已删除"
            await loadRecords()
        } catch {
            toast = ErrText.readable(error)
        }
    }

    func saved() async {
        toast = "已保存"
        await loadRecords()
    }

    func show(_ message: String) { toast = message }
}

// MARK: - 食安中心

struct FoodSafetyView: View {
    let isAdmin: Bool
    let isSuper: Bool

    @StateObject private var model = FoodSafetyViewModel()
    @StateObject private var expiry = ExpiryViewModel()
    @Binding var segment: Int
    @State private var showAdd = false
    @State private var deleting: FoodSafetyRecord?
    @State private var verifyTarget: FoodSafetyHealthItem?

    private let segments = ["食安档案", "效期检查", "健康证"]

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(title: "食安中心", subtitle: "档案 · 效期 · 健康证") {
                Text(isSuper ? "超级管理员" : (isAdmin ? "管理员" : "员工"))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.20), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
            }

            WhitePanel {
                VStack(spacing: 0) {
                    PillSegmentedControl(options: segments, selection: $segment)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 4)

                    if segment == 0 {
                        ScrollView {
                            archiveSection
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                                .padding(.bottom, 110)
                        }
                    } else if segment == 1 {
                        ExpiryView(model: expiry, autoOpenScanner: false, onAutoOpenConsumed: {})
                    } else {
                        ScrollView {
                            healthSection
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                                .padding(.bottom, 110)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .screenBackground()
        .task { await model.loadAll(isSuper: isSuper) }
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
        .sheet(isPresented: $showAdd) {
            AddFoodSafetySheet(model: model) {
                showAdd = false
                Task { await model.saved() }
            }
        }
        .sheet(item: $verifyTarget) { item in
            HealthVerifySheet(item: item) {
                verifyTarget = nil
                Task { await model.loadHealth(isSuper: true) }
            }
        }
        .alert("删除记录", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        )) {
            Button("取消", role: .cancel) { deleting = nil }
            Button("删除", role: .destructive) {
                if let record = deleting {
                    deleting = nil
                    Task { await model.delete(record) }
                }
            }
        } message: {
            Text("删除后无法恢复，确定删除这条食安记录吗？")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("食安中心")
                    .font(.ssHeadline)
                    .foregroundColor(AppColor.text)
                Text(isSuper ? "档案查询、效期预警与健康证核验" : "档案查询、效期预警与健康证公示")
                    .font(.ssSmall)
                    .foregroundColor(AppColor.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 22, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundColor(AppColor.primary)
                .frame(width: 44, height: 44)
                .background(AppColor.primary.opacity(0.12), in: Circle())
        }
    }

    private var segmentBar: some View {
        HStack(spacing: 4) {
            ForEach(segments.indices, id: \.self) { index in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        segment = index
                    }
                } label: {
                    Text(segments[index])
                        .font(.system(size: 13, weight: segment == index ? .semibold : .regular))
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

    // MARK: 档案

    private var archiveSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FoodSafetyViewModel.modules) { item in
                        Button {
                            Task { await model.switchType(item.id) }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(item.short)
                                    .font(.system(size: 13, weight: .medium))
                            }
                            .foregroundColor(model.type == item.id ? .white : AppColor.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(model.type == item.id ? AppColor.primary : AppColor.surface)
                            )
                            .overlay(Capsule().strokeBorder(AppColor.outline.opacity(model.type == item.id ? 0 : 0.8), lineWidth: 0.7))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 10) {
                Image(systemName: model.module.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundColor(AppColor.primary)
                    .frame(width: 38, height: 38)
                    .background(AppColor.primary.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.module.title)
                        .font(.ssTitle4)
                        .foregroundColor(AppColor.text)
                    Text(model.module.desc)
                        .font(.ssCaption)
                        .foregroundColor(AppColor.textSecondary)
                }
                Spacer(minLength: 0)
                if model.module.monthFilter {
                    Button { Task { await model.shiftMonth(-1) } } label: {
                        Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    Text(model.month)
                        .font(.ssSmall)
                        .foregroundColor(AppColor.text)
                    Button { Task { await model.shiftMonth(1) } } label: {
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            .padding(14)
            .cardSurface()

            if model.loading {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.vertical, 40)
            } else if let error = model.error {
                ErrorStateView(message: error) {
                    Task { await model.loadRecords() }
                }
            } else if model.records.isEmpty {
                emptyCard("本月还没有\(model.module.short)记录", hint: "点击右下角按钮补录")
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(model.records) { record in
                        recordRow(record)
                    }
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                showAdd = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 54, height: 54)
                    .background(AppColor.brandGradient, in: Circle())
                    .shadow(color: AppColor.primary.opacity(0.35), radius: 16, x: 0, y: 8)
            }
            .buttonStyle(PressScaleButtonStyle())
            .padding(.trailing, 4)
            .padding(.bottom, 4)
        }
    }

    private func recordRow(_ record: FoodSafetyRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(record.summary.isEmpty ? model.module.short : record.summary)
                    .font(.ssBody)
                    .foregroundColor(AppColor.text)
                    .lineLimit(2)
                Spacer(minLength: 8)
                if record.canDelete {
                    Button {
                        deleting = record
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Sem.bad)
                            .frame(width: 30, height: 30)
                            .background(Sem.bad.opacity(0.1), in: Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            HStack(spacing: 8) {
                Text(displayDate(record.date))
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
                if !record.operatorName.isEmpty {
                    Text("· \(record.operatorName)")
                        .font(.ssCaption)
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            if !record.note.isEmpty {
                Text(record.note)
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(radius: 18)
    }

    // MARK: 健康证

    private var healthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(isSuper ? "全员健康证核验" : "门店健康证公示")
                    .font(.ssTitle4)
                    .foregroundColor(AppColor.text)
                Spacer()
                Text("\(model.health.count) 人")
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
            }
            .padding(.horizontal, 2)

            if model.health.isEmpty {
                emptyCard("暂无健康证数据", hint: "请联系管理员在网页端维护员工档案")
            } else {
                ForEach(model.health) { item in
                    healthRow(item)
                }
            }
        }
    }

    private func healthRow(_ item: FoodSafetyHealthItem) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(AppColor.primaryContainer)
                Text(String(item.name.prefix(1)))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AppColor.primary)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.ssBody)
                        .foregroundColor(AppColor.text)
                    if !item.position.isEmpty {
                        Text(item.position)
                            .font(.ssCaption)
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
                Text(healthHint(item))
                    .font(.ssCaption)
                    .foregroundColor(healthColor(item))
            }
            Spacer(minLength: 0)

            if item.hasCert, let url = fileURL(item.certKey) {
                Link(destination: url) {
                    Text("查看")
                        .font(.ssCaption)
                        .foregroundColor(AppColor.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(AppColor.primary.opacity(0.1), in: Capsule())
                }
            }

            if isSuper {
                Button {
                    verifyTarget = item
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
        }
        .padding(12)
        .cardSurface(radius: 18)
    }

    private func healthHint(_ item: FoodSafetyHealthItem) -> String {
        if item.expiry.isEmpty { return "未登记有效期" }
        switch item.state {
        case "expired": return "已过期 · \(item.expiry)"
        case "soon": return "即将到期 · \(item.expiry)（\(item.days ?? 0) 天）"
        default: return "有效期至 \(item.expiry)"
        }
    }

    private func healthColor(_ item: FoodSafetyHealthItem) -> Color {
        switch item.state {
        case "expired": return Sem.bad
        case "soon": return Sem.warn
        default: return AppColor.textSecondary
        }
    }

    private func displayDate(_ raw: String) -> String {
        let text = String(raw.prefix(10))
        return text.count == 10 ? String(text.dropFirst(5)) : text
    }

    private func emptyCard(_ title: String, hint: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "tray")
                .font(.system(size: 24))
                .foregroundColor(AppColor.textSecondary)
            Text(title)
                .font(.ssBody)
                .foregroundColor(AppColor.text)
            Text(hint)
                .font(.ssCaption)
                .foregroundColor(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 38)
        .cardSurface()
    }
}

// MARK: - 新增记录

struct AddFoodSafetySheet: View {
    @ObservedObject var model: FoodSafetyViewModel
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var operatorName = SessionStore.shared.staffName
    @State private var works: Set<String> = ["除垢", "消毒"]
    @State private var fryers: [String: String] = ["大炸炉": "正常", "小炸炉左": "正常", "小炸炉右": "正常"]
    @State private var filterName = "1道 PP滤芯"
    @State private var screenshotKey = ""
    @State private var image: UIImage?
    @State private var showPicker = false
    @State private var uploading = false
    @State private var keep = "48 小时"
    @State private var sampleStatus = "保存中"
    @State private var additiveName = "二氧化碳气瓶"
    @State private var amount = ""
    @State private var usage = "饮品制作"
    @State private var saving = false
    @State private var error: String?

    private var type: String { model.type }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(model.module.title)
                        .font(.ssTitle3)
                        .foregroundColor(AppColor.text)

                    fieldBlock("日期") {
                        DatePicker("", selection: $date, displayedComponents: .date)
                            .labelsHidden()
                            .datePickerStyle(.compact)
                    }

                    if type == "ice" {
                        fieldBlock("除垢 / 消毒") {
                            HStack(spacing: 8) {
                                ForEach(["除垢", "消毒"], id: \.self) { item in
                                    Button {
                                        if works.contains(item) { works.remove(item) } else { works.insert(item) }
                                    } label: {
                                        Text(item)
                                            .font(.ssSmall)
                                            .foregroundColor(works.contains(item) ? .white : AppColor.textSecondary)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(works.contains(item) ? AppColor.primary : AppColor.surfaceVariant, in: Capsule())
                                    }
                                    .buttonStyle(PressScaleButtonStyle())
                                }
                                Spacer()
                            }
                        }
                    }

                    if type == "oil" {
                        ForEach(["大炸炉", "小炸炉左", "小炸炉右"], id: \.self) { fryer in
                            fieldBlock(fryer) {
                                HStack(spacing: 8) {
                                    ForEach(["正常", "测油", "换油"], id: \.self) { state in
                                        Button {
                                            fryers[fryer] = state
                                        } label: {
                                            Text(state)
                                                .font(.ssSmall)
                                                .foregroundColor(fryers[fryer] == state ? .white : AppColor.textSecondary)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(fryers[fryer] == state ? AppColor.primary : AppColor.surfaceVariant, in: Capsule())
                                        }
                                        .buttonStyle(PressScaleButtonStyle())
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }

                    if type == "filter" {
                        fieldBlock("滤芯名称") {
                            Picker("滤芯名称", selection: $filterName) {
                                ForEach(["1道 PP滤芯", "2道 活性炭", "3道 超滤膜"], id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.menu)
                        }
                        fieldBlock("下单截图（可选）") {
                            HStack(spacing: 12) {
                                if let image = image {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                Button {
                                    showPicker = true
                                } label: {
                                    Text(uploading ? "上传中…" : (screenshotKey.isEmpty ? "选择图片" : "已上传，重新选择"))
                                        .font(.ssSmall)
                                        .foregroundColor(AppColor.primary)
                                }
                                .disabled(uploading)
                                Spacer()
                            }
                        }
                    }

                    if type == "sample" {
                        fieldBlock("留样时间") {
                            DatePicker("", selection: $date, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden()
                                .datePickerStyle(.compact)
                        }
                        fieldBlock("保存期间") {
                            Picker("保存期间", selection: $keep) {
                                ForEach(["48 小时", "24 小时", "72 小时"], id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.segmented)
                        }
                        fieldBlock("留样状态") {
                            Picker("留样状态", selection: $sampleStatus) {
                                ForEach(["保存中", "已销毁"], id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    if type == "additive" {
                        fieldBlock("添加剂名称") {
                            Picker("添加剂名称", selection: $additiveName) {
                                ForEach(["二氧化碳气瓶", "滤油粉"], id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: additiveName) { value in
                                usage = value == "滤油粉" ? "降低油脂酸价" : "饮品制作"
                            }
                        }
                        fieldBlock("使用量") {
                            TextField("如：1 瓶 / 200 g", text: $amount)
                                .font(.ssBody)
                        }
                        fieldBlock("用途") {
                            TextField("用途", text: $usage)
                                .font(.ssBody)
                        }
                    }

                    fieldBlock("操作人") {
                        TextField("操作人", text: $operatorName)
                            .font(.ssBody)
                    }

                    if let error = error {
                        Text(error)
                            .font(.ssSmall)
                            .foregroundColor(Sem.bad)
                    }

                    Button(action: submit) {
                        ZStack {
                            if saving {
                                ProgressView().tint(.white)
                            } else {
                                Text("保存记录")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(AppColor.brandGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(saving)
                    .padding(.top, 6)
                }
                .padding(18)
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            PhotoPicker(limit: 1) { images in
                guard let picked = images.first else { return }
                image = picked
                upload(picked)
            }
        }
    }

    private func fieldBlock<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.ssCaption)
                .foregroundColor(AppColor.textSecondary)
            content()
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(AppColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                        .strokeBorder(AppColor.outline.opacity(0.8), lineWidth: 0.7)
                )
        }
    }

    private func upload(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return }
        uploading = true
        Task {
            do {
                screenshotKey = try await UploadRepository.uploadImage(data: data, filename: "filter.jpg", type: "photo")
            } catch {
                self.error = ErrText.readable(error)
            }
            uploading = false
        }
    }

    private func submit() {
        error = nil
        var data: [String: Any] = ["operator": operatorName]
        var summary = ""
        var dateText = fsDayFormatter.string(from: date)

        switch type {
        case "ice":
            guard !works.isEmpty else { error = "请选择除垢或消毒"; return }
            let list = ["除垢", "消毒"].filter { works.contains($0) }
            data["works"] = list
            summary = list.joined(separator: "、")
        case "oil":
            data["fryers"] = fryers
            summary = ["大炸炉", "小炸炉左", "小炸炉右"].compactMap { key in
                guard let value = fryers[key] else { return nil }
                return "\(key) \(value)"
            }.joined(separator: " · ")
        case "filter":
            data["name"] = filterName
            if !screenshotKey.isEmpty { data["screenshot"] = screenshotKey }
            summary = filterName
        case "sample":
            let iso = fsDateTimeFormatter.string(from: date)
            dateText = String(iso.prefix(10))
            data["sampledAt"] = iso
            data["keep"] = keep
            data["status"] = sampleStatus
            summary = "留样 \(String(iso.dropFirst(5).replacingOccurrences(of: "T", with: " "))) · 保存 \(keep)"
        case "additive":
            data["name"] = additiveName
            data["amount"] = amount
            data["usage"] = usage
            summary = "\(additiveName) \(amount)"
        default:
            break
        }

        saving = true
        Task {
            do {
                try await FoodSafetyRepository.save(
                    type: type,
                    date: dateText,
                    summary: summary,
                    note: "",
                    operatorName: operatorName,
                    data: data
                )
                saving = false
                onSaved()
            } catch {
                saving = false
                self.error = ErrText.readable(error)
            }
        }
    }
}

// MARK: - 健康证核验

struct HealthVerifySheet: View {
    let item: FoodSafetyHealthItem
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var result = "pass"
    @State private var remark = ""
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.name)
                            .font(.ssTitle3)
                            .foregroundColor(AppColor.text)
                        Text("\(item.position) · 有效期至 \(item.expiry.isEmpty ? "未登记" : item.expiry)")
                            .font(.ssSmall)
                            .foregroundColor(AppColor.textSecondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardSurface()

                    if item.hasCert, let url = fileURL(item.certKey) {
                        Link(destination: url) {
                            HStack {
                                Image(systemName: "doc.richtext")
                                Text("查看健康证原件")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }
                            .font(.ssBody)
                            .foregroundColor(AppColor.primary)
                            .padding(16)
                            .frame(maxWidth: .infinity)
                            .cardSurface()
                        }
                    }

                    Picker("核验结果", selection: $result) {
                        Text("通过").tag("pass")
                        Text("不通过").tag("reject")
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("备注")
                            .font(.ssCaption)
                            .foregroundColor(AppColor.textSecondary)
                        TextField("可选，说明不通过原因", text: $remark)
                            .font(.ssBody)
                            .padding(12)
                            .background(AppColor.surface)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                                    .strokeBorder(AppColor.outline.opacity(0.8), lineWidth: 0.7)
                            )
                    }

                    if let error = error {
                        Text(error).font(.ssSmall).foregroundColor(Sem.bad)
                    }

                    Button {
                        submit()
                    } label: {
                        ZStack {
                            if saving { ProgressView().tint(.white) } else {
                                Text("提交核验").font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(AppColor.brandGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(saving)
                }
                .padding(18)
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private func submit() {
        saving = true
        error = nil
        Task {
            do {
                try await FoodSafetyRepository.verify(staffId: item.staffId, result: result, remark: remark)
                saving = false
                onDone()
            } catch {
                saving = false
                self.error = ErrText.readable(error)
            }
        }
    }
}
