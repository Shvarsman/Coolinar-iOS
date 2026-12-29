import SwiftUI

struct AuthView: View {
    enum Mode: String, CaseIterable {
        case signIn = "Вход"
        case signUp = "Регистрация"
    }

    @Environment(\.dismiss) private var dismiss
    let authManager: AuthManager

    private enum AuthField: Hashable {
        case displayName, email, password
    }

    @State private var mode: Mode = .signIn
    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @FocusState private var focusedField: AuthField?

    var body: some View {
        NavigationStack {
            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(spacing: 20) {
                        headerCard

                        Picker("Режим", selection: $mode) {
                            ForEach(Mode.allCases, id: \.self) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)

                        formCard

                        if let error = authManager.errorMessage {
                            statusBanner(text: error, isError: true)
                        }

                        if let info = authManager.infoMessage {
                            statusBanner(text: info, isError: false)
                        }

                        actionsSection
                    }
                    .padding()
                }
                .onChange(of: focusedField) { _, field in
                    guard let field else { return }
                    Task {
                        try? await Task.sleep(for: .milliseconds(180))
                        withAnimation(.easeOut(duration: 0.25)) {
                            scrollProxy.scrollTo(field, anchor: .center)
                        }
                    }
                }
            }
            .background(CoolinarTheme.warmBackground.ignoresSafeArea())
            .navigationTitle("Аккаунт Coolinar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                authManager.errorMessage = nil
                authManager.infoMessage = nil
            }
            .onChange(of: mode) { _, _ in
                authManager.errorMessage = nil
                authManager.infoMessage = nil
            }
            .coolinarKeyboardDismissable()
        }
    }

    private var headerCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "icloud.and.arrow.up.fill")
                .font(.system(size: 38))
                .foregroundStyle(.primary)
                .frame(width: 70, height: 70)
                .background(CoolinarTheme.neutralSoft, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            Text("Облако для вашей кухни")
                .font(.title3.weight(.bold))

            Text("Сохраняйте рецепты и запасы в облаке и делитесь общим списком покупок с семьёй.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    private var formCard: some View {
        VStack(spacing: 14) {
            if mode == .signUp {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Имя")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Например, Дидар", text: $displayName)
                        .textContentType(.name)
                        .focused($focusedField, equals: .displayName)
                        .padding(12)
                        .background(CoolinarTheme.warmBackground, in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerSmall, style: .continuous))
                }
                .id(AuthField.displayName)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Email")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("name@example.com", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .email)
                    .padding(12)
                    .background(CoolinarTheme.warmBackground, in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerSmall, style: .continuous))
            }
            .id(AuthField.email)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Пароль")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if mode == .signUp {
                        Text("Минимум 6 символов")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                SecureField("••••••••", text: $password)
                    .textContentType(mode == .signUp ? .newPassword : .password)
                    .focused($focusedField, equals: .password)
                    .padding(12)
                    .background(CoolinarTheme.warmBackground, in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerSmall, style: .continuous))
            }
            .id(AuthField.password)

            if mode == .signIn {
                HStack {
                    Spacer()
                    Button("Забыли пароль?") {
                        Task {
                            _ = await authManager.resetPassword(email: email)
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .disabled(authManager.isLoading)
                }
            }
        }
        .coolinarCardStyle()
    }

    private var actionsSection: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    let success: Bool
                    switch mode {
                    case .signIn:
                        success = await authManager.signIn(email: email, password: password)
                    case .signUp:
                        success = await authManager.signUp(email: email, password: password, displayName: displayName)
                    }
                    if success {
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if authManager.isLoading {
                        ProgressView()
                            .tint(CoolinarTheme.accentForeground)
                    }
                    Text(mode == .signIn ? "Войти" : "Создать аккаунт")
                        .font(.body.weight(.semibold))
                }
                .foregroundStyle(CoolinarTheme.accentForeground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(CoolinarTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(authManager.isLoading || !authManager.isConfigured)

            Button {
                dismiss()
            } label: {
                Text("Продолжить офлайн")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .disabled(authManager.isLoading)

            if !authManager.isConfigured {
                Text("SupabaseConfig.plist не найден — доступен только офлайн-режим.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func statusBanner(text: String, isError: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? CoolinarTheme.destructive : CoolinarTheme.positive)
            Text(text)
                .font(.caption)
                .foregroundStyle(isError ? CoolinarTheme.destructive : Color.primary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            (isError ? CoolinarTheme.destructive : CoolinarTheme.positive).opacity(0.1),
            in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerSmall, style: .continuous)
        )
    }
}
