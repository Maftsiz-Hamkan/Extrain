//
//  ExtrainApp.swift
//  Extrain
//

import SwiftUI

@main
struct ExtrainApp: App {
    @State private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                // Completes the OAuth flow initiated by "Continue with Google"
                // in LoginView. Supabase redirects back to the app via the
                // custom scheme (SupabaseConfig.redirectURL); without this the
                // callback was dropped and Google sign-in never completed.
                // Only fires for the app's custom URL scheme — email/password
                // auth is unaffected.
                .onOpenURL { url in
                    appState.handleOpenURL(url)
                }
        }
        .onChange(of: scenePhase) { _, phase in
            // Persist any debounced cache writes when leaving the foreground so
            // a suspend/terminate can't drop the latest live-workout edits.
            if phase != .active {
                Task { await appState.flushPendingData() }
            }
        }
    }
}
