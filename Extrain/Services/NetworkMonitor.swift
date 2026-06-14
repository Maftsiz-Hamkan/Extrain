//
//  NetworkMonitor.swift
//  Extrain
//

import Foundation
import Network
import Observation

@MainActor
@Observable
final class NetworkMonitor {

    static let shared = NetworkMonitor()

    private(set) var isConnected = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.extrain.network-monitor")
    private var onReconnect: (() -> Void)?

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                let wasConnected = self.isConnected
                self.isConnected = connected
                if !wasConnected && connected {
                    self.onReconnect?()
                }
            }
        }
        monitor.start(queue: queue)
    }

    func setOnReconnect(_ handler: @escaping () -> Void) {
        onReconnect = handler
    }
}
