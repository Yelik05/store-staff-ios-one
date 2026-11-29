import SwiftUI

// MARK: - 综合星级

struct ReviewReplyItem: Identifiable {
    var id = ""
    var content = ""
    var by = ""
    var createdAt = ""
}

struct ReviewItem: Identifiable {
    var id = ""
    var stars = 3
    var platform = ""
    var contacted = false
    var content = ""
    var operatorName = ""
    var replies: [ReviewReplyItem] = []
    var canDelete = false
    var createdAt = ""
}

enum ReviewRepository {
    static func list() async throws -> (rating: Double, items: [ReviewItem]) {
        let data = try await APIClient.shared.post("review.list")
        let rating = data.doubleVal("rating")
        let items = data.objects("list").map { row -> ReviewItem in
            var item = ReviewItem()
            item.id = row.str("id")
            item.stars = row.intVal("stars")
            item.platform = row.str("platform")
            item.contacted = row.boolVal("contacted")
            item.content = row.str("content")
            item.operatorName = row.str("operator")
            item.canDelete = row.boolVal("canDelete")
            item.createdAt = row.str("createdAt")
            item.replies = row.objects("replies").map { r in
                ReviewReplyItem(id: r.str("id"), content: r.str("content"), by: r.str("by"), createdAt: r.str("createdAt"))
            }
            return item
        }
        return (rating, items)
    }

    static func setRating(_ rating: Double) async throws {
        _ = try await APIClient.shared.post("review.setRating", ["rating": rating])
    }

    static func add(stars: Int, platform: String, contacted: Bool, content: String) async throws {
        _ = try await APIClient.shared.post("review.add", [
            "stars": stars,
            "platform": platform,
            "contacted": contacted,
            "content": content
        ])
    }

    static func reply(id: String, content: String) async throws {
        _ = try await APIClient.shared.post("review.reply", ["id": id, "content": content])
    }

    static func remove(id: String) async throws {
        _ = try await APIClient.shared.post("review.remove", ["id": id])
    }
}

@MainActor
final class ReviewViewModel: ObservableObject {
    @Published var rating: Double = 0
    @Published var items: [ReviewItem] = []
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        do {
            let data = try await ReviewRepository.list()
            rating = data.rating
            items = data.items
        } catch {
            self.error = ErrText.readable(error)
        }
        loading = false
    }

    func setRating(_ value: Double) async {
        do {
            try await ReviewRepository.setRating(value)
            rating = value
            await load()
        } catch {
            self.error = ErrText.readable(error)
        }
    }

    func add(stars: Int, platform: String, contacted: Bool, content: String) async -> Bool {
        do {
            try await ReviewRepository.add(stars: stars, platform: platform, contacted: contacted, content: content)
            await load()
            return true
        } catch {
            self.error = ErrText.readable(error)
            return false
        }
    }

    func reply(id: String, content: String) async -> Bool {
        do {
            try await ReviewRepository.reply(id: id, content: content)
            await load()
            return true
        } catch {
            self.error = ErrText.readable(error)
            return false
        }
    }

    func remove(id: String) async {
        do {
            try await ReviewRepository.remove(id: id)
            await load()
        } catch {
            self.error = ErrText.readable(error)
        }
    }
}

struct ReviewsView: View {
    @ObservedObject var model: ReviewViewModel
    let isSuper: Bool
    let onBack: () -> Void

