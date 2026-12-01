import ServiceManagement
import SwiftUI

@main
struct NotchHubApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            PreferencesView()
        }
    }
}

enum LoginItemControl {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        if enabled {
            try? SMAppService.mainApp.register()
        } else {
            try? SMAppService.mainApp.unregister()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notch: NotchWindowController?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        LoginItemControl.setEnabled(true)
        setupStatusItem()
        notch = NotchWindowController()
        notch?.show()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem?.button else { return }
        button.image = NSImage(systemSymbolName: "menubar.rectangle", accessibilityDescription: "NotchHub")
        button.image?.isTemplate = true

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Apri l'hub", action: #selector(openHub), target: self))
        menu.addItem(NSMenuItem.separator())
        let autoStart = NSMenuItem(title: "Avvia automaticamente all'accesso",
                                   action: #selector(toggleAutoStart(_:)), target: self)
        autoStart.state = LoginItemControl.isEnabled ? .on : .off
        menu.addItem(autoStart)
        menu.addItem(NSMenuItem(title: "Impostazioni…", action: #selector(openSettings), target: self))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Esci da NotchHub", action: #selector(quit), target: self))
        statusItem?.menu = menu
    }

    @objc private func openHub() {
        notch?.expand()
    }

    @objc private func toggleAutoStart(_ sender: NSMenuItem) {
        let newValue = sender.state != .on
        LoginItemControl.setEnabled(newValue)
        sender.state = newValue ? .on : .off
    }

    @objc private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

struct PreferencesView: View {
    @State private var autoStart = LoginItemControl.isEnabled

    var body: some View {
        VStack(spacing: 12) {
            Text("NotchHub").font(.title)
            Toggle("Avvia automaticamente all'accesso", isOn: $autoStart)
                .onChange(of: autoStart) { _, newValue in
                    LoginItemControl.setEnabled(newValue)
                }
            Text("Avvicina il cursore al notch (in alto al centro) per aprire l'hub.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(width: 340, height: 140)
        .padding()
    }
}
