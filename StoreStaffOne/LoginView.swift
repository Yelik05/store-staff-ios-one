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
        ZStack {
            AppColor.heroGradient.ignoresSafeArea()
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 320, height: 320)
                .blur(radius: 8)
                .offset(x: 150, y: -300)
            Circle()
                .fill(AppColor.brandGold.opacity(0.18))
                .frame(width: 280, height: 280)
                .blur(radius: 14)
                .offset(x: -160, y: 340)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.white.opacity(0.96))
                        .frame(width: 70, height: 70)
                        .overlay(
                            Text("塔")
                                .font(.system(size: 32, weight: .black))
                                .foregroundColor(AppColor.primary)
                        )
                        .shadow(color: Color.black.opacity(0.16), radius: 18, x: 0, y: 10)
                        .padding(.top, 68)

                    Text(AppConfig.appName)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.top, 18)
                    Text("员工与管理者的门店工作台")
                        .font(.system(size: 12.5))
                        .foregroundColor(.white.opacity(0.78))
                        .padding(.top, 7)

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
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: Color.black.opacity(0.18), radius: 26, x: 0, y: 14)
                .padding(.top, 30)

                Text("登录状态由服务器 Token 维持，有效期 30 天")
                    .font(.ssCaption)
                    .foregroundColor(.white.opacity(0.62))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 20)

                Spacer().frame(height: 48)
                }
                .padding(.horizontal, 22)
            }
        }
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