    @State private var showRating = false
    @State private var showAdd = false
    @State private var replyTarget: ReviewItem?
    @State private var replyText = ""

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(title: "综合星级", subtitle: "平台中差评汇总与复盘回复") {
                HStack(spacing: 6) {
                    if isSuper {
                        Button { showRating = true } label: {
                            Text("设置星级")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.2), in: Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        Button { showAdd = true } label: {
                            Text("录入")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.2), in: Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.18), in: Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            WhitePanel {
                ScrollView {
                    VStack(spacing: 12) {
                        ratingCard
                        if model.loading {
                            ProgressView().padding(.top, 40)
                        } else if let error = model.error {
                            ErrorStateView(message: error) { Task { await model.load() } }
                        } else if model.items.isEmpty {
                            EmptyStateView(title: "暂无中差评记录", hint: "新的平台评价导入后会显示在这里。")
                        } else {
                            ForEach(model.items) { item in reviewCard(item) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
            }
        }
        .screenBackground()
        .task { if model.items.isEmpty { await model.load() } }
        .sheet(isPresented: $showRating) {
            RatingSheet(current: model.rating) { value in
                showRating = false
                Task { await model.setRating(value) }
            } onCancel: { showRating = false }
        }
        .sheet(isPresented: $showAdd) {
            AddReviewSheet { stars, platform, contacted, content in
                let ok = await model.add(stars: stars, platform: platform, contacted: contacted, content: content)
                if ok { showAdd = false }
                return ok
            } onCancel: { showAdd = false }
        }
        .alert("回复评价", isPresented: Binding(get: { replyTarget != nil }, set: { if !$0 { replyTarget = nil } })) {
            TextField("回复内容", text: $replyText)
            Button("取消", role: .cancel) { replyTarget = nil }
            Button("提交") {
                guard let target = replyTarget else { return }
                let text = replyText
                replyTarget = nil
                replyText = ""
                Task { _ = await model.reply(id: target.id, content: text) }
            }
        }
    }

    private var ratingCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("平台综合星级")
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textSecondary)
                HStack(alignment: .bottom, spacing: 3) {
                    Text(String(format: "%.1f", model.rating))
                        .font(.system(size: 34, weight: .heavy))
                        .foregroundColor(AppColor.primary)
                    Text("/ 5")
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                        .padding(.bottom, 5)
                }
            }
            Spacer()
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { index in
                    Image(systemName: Double(index) + 0.5 <= model.rating ? "star.fill" : "star")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(AppColor.brandGold)
                }
            }
        }
        .padding(16)
        .cardSurface(radius: 22)
    }

    private func reviewCard(_ item: ReviewItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    ForEach(0..<item.stars, id: \.self) { _ in
                        Image(systemName: "star.fill").font(.system(size: 10)).foregroundColor(Sem.bad)
                    }
                }
                Text(item.platform)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)
                if item.contacted {
                    Text("已联系")
                        .font(.system(size: 9.5))
                        .foregroundColor(Sem.ok)
                }
                Spacer()
                Text(String(item.createdAt.prefix(10)))
                    .font(.system(size: 10))
                    .foregroundColor(AppColor.textSecondary)
            }
            Text(item.content)
                .font(.system(size: 13))
                .foregroundColor(AppColor.text)
            ForEach(item.replies) { reply in
                HStack(alignment: .top, spacing: 6) {
                    Text("回复")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(AppColor.primary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(AppColor.primaryContainer, in: Capsule())
                    Text(reply.content)
                        .font(.system(size: 11.5))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            HStack {
                Button("追加回复") {
                    replyText = ""
                    replyTarget = item
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(AppColor.primary)
                Spacer()
                if item.canDelete {
                    Button("删除") {
                        Task { await model.remove(id: item.id) }
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Sem.bad)
                }
            }
        }
        .padding(14)
        .cardSurface(radius: 20)
    }
}

private struct RatingSheet: View {
    let current: Double
    let onSave: (Double) -> Void
    let onCancel: () -> Void
    @State private var value: Double = 4.5

    var body: some View {
        NavigationView {
            VStack(spacing: 18) {
                Text(String(format: "%.1f", value))
                    .font(.system(size: 44, weight: .heavy))
                    .foregroundColor(AppColor.primary)
                Slider(value: $value, in: 0...5, step: 0.1)
                    .tint(AppColor.primary)
                Text("仅超级管理员可设置平台综合星级（0 ~ 5）")
                    .font(.system(size: 11))
                    .foregroundColor(AppColor.textSecondary)
                Spacer()
            }
            .padding(20)
            .navigationTitle("设置综合星级")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { onSave(value) }.fontWeight(.semibold)
                }
            }
        }
        .onAppear { value = current > 0 ? current : 4.5 }
        .presentationDetents([.height(300)])
    }
}

private struct AddReviewSheet: View {
    let onSubmit: (Int, String, Bool, String) async -> Bool
    let onCancel: () -> Void

