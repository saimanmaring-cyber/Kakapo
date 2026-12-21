import AppKit
import SwiftUI

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class NotchWindowController {
    private enum SwipeAxis {
        case undecided
        case horizontal
        case vertical
    }

    private var panel: NotchPanel?
    private let vm: TimerViewModel
    private var metrics: NotchMetrics
    private var globalClickMonitor: Any?
    private var localScrollMonitor: Any?
    private var hoverTask: Task<Void, Never>?
    private var shrinkTask: Task<Void, Never>?
    private var screenObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var swipeAxis: SwipeAxis = .undecided
    private var swipeAccX: CGFloat = 0
    private var swipeAccY: CGFloat = 0
    private var didTriggerTabSwipe: Bool = false

    init(vm: TimerViewModel) {
        self.vm = vm
        self.metrics = Self.detectMetrics()
        setupPanel()
        setupClickOutsideMonitor()
        setupHorizontalSwipeMonitor()
        setupDisplayObservers()
    }

    func tearDown() {
        hoverTask?.cancel()
        shrinkTask?.cancel()
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localScrollMonitor {
            NSEvent.removeMonitor(localScrollMonitor)
            self.localScrollMonitor = nil
        }
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
    }

    private static func targetScreen() -> NSScreen? {
        NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    static func detectMetrics() -> NotchMetrics {
        guard let screen = targetScreen() else {
            return NotchMetrics(notchWidth: 186, notchHeight: 38)
        }
        let safeTop = screen.safeAreaInsets.top
        let notchHeight = safeTop > 0 ? max(38, safeTop + 4) : 34

        var notchWidth: CGFloat = 186
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            let computed = right.minX - left.maxX
            if computed > 80 && computed < 320 {
                notchWidth = computed
            }
        }
        return NotchMetrics(notchWidth: notchWidth, notchHeight: notchHeight)
    }

    private func setupPanel() {
        vm.onSessionCompleted = { [weak self] in
            self?.expandSmoothly()
        }
        let contentView = NotchContainerView(
            vm: vm,
            metrics: metrics,
            onHoverChanged: { [weak self] hovering in
                self?.handleHover(hovering)
            },
            onToggleExpand: { [weak self] in
                self?.toggleExpanded()
            },
            onHeightChanged: { [weak self] newBodyHeight in
                self?.updateHeightIfExpanded(bodyHeight: newBodyHeight)
            }
        )

        let hosting = NSHostingView(rootView: contentView)
        hosting.sizingOptions = []
        let initialFrame = frameFor(expanded: false)

        let panel = NotchPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.contentView = hosting
        panel.orderFrontRegardless()

        self.panel = panel
    }

    private func handleHover(_ hovering: Bool) {
        hoverTask?.cancel()
        hoverTask = nil

        if hovering {
            shrinkTask?.cancel()
            shrinkTask = nil
            guard !vm.isExpanded else { return }
            // Require a deliberate pause (~320ms) so brushing past to click tabs/menus won't trigger it
            hoverTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(320))
                guard !Task.isCancelled, let self else { return }
                self.expandSmoothly()
            }
        } else {
            hoverTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                if !self.vm.isDraggingDial && self.vm.isExpanded {
                    self.collapseSmoothly()
                }
            }
        }
    }

    func toggleExpanded() {
        hoverTask?.cancel()
        if vm.isExpanded {
            collapseSmoothly()
        } else {
            expandSmoothly()
        }
    }

    func expandSmoothly() {
        shrinkTask?.cancel()
        shrinkTask = nil
        guard let panel else { return }

        let targetFrame = frameFor(expanded: true)
        if panel.frame != targetFrame {
            panel.setFrame(targetFrame, display: false, animate: false)
        }
        // Let the panel commit its new backing frame before starting the SwiftUI spring
        CATransaction.flush()
        withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.86, blendDuration: 0.08)) {
            vm.isExpanded = true
        }
    }

    func collapseSmoothly() {
        shrinkTask?.cancel()
        guard vm.isExpanded, let panel else { return }

        withAnimation(.interactiveSpring(response: 0.34, dampingFraction: 0.88, blendDuration: 0.06)) {
            vm.isExpanded = false
        }
        shrinkTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(420))
            guard !Task.isCancelled, let self, !self.vm.isExpanded else { return }
            panel.setFrame(self.frameFor(expanded: false), display: false, animate: false)
        }
    }

    private func updateHeightIfExpanded(bodyHeight: CGFloat) {
        // Panel stays at fixed max height while expanded so tab switches NEVER shift the window
        // or cause a top gap or resize flicker. Transparent pixels below the drawer pass clicks through.
    }

    private func setupDisplayObservers() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.repositionForCurrentDisplay()
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.repositionForCurrentDisplay()
            }
        }
    }

    private func repositionForCurrentDisplay() {
        metrics = Self.detectMetrics()
        guard let panel else { return }
        let targetFrame = frameFor(expanded: vm.isExpanded)
        panel.setFrame(targetFrame, display: true, animate: false)
    }

    private func frameFor(expanded: Bool, bodyHeight: CGFloat? = nil) -> NSRect {
        let screen = Self.targetScreen()
        let screenFrame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let width = expanded ? metrics.expandedWidth : metrics.compactWidth
        let height = expanded ? (metrics.notchHeight + metrics.maxExpandedBodyHeight) : metrics.notchHeight

        let x = screenFrame.midX - width / 2.0
        let y = screenFrame.maxY - height
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func setupClickOutsideMonitor() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.vm.isExpanded else { return }
                self.collapseSmoothly()
            }
        }
    }

    private func setupHorizontalSwipeMonitor() {
        localScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self else { return event }
            return self.handleScrollWheelEvent(event)
        }
    }

    private func handleScrollWheelEvent(_ event: NSEvent) -> NSEvent? {
        guard vm.isExpanded, let panel, event.window === panel, event.hasPreciseScrollingDeltas else {
            return event
        }

        // Reset on new two-finger gesture
        if event.phase == .mayBegin || event.phase == .began {
            swipeAxis = .undecided
            swipeAccX = 0
            swipeAccY = 0
            didTriggerTabSwipe = false
        }

        // Swallow residual momentum from a horizontal tab swipe so the dial never moves
        if event.momentumPhase != [] {
            if swipeAxis == .horizontal {
                if event.momentumPhase == .ended || event.momentumPhase == .cancelled {
                    swipeAxis = .undecided
                    swipeAccX = 0
                    swipeAccY = 0
                    didTriggerTabSwipe = false
                }
                return nil
            }
            return event
        }

        let dx = event.scrollingDeltaX
        let dy = event.scrollingDeltaY

        if swipeAxis == .undecided {
            swipeAccX += dx
            swipeAccY += dy

            let distance = hypot(swipeAccX, swipeAccY)
            if distance < 4.0 {
                if event.phase == .ended || event.phase == .cancelled {
                    swipeAxis = .undecided
                    swipeAccX = 0
                    swipeAccY = 0
                    didTriggerTabSwipe = false
                    return event
                }
                // Hold back horizontal-leaning initial frames so the dial isn't nudged
                return abs(swipeAccX) > abs(swipeAccY) ? nil : event
            }

            if abs(swipeAccX) > abs(swipeAccY) * 1.15 {
                swipeAxis = .horizontal
            } else {
                swipeAxis = .vertical
                return event
            }
        } else if swipeAxis == .horizontal {
            swipeAccX += dx
        }

        if swipeAxis == .horizontal {
            let threshold: CGFloat = 24.0
            if !didTriggerTabSwipe && abs(swipeAccX) >= threshold {
                // Normalize so physical 2-finger swipe LEFT goes to History, RIGHT goes to Timer
                let dirX: CGFloat = event.isDirectionInvertedFromDevice ? 1.0 : -1.0
                let effectiveX = swipeAccX * dirX
                let targetTab: PopoverTab = effectiveX < 0 ? .history : .timer
                if vm.selectedTab != targetTab {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                        vm.selectedTab = targetTab
                    }
                }
                didTriggerTabSwipe = true
            }

            if event.phase == .ended || event.phase == .cancelled {
                swipeAccX = 0
                swipeAccY = 0
                didTriggerTabSwipe = false
            }
            return nil
        }

        if event.phase == .ended || event.phase == .cancelled {
            swipeAxis = .undecided
            swipeAccX = 0
            swipeAccY = 0
            didTriggerTabSwipe = false
        }
        return event
    }
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var vm: TimerViewModel!
    private var notchController: NotchWindowController!
    private var statusItem: NSStatusItem!

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        vm = TimerViewModel()
        notchController = NotchWindowController(vm: vm)
        setupMenuBarItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        notchController?.tearDown()
    }

    private static func makeKakapoTemplateIcon() -> NSImage {
        let grid: [[Int]] = [
            [0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0],
            [0, 0, 1, 2, 1, 1, 1, 0, 0, 0, 0],
            [0, 0, 1, 1, 4, 1, 1, 3, 3, 0, 0],
            [0, 1, 1, 2, 2, 1, 1, 3, 0, 0, 0],
            [0, 1, 2, 2, 1, 1, 1, 0, 0, 0, 0],
            [1, 1, 1, 2, 2, 1, 1, 0, 0, 0, 0],
            [1, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0],
            [0, 0, 0, 3, 0, 3, 0, 0, 0, 0, 0],
            [0, 0, 3, 3, 0, 3, 3, 0, 0, 0, 0]
        ]
        let rows = grid.count
        let cols = grid[0].count
        let width: CGFloat = 18
        let height: CGFloat = width * CGFloat(rows) / CGFloat(cols)
        let img = NSImage(size: NSSize(width: width, height: height), flipped: true) { _ in
            NSColor.black.setFill()
            let cellW = width / CGFloat(cols)
            let cellH = height / CGFloat(rows)
            for r in 0..<rows {
                for c in 0..<cols {
                    let val = grid[r][c]
                    guard val == 1 || val == 2 || val == 3 else { continue }
                    let rect = NSRect(
                        x: CGFloat(c) * cellW,
                        y: CGFloat(r) * cellH,
                        width: cellW,
                        height: cellH
                    )
                    rect.fill()
                }
            }
            return true
        }
        img.isTemplate = true
        return img
    }

    private func setupMenuBarItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = Self.makeKakapoTemplateIcon()
            button.image?.accessibilityDescription = "Kakapo"
        }

        let menu = NSMenu()
        menu.addItem(withTitle: "Open / Collapse Notch", action: #selector(toggleNotch), keyEquivalent: "")
        menu.addItem(withTitle: "Start / Pause", action: #selector(toggleTimer), keyEquivalent: "")
        menu.addItem(withTitle: "Reset Timer", action: #selector(resetTimer), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Kakapo", action: #selector(quitApp), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func toggleNotch() {
        notchController.toggleExpanded()
    }

    @objc private func toggleTimer() {
        vm.toggleStartPause()
    }

    @objc private func resetTimer() {
        vm.reset()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
