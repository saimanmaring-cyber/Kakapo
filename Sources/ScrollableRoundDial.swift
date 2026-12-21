import SwiftUI
import AppKit

struct ScrollWheelCatcher: NSViewRepresentable {
    var verticalOnly: Bool = false
    let onScrollDelta: (CGFloat) -> Void
    var onScrollEnded: (() -> Void)? = nil

    func makeNSView(context: Context) -> ScrollNSView {
        let view = ScrollNSView()
        view.verticalOnly = verticalOnly
        view.onScrollDelta = onScrollDelta
        view.onScrollEnded = onScrollEnded
        return view
    }

    func updateNSView(_ nsView: ScrollNSView, context: Context) {
        nsView.verticalOnly = verticalOnly
        nsView.onScrollDelta = onScrollDelta
        nsView.onScrollEnded = onScrollEnded
    }

    final class ScrollNSView: NSView {
        var verticalOnly: Bool = false
        var onScrollDelta: ((CGFloat) -> Void)?
        var onScrollEnded: (() -> Void)?

        override func scrollWheel(with event: NSEvent) {
            let rawY = event.scrollingDeltaY
            let rawX = event.scrollingDeltaX
            let useY = abs(rawY) >= abs(rawX)

            if verticalOnly && !useY {
                return
            }

            let deltaMinutes: CGFloat
            if useY {
                // Normalize so scrolling UP increases (+) and scrolling DOWN decreases (-)
                let dir: CGFloat = event.isDirectionInvertedFromDevice ? -1.0 : 1.0
                let scale: CGFloat = event.hasPreciseScrollingDeltas ? 0.095 : 0.70
                deltaMinutes = rawY * dir * scale
            } else {
                let scale: CGFloat = event.hasPreciseScrollingDeltas ? 0.095 : 0.70
                deltaMinutes = rawX * scale
            }

            if abs(deltaMinutes) > 0.0005 {
                onScrollDelta?(deltaMinutes)
            }

            if event.momentumPhase == .ended || event.momentumPhase == .cancelled {
                onScrollEnded?()
            } else if event.phase == .ended && event.momentumPhase == [] {
                onScrollEnded?()
            }
        }
    }
}

struct ScrollableRoundDial: View {
    @Bindable var vm: TimerViewModel

    @State private var fractionalMinutes: Double = 25.0
    @State private var lastDragAngle: Double? = nil
    @State private var isScrolling: Bool = false

    private let dialSize: CGFloat = 148
    private let ringWidth: CGFloat = 9
    private let maxDialMinutes: Double = 120

    var canEdit: Bool {
        vm.state == .idle || vm.state == .paused || vm.state == .completed
    }

    private var dialFraction: Double {
        if vm.state == .running {
            return vm.progress
        }
        let mins = canEdit ? fractionalMinutes : Double(vm.targetMinutes)
        return min(1.0, max(0.008, mins / maxDialMinutes))
    }

    private var accentColor: Color {
        if vm.state == .paused {
            return Color(red: 0.98, green: 0.74, blue: 0.28)
        }
        return vm.milestoneColor
    }

    var body: some View {
        ZStack {
            // 60 precision tick marks + subtle milestone markers at 25, 45, 60, 90, 120
            ForEach(0..<60, id: \.self) { index in
                let minuteMark = index * 2
                let isMilestone = TimerViewModel.milestoneMinutes.contains(minuteMark) || minuteMark == 0
                let isMajor = index % 5 == 0
                Rectangle()
                    .fill(
                        isMilestone
                            ? accentColor.opacity(0.55)
                            : Color.white.opacity(isMajor ? 0.24 : 0.09)
                    )
                    .frame(width: isMilestone ? 2 : (isMajor ? 1.5 : 1), height: isMilestone ? 7 : (isMajor ? 5.5 : 3))
                    .offset(y: -(dialSize / 2) + 11)
                    .rotationEffect(.degrees(Double(index) * 6.0))
            }

            // Track ring
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: ringWidth)
                .frame(width: dialSize - 24, height: dialSize - 24)

            // 1:1 smooth active arc
            Circle()
                .trim(from: 0, to: dialFraction)
                .stroke(
                    accentColor,
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .frame(width: dialSize - 24, height: dialSize - 24)
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.22), value: accentColor)