    @State private var stars = 3
    @State private var platform = "美团"
    @State private var contacted = false
    @State private var content = ""
    @State private var saving = false
    private let platforms = ["美团", "大众点评", "抖音", "饿了么", "其他"]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("星级").font(.system(size: 12, weight: .semibold))
                    HStack(spacing: 6) {
                        ForEach(1...3, id: \.self) { value in
                            Button { stars = value } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "star.fill").font(.system(size: 11))
                                    Text("\(value) 星").font(.system(size: 11))
                                }
                                .foregroundColor(stars == value ? .white : AppColor.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(stars == value ? AnyShapeStyle(AppColor.brandGradient) : AnyShapeStyle(AppColor.surfaceVariant))
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("平台").font(.system(size: 12, weight: .semibold))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(platforms, id: \.self) { name in
                                Button { platform = name } label: {
                                    Text(name)
                                        .font(.system(size: 11))
                                        .foregroundColor(platform == name ? .white : AppColor.textSecondary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(platform == name ? AnyShapeStyle(AppColor.primary) : AnyShapeStyle(AppColor.surfaceVariant))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Toggle("已联系顾客", isOn: $contacted)
                        .font(.system(size: 12))
                    Text("评价原文").font(.system(size: 12, weight: .semibold))
                    TextEditor(text: $content)
                        .font(.system(size: 13))
                        .frame(height: 110)
                        .padding(8)
                        .background(AppColor.surfaceVariant)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                    Button {
                        saving = true
                        Task {
                            let ok = await onSubmit(stars, platform, contacted, content.trimmingCharacters(in: .whitespacesAndNewlines))
                            if !ok { saving = false }
                        }
                    } label: {
                        Text(saving ? "保存中…" : "保存")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(AppColor.brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(saving || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(18)
            }
            .navigationTitle("录入中差评")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", action: onCancel) }
            }
        }
    }
}

// MARK: - 物料报废

struct ScrapLine: Identifiable {
    var id = UUID()
    var name = ""
    var qty = "1"
    var unit = ""
    var reason = ""
    var person = ""
    var note = ""
}

struct ScrapItem: Identifiable {
    var id = ""
    var date = ""
    var items: [ScrapLine] = []
    var note = ""
    var operatorName = ""
    var canDelete = false
}

enum ScrapRepository {
    static func list(month: String) async throws -> [ScrapItem] {
        let data = try await APIClient.shared.post("scrap.list", ["month": month])
        return data.objects("list").map { row -> ScrapItem in
            var item = ScrapItem()
            item.id = row.str("id")
            item.date = row.str("date")
            item.note = row.str("note")
            item.operatorName = row.str("operator")
            item.canDelete = row.boolVal("canDelete")
            item.items = row.objects("items").map { it in
                ScrapLine(
                    id: UUID(),
                    name: it.str("name"),
                    qty: it.str("qty"),
                    unit: it.str("unit"),
                    reason: it.str("reason"),
                    person: it.str("person"),
                    note: it.str("note")
                )
            }
            return item
        }
    }

    static func save(date: String, items: [ScrapLine], note: String) async throws {
        let payloadItems: [JSON] = items.map { line in
            [
                "name": line.name,
                "qty": line.qty,
                "unit": line.unit,
                "reason": line.reason,
                "person": line.person,
                "note": line.note
            ]
        }
        _ = try await APIClient.shared.post("scrap.save", ["date": date, "items": payloadItems, "note": note])
    }

    static func remove(id: String) async throws {
        _ = try await APIClient.shared.post("scrap.remove", ["id": id])
    }
}

@MainActor
final class ScrapViewModel: ObservableObject {
    @Published var month = Fmt.currentMonth()
    @Published var items: [ScrapItem] = []
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        do {
            items = try await ScrapRepository.list(month: month)
        } catch {
            self.error = ErrText.readable(error)
        }
        loading = false
    }

    func save(date: String, lines: [ScrapLine], note: String) async -> Bool {
        do {
            try await ScrapRepository.save(date: date, items: lines, note: note)
            await load()
            return true
        } catch {
            self.error = ErrText.readable(error)
            return false
        }
    }

    func remove(id: String) async {
        do {
            try await ScrapRepository.remove(id: id)
            await load()
        } catch {
            self.error = ErrText.readable(error)
        }
    }
}

struct ScrapView: View {
    @ObservedObject var model: ScrapViewModel
    let onBack: () -> Void
    @State private var showEditor = false

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(title: "物料报废", subtitle: "报废登记与月度归档") {
                HStack(spacing: 6) {
                    Button { showEditor = true } label: {
                        Text("录入")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.2), in: Capsule())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.18), in: Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            WhitePanel {
                VStack(spacing: 0) {
                    HStack {
                        Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)) }
                        Text(model.month).font(.system(size: 14, weight: .semibold))
                        Button { shiftMonth(1) } label: { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)) }
                        Spacer()
                        Text("\(model.items.count) 条").font(.system(size: 11)).foregroundColor(AppColor.textSecondary)
                    }
                    .foregroundColor(AppColor.text)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                    ScrollView {
                        VStack(spacing: 10) {
                            if model.loading {
                                ProgressView().padding(.top, 40)
                            } else if let error = model.error {
                                ErrorStateView(message: error) { Task { await model.load() } }
                            } else if model.items.isEmpty {
                                EmptyStateView(title: "本月暂无报废记录", hint: "点击右上角「录入」登记报废产品。")
                            } else {
                                ForEach(model.items) { item in scrapCard(item) }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 30)
                    }
                }
            }
        }
        .screenBackground()
        .task { if model.items.isEmpty { await model.load() } }
        .sheet(isPresented: $showEditor) {
            ScrapEditorSheet(defaultDate: Fmt.today()) { date, lines, note in
                let ok = await model.save(date: date, lines: lines, note: note)
                if ok { showEditor = false }
                return ok
            } onCancel: { showEditor = false }
        }
    }

    private func shiftMonth(_ delta: Int) {
        guard let date = Fmt.date(from: model.month + "-01") else { return }
        let cal = Calendar.current
        if let next = cal.date(byAdding: .month, value: delta, to: date) {
            model.month = Fmt.monthKey(next)
            Task { await model.load() }
        }
    }

    private func scrapCard(_ item: ScrapItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.date).font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(item.operatorName).font(.system(size: 10.5)).foregroundColor(AppColor.textSecondary)
                if item.canDelete {
                    Button { Task { await model.remove(id: item.id) } } label: {
                        Image(systemName: "trash").font(.system(size: 11)).foregroundColor(Sem.bad)
                    }
                    .buttonStyle(.plain)
                }
            }
            ForEach(item.items) { line in
                HStack(spacing: 6) {
                    Text(line.name).font(.system(size: 12.5, weight: .medium))
                    Text("×\(line.qty)\(line.unit)")
                        .font(.system(size: 11))
                        .foregroundColor(AppColor.textSecondary)
                    Spacer()
                    if !line.reason.isEmpty {
                        Text(line.reason).font(.system(size: 10.5)).foregroundColor(Sem.warn)
                    }
                }
            }
            if !item.note.isEmpty {
                Text(item.note).font(.system(size: 11)).foregroundColor(AppColor.textSecondary)
            }
        }
        .padding(14)
        .cardSurface(radius: 20)
    }
}

