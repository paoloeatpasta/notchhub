import AVFoundation
import Foundation
import IOKit
import SwiftUI

// MARK: - Tema e dimensioni pannello (persistite in UserDefaults)

final class Theme: ObservableObject {
    static let shared = Theme()
    @AppStorage("lightTheme") var light = false
}

final class PanelConfig: ObservableObject {
    static let shared = PanelConfig()
    @AppStorage("panelWidth") var width: Double = 380
    @AppStorage("panelHeight") var height: Double = 440
}

// MARK: - Volume (osascript) e luminosita' (IOKit)

enum VolumeControl {
    private static let osascript = URL(fileURLWithPath: "/usr/bin/osascript")

    static func get() -> Float {
        let process = Process()
        process.executableURL = osascript
        process.arguments = ["-e", "output volume of (get volume settings)"]
        let pipe = Pipe()
        process.standardOutput = pipe
        guard (try? process.run()) != nil else { return 0 }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Float(String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespaces) ?? "0") ?? 0
    }

    static func set(_ value: Float) {
        let process = Process()
        process.executableURL = osascript
        process.arguments = ["-e", "set volume output volume \(Int(max(0, min(100, value))))"]
        try? process.run()
    }
}

enum DisplayControl {
    static func brightness() -> Float {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == KERN_SUCCESS else { return 1 }
        var value: Float = 1
        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            IODisplayGetFloatParameter(service, 0, kIODisplayBrightnessKey, &value)
            IOObjectRelease(service)
        }
        IOObjectRelease(iterator)
        return value
    }

    static func setBrightness(_ value: Float) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == KERN_SUCCESS else { return }
        let clamped = max(0, min(1, value))
        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            IODisplaySetFloatParameter(service, 0, kIODisplayBrightnessKey, clamped)
            IOObjectRelease(service)
        }
        IOObjectRelease(iterator)
    }
}

// MARK: - Specchietto webcam

struct CameraMirrorView: NSViewRepresentable {
    func makeNSView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.start()
        return view
    }

    func updateNSView(_ nsView: PreviewView, context: Context) {}

    func dismantleNSView(_ nsView: PreviewView, coordinator: ()) {
        nsView.stop()
    }

    final class PreviewView: NSView {
        private var session: AVCaptureSession?
        private var previewLayer: AVCaptureVideoPreviewLayer?

        func start() {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                guard granted else { return }
                DispatchQueue.main.async { self.setup() }
            }
        }

        private func setup() {
            let session = AVCaptureSession()
            session.sessionPreset = .medium
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
                  let input = try? AVCaptureDeviceInput(device: device) else { return }
            if session.canAddInput(input) { session.addInput(input) }
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.videoGravity = .resizeAspectFill
            layer.cornerRadius = 10
            layer.masksToBounds = true
            wantsLayer = true
            self.layer?.addSublayer(layer)
            previewLayer = layer
            self.session = session
            session.startRunning()
        }

        func stop() {
            session?.stopRunning()
        }

        override func layout() {
            super.layout()
            previewLayer?.frame = bounds
        }
    }
}

// MARK: - Tab Sistema

struct SystemTab: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var panel = PanelConfig.shared
    @State private var volume: Double = Double(VolumeControl.get())
    @State private var brightness: Double = Double(DisplayControl.brightness())

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Volume", systemImage: "speaker.wave.2.fill").font(.headline)
                    Slider(value: $volume, in: 0...100, step: 1) { editing in
                        if !editing { VolumeControl.set(Float(volume)) }
                    }
                    Text("\(Int(volume))%").font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Label("Luminosità", systemImage: "sun.max.fill").font(.headline)
                    Slider(value: $brightness, in: 0.05...1, step: 0.05) { editing in
                        if !editing { DisplayControl.setBrightness(Float(brightness)) }
                    }
                    Text("\(Int(brightness * 100))%").font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Tema chiaro", isOn: $theme.light)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dimensioni pannello").font(.headline)
                    HStack {
                        Text("Larghezza").frame(width: 72, alignment: .leading)
                        Slider(value: $panel.width, in: 300...600, step: 10)
                        Text("\(Int(panel.width))").frame(width: 36, alignment: .trailing)
                    }
                    HStack {
                        Text("Altezza").frame(width: 72, alignment: .leading)
                        Slider(value: $panel.height, in: 300...700, step: 10)
                        Text("\(Int(panel.height))").frame(width: 36, alignment: .trailing)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Specchietto webcam").font(.headline)
                    CameraMirrorView().frame(height: 150)
                }
            }
            .padding()
        }
    }
}
