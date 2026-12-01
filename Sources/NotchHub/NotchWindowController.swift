import AppKit
import Combine
import SwiftUI

final class NotchWindowController: NSObject {
    private var window: NSWindow!
    private var hosting: NSHostingController<HubRootView>!
    private var collapsedFrame = NSRect.zero
    private var expandedFrame = NSRect.zero
    private(set) var isExpanded = false
    private var collapseWorkItem: DispatchWorkItem?
    private var monitors: [Any] = []
    private var cancellables = Set<AnyCancellable>()
    private let tracking = TrackingDelegate()

    func show() {
        guard let screen = NSScreen.main else { return }

        let notchHeight = screen.safeAreaInsets.top
        let frame = screen.frame
        let closedWidth: CGFloat = notchHeight > 0 ? 200 : 170
        let closedHeight: CGFloat = notchHeight > 0 ? notchHeight : 8

        collapsedFrame = NSRect(x: frame.midX - closedWidth / 2,
                                y: frame.maxY - closedHeight,
                                width: closedWidth, height: closedHeight)

        window = NSWindow(contentRect: collapsedFrame,
                          styleMask: [.borderless, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "NotchHub"
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true

        hosting = NSHostingController(rootView: HubRootView())
        window.contentViewController = hosting
        hosting.view.wantsLayer = true
        hosting.view.layer?.cornerRadius = 16
        hosting.view.layer?.masksToBounds = true

        window.setFrame(collapsedFrame, display: true)
        window.orderFrontRegardless()

        tracking.onEnter = { [weak self] in self?.cancelCollapse() }
        tracking.onExit = { [weak self] in self?.scheduleCollapse() }
        hosting.view.addTrackingArea(NSTrackingArea(
            rect: hosting.view.bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: tracking, userInfo: nil))

        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved, handler: { [weak self] event in
            self?.handleMouseMoved()
            return event
        }) { monitors.append(monitor) }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved, handler: { [weak self] _ in
            self?.handleMouseMoved()
        }) { monitors.append(monitor) }

        PanelConfig.shared.$width
            .combineLatest(PanelConfig.shared.$height)
            .sink { [weak self] width, height in
                self?.applyPanelSize(width: CGFloat(width), height: CGFloat(height))
            }
            .store(in: &cancellables)
    }

    private func handleMouseMoved() {
        let point = NSEvent.mouseLocation
        let hoverZone = collapsedFrame.insetBy(dx: -10, dy: -10)
        if hoverZone.contains(point) {
            cancelCollapse()
            expand()
        } else if isExpanded && !expandedFrame.insetBy(dx: -8, dy: -8).contains(point) {
            scheduleCollapse()
        }
    }

    func expand() {
        guard !isExpanded, window != nil else { return }
        isExpanded = true
        window.ignoresMouseEvents = false
        applyPanelSize(width: CGFloat(PanelConfig.shared.width),
                       height: CGFloat(PanelConfig.shared.height))
        animate(to: expandedFrame, duration: 0.28)
    }

    func collapse() {
        guard isExpanded else { return }
        isExpanded = false
        window.ignoresMouseEvents = true
        animate(to: collapsedFrame, duration: 0.22)
    }

    private func applyPanelSize(width: CGFloat, height: CGFloat) {
        guard let screen = NSScreen.main else { return }
        let frame = screen.frame
        expandedFrame = NSRect(x: frame.midX - width / 2,
                               y: frame.maxY - height,
                               width: width, height: height)
        if isExpanded {
            window.setFrame(expandedFrame, display: true)
        }
    }

    private func animate(to frame: NSRect, duration: TimeInterval) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.34, 1.4, 0.64, 1.0)
            window.animator().setFrame(frame, display: true)
        }
    }

    private func scheduleCollapse() {
        cancelCollapse()
        let item = DispatchWorkItem { [weak self] in self?.collapse() }
        collapseWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: item)
    }

    private func cancelCollapse() {
        collapseWorkItem?.cancel()
        collapseWorkItem = nil
    }
}

final class TrackingDelegate: NSResponder {
    var onEnter: (() -> Void)?
    var onExit: (() -> Void)?
    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
}