private struct ScrapEditorSheet: View {
    let defaultDate: String
    let onSubmit: (String, [ScrapLine], String) async -> Bool
    let onCancel: () -> Void

    @State private var date = Date()
    @State private var lines: [ScrapLine] = [ScrapLine()]
    @State private var note = ""
    @State private var saving = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    DatePicker("报废日期", selection: $date, displayedComponents: .date)
                        .font(.system(size: 12))
                    ForEach($lines) { $line in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("产品 \(lineIndex(line))").font(.system(size: 12, weight: .semibold))
                                Spacer()
                                if lines.count > 1 {
                                    Button { lines.removeAll { $0.id == line.id } } label: {
                                        Image(systemName: "minus.circle").foregroundColor(Sem.bad)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            HStack(spacing: 8) {
                                TextField("产品名称", text: $line.name)
                                TextField("数量", text: $line.qty).frame(width: 52)
                                TextField("单位", text: $line.unit).frame(width: 46)
                            }
                            .textFieldStyle(.roundedBorder)
                            HStack(spacing: 8) {
                                TextField("报废原因", text: $line.reason)
                                TextField("责任人（可选）", text: $line.person)
                            }
                            .textFieldStyle(.roundedBorder)
                        }
                        .padding(12)
                        .background(AppColor.surfaceVariant)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    Button {
                        lines.append(ScrapLine())
                    } label: {
                        Label("添加产品", systemImage: "plus.circle")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(AppColor.primary)
                    }
                    .buttonStyle(.plain)
                    Text("备注").font(.system(size: 12, weight: .semibold))
                    TextEditor(text: $note)
                        .frame(height: 70)
                        .padding(8)
                        .background(AppColor.surfaceVariant)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button {
                        saving = true
                        Task {
                            let valid = lines.filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                            let ok = await onSubmit(Fmt.day(date), valid, note)
                            if !ok { saving = false }
                        }
                    } label: {
                        Text(saving ? "保存中…" : "提交报废")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(AppColor.brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(saving)
                }
                .padding(18)
            }
            .navigationTitle("录入 · 物料报废")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消", action: onCancel) } }
        }
        .onAppear { date = Fmt.date(from: defaultDate) ?? Date() }
    }

