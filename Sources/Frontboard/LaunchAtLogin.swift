import ServiceManagement
import SwiftUI

@MainActor
final class LaunchAtLogin: ObservableObject {
    static let shared = LaunchAtLogin()

    @Published var isEnabled: Bool {
        didSet { apply() }
    }

    private init() {
        self.isEnabled = SMAppService.mainApp.status == .enabled
    }

    private func apply() {
        do {
            if isEnabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            isEnabled = SMAppService.mainApp.status == .enabled
        }
    }
}