            // Crisp thumb knob when editable
            if canEdit {
                let radius = (dialSize - 24) / 2
                let angle = Angle(degrees: dialFraction * 360.0 - 90.0)
                Circle()
                    .fill(Color.white)
                    .frame(width: 13, height: 13)
                    .shadow(color: accentColor.opacity(0.5), radius: 3)
                    .offset(
                        x: CGFloat(cos(angle.radians)) * radius,
                        y: CGFloat(sin(angle.radians)) * radius
                    )
            }

            // Center readout
            VStack(spacing: 2) {
                Text(vm.formattedTime)
                    .font(.system(size: 30, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .shadow(color: accentColor.opacity(0.35), radius: 3)

                if canEdit {
                    Text(vm.milestoneLabel ?? "SCROLL OR DRAG")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(vm.milestoneLabel != nil ? accentColor : .white.opacity(0.45))
                        .animation(.easeInOut(duration: 0.2), value: vm.milestoneLabel)
                } else if vm.isBreakMode {
                    Text("BREAK · REST")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .tracking(0.7)
                        .foregroundStyle(accentColor)
                } else {
                    let label = vm.taskName.trimmingCharacters(in: .whitespacesAndNewlines)
                    Text((label.isEmpty ? "FOCUSING" : label).uppercased())
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .tracking(0.7)
                        .lineLimit(1)
                        .frame(maxWidth: 92)
                        .foregroundStyle(accentColor)
                }
            }

            // Smooth continuous vertical scroll wheel catcher with spring settle on release
            ScrollWheelCatcher(
                verticalOnly: true,
                onScrollDelta: { deltaMinutes in
                    guard canEdit else { return }
                    isScrolling = true
                    let updated = min(maxDialMinutes, max(1.0, fractionalMinutes + Double(deltaMinutes)))
                    fractionalMinutes = updated
                    let rounded = Int(updated.rounded())
                    if rounded != vm.targetMinutes {
                        vm.setMinutes(rounded)
                    }
                },
                onScrollEnded: {
                    isScrolling = false
                    withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.88)) {
                        fractionalMinutes = Double(vm.targetMinutes)
                    }
                }
            )
            .frame(width: dialSize, height: dialSize)
            .clipShape(Circle())
        }
        .frame(width: dialSize, height: dialSize)
        .contentShape(Circle())
        .onAppear {
            fractionalMinutes = Double(vm.targetMinutes)
        }
        .onChange(of: vm.targetMinutes) { _, newVal in
            if !vm.isDraggingDial && !isScrolling && Int(fractionalMinutes.rounded()) != newVal {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    fractionalMinutes = Double(newVal)
                }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard canEdit else { return }
                    vm.isDraggingDial = true
                    let center = CGPoint(x: dialSize / 2, y: dialSize / 2)
                    let dx = value.location.x - center.x
                    let dy = value.location.y - center.y
                    var angle = atan2(dy, dx) + .pi / 2
                    if angle < 0 { angle += 2 * .pi }

                    if let prev = lastDragAngle {
                        var delta = angle - prev
                        if delta > .pi { delta -= 2 * .pi }
                        if delta < -.pi { delta += 2 * .pi }
                        let deltaMins = (delta / (2 * .pi)) * maxDialMinutes
                        fractionalMinutes = min(maxDialMinutes, max(1.0, fractionalMinutes + deltaMins))
                    } else {
                        let tappedMins = max(1.0, min(maxDialMinutes, (angle / (2 * .pi)) * maxDialMinutes))
                        fractionalMinutes = tappedMins
                    }
                    lastDragAngle = angle
                    let rounded = Int(fractionalMinutes.rounded())
                    if rounded != vm.targetMinutes {
                        vm.setMinutes(rounded)
                    }
                }
                .onEnded { _ in
                    lastDragAngle = nil
                    vm.isDraggingDial = false
                    withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.88)) {
                        fractionalMinutes = Double(vm.targetMinutes)
                    }
                }
        )
    }
}