    private func lineIndex(_ line: ScrapLine) -> Int {
        (lines.firstIndex { $0.id == line.id } ?? 0) + 1
    }
}

// MARK: - 上新学习

struct NewProductMaterial: Identifiable {
    var id = UUID()
    var name = ""
    var storage = ""
    var rawCooked = ""
    var thaw = ""
    var shelfLife = ""
}

struct NewProduct: Identifiable {
    var id = ""
    var content = ""
    var info = ""
    var launchDate = ""
    var operatorName = ""
    var materials: [NewProductMaterial] = []
    var mixable = ""
    var maxQty = ""
    var portionQty = ""
    var heatMethod = "fry"
    var heatTime = ""
    var cradleTime = ""
}

enum NewProductRepository {
    static func list(month: String) async throws -> [NewProduct] {
        let data = try await APIClient.shared.post("newProduct.list", ["month": month])
        return data.objects("list").map { row in
            var item = NewProduct()
            item.id = row.str("id")
            item.content = row.str("content")
            item.info = row.str("info")
            item.launchDate = row.str("launchDate")
            item.operatorName = row.str("operator")
            let detail = row.dict("detail") ?? [:]
            let fry = detail.dict("fry") ?? [:]
            let heat = detail.dict("heat") ?? [:]
            item.mixable = fry.str("mixable")
            item.maxQty = fry.str("maxQty")
            item.portionQty = fry.str("portionQty")
            item.heatMethod = heat.str("method")
            item.heatTime = heat.str("time")
            item.cradleTime = heat.str("cradleTime")
            item.materials = (detail["materials"] as? [JSON] ?? []).map { m in
                NewProductMaterial(
                    id: UUID(),
                    name: m.str("name"),
                    storage: m.str("storage"),
                    rawCooked: m.str("rawCooked"),
                    thaw: m.str("thaw"),
                    shelfLife: m.str("shelfLife")
                )
            }
            return item
        }
    }

    static func save(id: String, content: String, info: String, launchDate: String, detail: JSON) async throws {
        var payload: JSON = ["content": content, "info": info, "launchDate": launchDate, "detail": detail]
        if !id.isEmpty { payload["id"] = id }
        _ = try await APIClient.shared.post("newProduct.save", payload)
    }

    static func remove(id: String) async throws {
        _ = try await APIClient.shared.post("newProduct.remove", ["id": id])
    }
}

@MainActor
final class NewLearnViewModel: ObservableObject {
    @Published var month = Fmt.currentMonth()
    @Published var items: [NewProduct] = []
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        do {
            items = try await NewProductRepository.list(month: month)
        } catch {
            self.error = ErrText.readable(error)
        }
        loading = false
    }
}

