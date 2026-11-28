import SwiftUI

struct LoginView: View {
    let onLoggedIn: () -> Void

    @State private var phone = ""
    @State private var password = ""
    @State private var loading = false
    @State private var error: String?
    @FocusState private var focusedField: Field?

    private enum Field {
        case phone, password
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(AppColor.brandGradient)
                        .frame(width: 58, height: 58)
                        .overlay(
                            Text("塔")
                                .font(.system(size: 27, weight: .bold))
                                .foregroundColor(.white)
                        )
                        .shadow(color: AppColor.primary.opacity(0.3), radius: 16, x: 0, y: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AppConfig.appName)
                            .font(.ssTitle3)
                            .foregroundColor(AppColor.text)
                        Text("员工端 · 原生版")
                            .font(.ssSmall)
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
                .padding(.top, 64)

                Text("欢迎回来")
                    .font(.ssDisplay)
                    .foregroundColor(AppColor.text)
                    .padding(.top, 38)
                Text("使用门店账号登录，查看任务、排班与消息。")
                    .font(.ssBody14)
                    .foregroundColor(AppColor.textSecondary)
                    .padding(.top, 6)

                VStack(alignment: .leading, spacing: 14) {
                    inputBlock(title: "手机号") {
                        TextField("请输入 11 位手机号", text: $phone)
                            .keyboardType(.numberPad)
                            .textContentType(.telephoneNumber)
                            .focused($focusedField, equals: .phone)
                            .disabled(loading)
                            .onChange(of: phone) { value in
                                let digits = String(value.filter { $0.isNumber }.prefix(11))
                                if digits != value { phone = digits }
                                error = nil
                            }
                    }

                    inputBlock(title: "密码") {
                        SecureField("请输入密码", text: $password)
                            .textContentType(.password)
                            .focused($focusedField, equals: .password)
                            .disabled(loading)
                            .submitLabel(.done)
                            .onSubmit { submit() }
                            .onChange(of: password) { _ in error = nil }
                    }

                    if let error = error {
                        Text(error)
                            .font(.ssSmall)
                            .foregroundColor(Sem.bad)
                    }

                    Button(action: submit) {
                        ZStack {
                            if loading {
                                ProgressView().progressViewStyle(.circular).tint(.white)
                            } else {
                                Text("登录")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            ZStack {
                                AppColor.primary.opacity(loading ? 0.7 : 1)
                                AppColor.brandGradient.opacity(loading ? 0 : 1)
                            }
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: AppColor.primary.opacity(loading ? 0 : 0.32), radius: 16, x: 0, y: 8)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(loading)
                    .padding(.top, 4)
                }
                .padding(18)
                .glassSurface()
                .padding(.top, 30)

                Text("登录状态由服务器 Token 维持，有效期 30 天")
                    .font(.ssCaption)
                    .foregroundColor(AppColor.textSecondary)
                    .padding(.top, 18)

                Spacer().frame(height: 48)
            }
            .padding(.horizontal, 22)
        }
        .background(AppBackdrop())
        .onTapGesture { focusedField = nil }
    }

    /// 表单输入块：标题 + 内嵌圆角输入框。
    private func inputBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.ssCaption)
                .foregroundColor(AppColor.textSecondary)
            content()
                .font(.ssBody)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(AppColor.surfaceVariant)
                .clipShape(RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                        .strokeBorder(AppColor.outline.opacity(0.7), lineWidth: 0.7)
                )
        }
    }

    private func submit() {
        guard !loading else { return }
        focusedField = nil
        let phoneOk = phone.range(of: "^1[3-9]\\d{9}$", options: .regularExpression) != nil
        if !phoneOk {
            error = "请输入正确的 11 位手机号"
            return
        }
        if password.isEmpty {
            error = "请输入密码"
            return
        }
        loading = true
        error = nil
        Task {
            do {
                try await AuthRepository.login(phone: phone, password: password)
                loading = false
                password = ""
                PushRegistry.registerIfNeeded()
                onLoggedIn()
            } catch {
                loading = false
                self.error = ErrText.readable(error)
            }
        }
    }
}
