//
//  LoginView.swift
//  Extrain
//

import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL

    private enum Mode { case signIn, signUp }

    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isWorking = false
    @State private var infoMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header

                modeSwitcher

                VStack(spacing: 14) {
                    emailField
                    passwordField
                }

                if let infoMessage {
                    Text(infoMessage)
                        .font(.footnote)
                        .foregroundStyle(ExTrainTheme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                PrimaryButton(
                    title: mode == .signIn ? "Sign In" : "Create Account",
                    isLoading: isWorking,
                    isEnabled: isFormValid
                ) {
                    Task { await submit() }
                }

                dividerRow

                Button {
                    Task { await signInWithGoogle() }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "globe")
                        Text("Continue with Google")
                            .font(.headline)
                    }
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.top, 60)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Subviews

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "bolt.heart.fill")
                .font(.system(size: 52))
                .foregroundStyle(ExTrainTheme.accentGradient)
            Text("ExTrain")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)
            Text(mode == .signIn ? "Welcome back" : "Create your account")
                .font(.subheadline)
                .foregroundStyle(ExTrainTheme.textSecondary)
        }
    }

    private var modeSwitcher: some View {
        Picker("", selection: $mode) {
            Text("Sign In").tag(Mode.signIn)
            Text("Sign Up").tag(Mode.signUp)
        }
        .pickerStyle(.segmented)
        .onChange(of: mode) { _, _ in infoMessage = nil }
    }

    private var emailField: some View {
        TextField("Email", text: $email)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(14)
            .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
            .foregroundStyle(ExTrainTheme.textPrimary)
    }

    private var passwordField: some View {
        HStack {
            Group {
                if showPassword {
                    TextField("Password", text: $password)
                } else {
                    SecureField("Password", text: $password)
                }
            }
            // Intentionally NOT using .password/.newPassword content types — the
            // strong-password overlay can block typing in the Simulator.
            .textContentType(.none)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            Button {
                showPassword.toggle()
            } label: {
                Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
        .foregroundStyle(ExTrainTheme.textPrimary)
    }

    private var dividerRow: some View {
        HStack {
            Rectangle().fill(ExTrainTheme.separator).frame(height: 1)
            Text("or").font(.footnote).foregroundStyle(ExTrainTheme.textTertiary)
            Rectangle().fill(ExTrainTheme.separator).frame(height: 1)
        }
    }

    // MARK: - Validation

    private var isFormValid: Bool {
        email.contains("@") && password.count >= 6
    }

    // MARK: - Actions

    private func submit() async {
        guard isFormValid else { return }
        isWorking = true
        infoMessage = nil
        defer { isWorking = false }

        do {
            if mode == .signIn {
                _ = try await appState.supabase.signIn(email: email, password: password)
                Haptics.success()
                await appState.didSignIn()
            } else {
                let hasSession = try await appState.supabase.signUp(email: email, password: password)
                if hasSession {
                    Haptics.success()
                    await appState.didSignIn()
                } else {
                    infoMessage = "Check your inbox to confirm your email, then sign in."
                    mode = .signIn
                }
            }
        } catch {
            appState.handle(error)
        }
    }

    private func signInWithGoogle() async {
        do {
            let url = try appState.supabase.googleOAuthURL()
            openURL(url)
        } catch {
            appState.handle(error)
        }
    }
}