struct NewLearnView: View {
    @ObservedObject var model: NewLearnViewModel
    let isSuper: Bool
    let onBack: () -> Void
    @State private var showEditor = false
    @State private var editTarget: NewProduct?

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(title: "上新学习", subtitle: "新品资料与操作要点") {
                HStack(spacing: 6) {
                    if isSuper {
                        Button { editTarget = nil; showEditor = true } label: {
                            Text("录入")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.2), in: Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.18), in: Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            WhitePanel {
                ScrollView {
                    VStack(spacing: 10) {
                        if model.loading {
                            ProgressView().padding(.top, 40)
                        } else if let error = model.error {
                            ErrorStateView(message: error) { Task { await model.load() } }
                        } else if model.items.isEmpty {
                            EmptyStateView(title: "本月暂无新品资料", hint: "店长录入后员工可在这里学习。")
                        } else {
                            ForEach(model.items) { item in productCard(item) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
            }
        }
        .screenBackground()
        .task { if model.items.isEmpty { await model.load() } }
        .sheet(isPresented: $showEditor) {
            NewProductEditorSheet(existing: editTarget) { content, info, launch, detail in
                do {
                    try await NewProductRepository.save(id: editTarget?.id ?? "", content: content, info: info, launchDate: launch, detail: detail)
                    showEditor = false
                    editTarget = nil
                    await model.load()
                } catch {
                    model.error = ErrText.readable(error)
                }
            } onCancel: { showEditor = false }
        }
    }

    private func productCard(_ item: NewProduct) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(item.content)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(AppColor.text)
                Spacer()
                Text("上市 \(item.launchDate)")
                    .font(.system(size: 10))
                    .foregroundColor(AppColor.primary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(AppColor.primaryContainer, in: Capsule())
            }
            if !item.info.isEmpty {
                Text(item.info)
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textSecondary)
            }
            if !item.materials.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("物料准备").font(.system(size: 11, weight: .semibold))
                    ForEach(item.materials) { m in
                        Text("\(m.name) · 存放 \(m.storage) · 解冻 \(m.thaw) · 效期 \(m.shelfLife)")
                            .font(.system(size: 10.5))
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
            }
            HStack(spacing: 8) {
                if !item.maxQty.isEmpty { infoChip("单锅上限 \(item.maxQty)") }
                if !item.portionQty.isEmpty { infoChip("每份 \(item.portionQty)") }
                if !item.heatTime.isEmpty { infoChip("加热 \(item.heatTime)") }
            }
            if isSuper {
                HStack {
                    Spacer()
                    Button("删除") {
                        Task {
                            try? await NewProductRepository.remove(id: item.id)
                            await model.load()
                        }
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Sem.bad)
                }
            }
        }
        .padding(14)
        .cardSurface(radius: 20)
    }

    private func infoChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5))
            .foregroundColor(AppColor.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(AppColor.surfaceVariant, in: Capsule())
    }
}

private struct NewProductEditorSheet: View {
    let existing: NewProduct?
    let onSubmit: (String, String, String, JSON) async -> Void
    let onCancel: () -> Void

    @State private var content = ""
    @State private var info = ""
    @State private var launch = Date()
    @State private var saving = false

