//
//  ExtrainApp.swift
//  Extrain
//

import SwiftUI

@main
struct ExtrainApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
        }
    }
}