    var body: some View {
        NavigationView {
            Form {
                Section("基础信息") {
                    TextField("产品内容 / 标题", text: $content)
                    TextField("说明", text: $info)
                    DatePicker("上市日期", selection: $launch, displayedComponents: .date)
                }
            }
            .navigationTitle(existing == nil ? "录入新品" : "编辑新品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "保存中…" : "保存") {
                        saving = true
                        Task {
                            await onSubmit(content, info, Fmt.day(launch), ["materials": [], "fry": [:], "heat": ["method": "fry", "time": "", "cradleTime": ""]])
                            saving = false
                        }
                    }
                    .disabled(saving || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .onAppear {
            if let item = existing {
                content = item.content
                info = item.info
                launch = Fmt.date(from: item.launchDate) ?? Date()
            }
        }
    }
}

// MARK: - 涨薪申请

struct RaiseItem: Identifiable {
    var id = ""
    var staffName = ""
    var post = ""
    var advanced = ""
    var note = ""
    var status = "pending"
    var reviewer = ""
    var reviewNote = ""
    var createdAt = ""
}

enum RaiseRepository {
    static func list() async throws -> (isSuper: Bool, items: [RaiseItem]) {
        let data = try await APIClient.shared.post("raise.list")
        let items = data.objects("list").map { row in
            RaiseItem(
                id: row.str("id"),
                staffName: row.str("staffName"),
                post: row.str("post"),
                advanced: row.str("advanced"),
                note: row.str("note"),
                status: row.str("status"),
                reviewer: row.str("reviewer"),
                reviewNote: row.str("reviewNote"),
                createdAt: row.str("createdAt")
            )
        }
        return (data.boolVal("isSuper"), items)
    }

    static func submit(post: String, advanced: String, note: String) async throws {
        _ = try await APIClient.shared.post("raise.submit", ["post": post, "advanced": advanced, "note": note])
    }

    static func review(id: String, approved: Bool, note: String) async throws {
        _ = try await APIClient.shared.post("raise.review", [
            "id": id,
            "status": approved ? "approved" : "rejected",
            "reviewNote": note
        ])
    }
}

@MainActor
final class RaiseViewModel: ObservableObject {
    @Published var isSuper = false
    @Published var items: [RaiseItem] = []
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        do {
            let data = try await RaiseRepository.list()
            isSuper = data.isSuper
            items = data.items
        } catch {
            self.error = ErrText.readable(error)
        }
        loading = false
    }

    func submit(post: String, advanced: String, note: String) async -> Bool {
        do {
            try await RaiseRepository.submit(post: post, advanced: advanced, note: note)
            await load()
            return true
        } catch {
            self.error = ErrText.readable(error)
            return false
        }
    }

    func review(id: String, approved: Bool, note: String) async {
        do {
            try await RaiseRepository.review(id: id, approved: approved, note: note)
            await load()
        } catch {
            self.error = ErrText.readable(error)
        }
    }
}

struct RaiseView: View {
    @ObservedObject var model: RaiseViewModel
    let onBack: () -> Void
    @State private var showApply = false
    @State private var reviewTarget: RaiseItem?
    @State private var reviewNote = ""

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(title: "涨薪申请", subtitle: "岗位鉴定与审批进度") {
                HStack(spacing: 6) {
                    if !model.isSuper {
                        Button { showApply = true } label: {
                            Text("提交申请")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.2), in: Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.18), in: Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            WhitePanel {
                ScrollView {
                    VStack(spacing: 10) {
                        if !model.isSuper {
                            Text("涨薪申请请与 18 日前发起，28 日前进行岗位鉴定，鉴定通过后次月生效。")
                                .font(.system(size: 11))
                                .foregroundColor(AppColor.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if model.loading {
                            ProgressView().padding(.top, 40)
                        } else if let error = model.error {
                            ErrorStateView(message: error) { Task { await model.load() } }
                        } else if model.items.isEmpty {
                            EmptyStateView(title: model.isSuper ? "暂无涨薪申请" : "还没有提交过涨薪申请", hint: model.isSuper ? "员工提交后会显示在这里。" : "点击右上角提交申请。")
                        } else {
                            ForEach(model.items) { item in raiseCard(item) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
                }
            }
        }
        .screenBackground()
        .task { if model.items.isEmpty { await model.load() } }
        .sheet(isPresented: $showApply) {
            RaiseApplySheet { post, advanced, note in
                let ok = await model.submit(post: post, advanced: advanced, note: note)
                if ok { showApply = false }
                return ok
            } onCancel: { showApply = false }
        }
        .alert("审批涨薪申请", isPresented: Binding(get: { reviewTarget != nil }, set: { if !$0 { reviewTarget = nil } })) {
            TextField("审批备注（可选）", text: $reviewNote)
            Button("驳回", role: .destructive) { review(false) }
            Button("通过") { review(true) }
            Button("取消", role: .cancel) { reviewTarget = nil }
        }
    }

    private func review(_ approved: Bool) {
        guard let target = reviewTarget else { return }
        let note = reviewNote
        reviewTarget = nil
        reviewNote = ""
        Task { await model.review(id: target.id, approved: approved, note: note) }
    }

    private func raiseCard(_ item: RaiseItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                if model.isSuper {
                    Text(item.staffName).font(.system(size: 13.5, weight: .bold))
                } else {
                    Text(item.post + (item.advanced.isEmpty ? "" : " · \(item.advanced)"))
                        .font(.system(size: 13.5, weight: .bold))
                }
                Spacer()
                StatusBadge(text: statusText(item.status), kind: statusKind(item.status))
            }
            if model.isSuper {
                Text(item.post + (item.advanced.isEmpty ? "" : " · \(item.advanced)"))
                    .font(.system(size: 11.5))
                    .foregroundColor(AppColor.textSecondary)
            }
            if !item.note.isEmpty {
                Text(item.note).font(.system(size: 11)).foregroundColor(AppColor.textSecondary)
            }
            HStack {
                Text(String(item.createdAt.prefix(10))).font(.system(size: 10)).foregroundColor(AppColor.textSecondary)
                Spacer()
                if model.isSuper && item.status == "pending" {
                    Button("审批") { reviewNote = ""; reviewTarget = item }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(AppColor.primary)
                }
            }
            if !item.reviewNote.isEmpty {
                Text("审批备注：\(item.reviewNote)").font(.system(size: 10.5)).foregroundColor(AppColor.textSecondary)
            }
        }
        .padding(14)
        .cardSurface(radius: 20)
    }

    private func statusText(_ status: String) -> String {
        switch status {
        case "approved": return "已通过"
        case "rejected": return "已驳回"
        default: return "待审批"
        }
    }

    private func statusKind(_ status: String) -> BadgeKind {
        switch status {
        case "approved": return .ok
        case "rejected": return .bad
        default: return .warn
        }
    }
}

private struct RaiseApplySheet: View {
    let onSubmit: (String, String, String) async -> Bool
    let onCancel: () -> Void
    @State private var post = "前台"
    @State private var advanced = ""
    @State private var note = ""
    @State private var saving = false
    private let posts = ["前台", "煎制站", "炸鸡站", "汉堡站"]
    private let advancedOptions = ["腌制站", "值班管理"]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("岗位鉴定方向").font(.system(size: 12, weight: .semibold))
                    chipRow(posts, selection: $post)
                    Text("进阶鉴定（可选）").font(.system(size: 12, weight: .semibold))
                    chipRow([""] + advancedOptions, selection: $advanced, label: { $0.isEmpty ? "不申请" : $0 })
                    Text("申请说明").font(.system(size: 12, weight: .semibold))
                    TextEditor(text: $note)
                        .frame(height: 100)
                        .padding(8)
                        .background(AppColor.surfaceVariant)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button {
                        saving = true
                        Task {
                            let ok = await onSubmit(post, advanced, note)
                            if !ok { saving = false }
                        }
                    } label: {
                        Text(saving ? "提交中…" : "提交申请")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(AppColor.brandGradient)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(saving)
                }
                .padding(18)
            }
            .navigationTitle("涨薪申请")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消", action: onCancel) } }
        }
    }

    private func chipRow(_ options: [String], selection: Binding<String>, label: ((String) -> String)? = nil) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection.wrappedValue = option
                    } label: {
                        Text(label?(option) ?? option)
                            .font(.system(size: 11))
                            .foregroundColor(selection.wrappedValue == option ? .white : AppColor.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(selection.wrappedValue == option ? AnyShapeStyle(AppColor.primary) : AnyShapeStyle(AppColor.surfaceVariant))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - 匿名反馈

enum FeedbackRepository {
    static func submit(content: String) async throws {
        _ = try await APIClient.shared.post("feedback.submit", ["content": content])
    }
}

struct FeedbackView: View {
    let onBack: () -> Void
    @State private var content = ""
    @State private var saving = false
    @State private var submitted = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            RedPageHeader(title: "匿名反馈", subtitle: "仅展示反馈内容，不展示提交人") {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.18), in: Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            WhitePanel {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if submitted {
                            VStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 44))
                                    .foregroundColor(Sem.ok)
                                Text("反馈已提交")
                                    .font(.system(size: 18, weight: .bold))
                                Text("店长会收到匿名提醒，并通过站内消息回复你。")
                                    .font(.system(size: 12))
                                    .foregroundColor(AppColor.textSecondary)
                                    .multilineTextAlignment(.center)
                                Button("再写一条") {
                                    content = ""
                                    submitted = false
                                }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(AppColor.primary)
                                .padding(.top, 6)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 50)
                        } else {
                            Text("反馈内容")
                                .font(.system(size: 12, weight: .semibold))
                            TextEditor(text: $content)
                                .frame(minHeight: 180)
                                .padding(10)
                                .background(AppColor.surfaceVariant)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(alignment: .topLeading) {
                                    if content.isEmpty {
                                        Text("写下你的建议或问题，最多 500 字…")
                                            .font(.system(size: 12))
                                            .foregroundColor(AppColor.textSecondary.opacity(0.6))
                                            .padding(16)
                                            .allowsHitTesting(false)
                                    }
                                }
                            Text("\(content.count)/500")
                                .font(.system(size: 10))
                                .foregroundColor(AppColor.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            if let error {
                                Text(error).font(.system(size: 11)).foregroundColor(Sem.bad)
                            }
                            Button {
                                submit()
                            } label: {
                                Text(saving ? "提交中…" : "匿名提交")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(AppColor.brandGradient)
                                    .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .disabled(saving || content.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 || content.count > 500)
                            HStack(spacing: 6) {
                                Image(systemName: "lock.shield")
                                Text("提交人信息仅用于留痕，不会展示给任何人。")
                            }
                            .font(.system(size: 10.5))
                            .foregroundColor(AppColor.textSecondary)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .screenBackground()
    }

    private func submit() {
        saving = true
        error = nil
        Task {
            do {
                try await FeedbackRepository.submit(content: content.trimmingCharacters(in: .whitespacesAndNewlines))
                saving = false
                submitted = true
            } catch {
                saving = false
                self.error = ErrText.readable(error)
            }
        }
    }
}
