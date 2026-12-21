import SwiftUI

struct NotchMetrics {
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let expandedWidth: CGFloat = 356
    let maxExpandedBodyHeight: CGFloat = 460

    var compactWidth: CGFloat {
        156
    }

    @MainActor
    func bodyHeight(for vm: TimerViewModel) -> CGFloat {
        if vm.selectedTab == .timer {
            var h: CGFloat = 324
            if vm.state == .running || vm.state == .paused {
                h += 14
            }
            if vm.isMusicPlaying {
                h += 34
            }
            if vm.showInputRequiredHint && !vm.hasTaskAndTag {
                h += 18
            }
            return h
        } else {
            let groups = vm.tagGroups(for: vm.selectedHistoryPeriod, filterTag: vm.selectedHistoryTag)
            let hasTags = !vm.allAvailableTags.isEmpty
            let headerAndControls: CGFloat = 154 + (hasTags ? 32 : 0)
            if groups.isEmpty {
                return headerAndControls + 88
            }
            let listContentHeight = groups.reduce(CGFloat(0)) { acc, g in
                acc + 38 + CGFloat(g.sessions.count) * 48
            } + CGFloat(max(0, groups.count - 1)) * 8
            return min(maxExpandedBodyHeight, headerAndControls + listContentHeight + 12)
        }
    }
}

struct NotchBottomShape: Shape {
    var bottomRadius: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: h - bottomRadius))
        path.addQuadCurve(
            to: CGPoint(x: w - bottomRadius, y: h),
            control: CGPoint(x: w, y: h)
        )
        path.addLine(to: CGPoint(x: bottomRadius, y: h))
        path.addQuadCurve(
            to: CGPoint(x: 0, y: h - bottomRadius),
            control: CGPoint(x: 0, y: h)
        )
        path.closeSubpath()
        return path
    }
}

/// Realistic Kakapo herbivore dropping progress bar:
/// Olive-moss fecal core + creamy ivory urate cap + glossy sheen + organic wavy contour
struct CleanProgressBar: View {
    let progress: Double
    let color: Color
    var height: CGFloat = 5.0

    var body: some View {
        GeometryReader { geo in
            let clamped = min(1.0, max(0.0, progress))
            let fillW = geo.size.width * clamped

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.07))
                    .frame(height: max(2.5, height * 0.65))

                if clamped > 0.001 && fillW > 0.5 {
                    let effectiveW = max(height, fillW)
                    let tipOpacity = min(1.0, max(0.0, (effectiveW - height * 1.6) / 10.0))

                    ZStack(alignment: .trailing) {
                        OrganicDroppingShape()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.28, green: 0.42, blue: 0.16),
                                        Color(red: 0.42, green: 0.58, blue: 0.22),
                                        Color(red: 0.35, green: 0.50, blue: 0.19)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .overlay(
                                OrganicDroppingShape()
                                    .fill(
                                        LinearGradient(
                                            colors: [.white.opacity(0.32), .clear],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .padding(.bottom, height * 0.42)
                            )

                        // Smoothly faded-in creamy ivory urate tip
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.93, green: 0.91, blue: 0.82).opacity(0.0),
                                        Color(red: 0.95, green: 0.93, blue: 0.85).opacity(0.92)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: min(14, effectiveW * 0.36), height: height * 0.82)
                            .opacity(tipOpacity)
                    }
                    .frame(width: effectiveW, height: height)
                    .animation(.linear(duration: 0.9), value: clamped)
                }
            }
            .frame(height: height)
        }
        .frame(height: height)
    }
}

struct OrganicDroppingShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        // Use a clean capsule when very narrow at the start of a session
        if w <= h * 2.2 {
            return Path(roundedRect: rect, cornerRadius: h / 2)
        }

        var path = Path()
        let r = h / 2
        path.move(to: CGPoint(x: r, y: h))
        path.addArc(center: CGPoint(x: r, y: r), radius: r, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)

        let span = w - r * 2
        let segments = max(2, Int(span / 18))
        let segW = span / CGFloat(segments)
        for i in 0..<segments {
            let xMid = r + (CGFloat(i) + 0.5) * segW
            let xEnd = (i == segments - 1) ? (w - r) : (r + CGFloat(i + 1) * segW)
            let yWave: CGFloat = (i % 2 == 0) ? 0.0 : (h * 0.14)
            path.addQuadCurve(to: CGPoint(x: xEnd, y: 0), control: CGPoint(x: xMid, y: yWave))
        }

        path.addArc(center: CGPoint(x: w - r, y: r), radius: r, startAngle: .degrees(270), endAngle: .degrees(90), clockwise: false)
        path.closeSubpath()
        return path
    }
}

struct NotchContainerView: View {
    @Bindable var vm: TimerViewModel
    let metrics: NotchMetrics
    let onHoverChanged: (Bool) -> Void
    let onToggleExpand: () -> Void
    let onHeightChanged: (CGFloat) -> Void
    @State private var compactScrollAcc: Double = 0

    private var currentBodyHeight: CGFloat {
        metrics.bodyHeight(for: vm)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                compactHeader
                if vm.isExpanded {
                    ExpandedDrawerView(vm: vm, onClose: onToggleExpand)
                        .frame(width: metrics.expandedWidth, height: currentBodyHeight)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .offset(y: -6)),
                                removal: .opacity
                            )
                        )
                }
            }
            .frame(
                width: vm.isExpanded ? metrics.expandedWidth : metrics.compactWidth,
                height: vm.isExpanded ? (metrics.notchHeight + currentBodyHeight) : metrics.notchHeight,
                alignment: .top
            )
            .background(Color.black)
            .clipShape(NotchBottomShape(bottomRadius: vm.isExpanded ? 22 : 14))
            .overlay(
                NotchBottomShape(bottomRadius: vm.isExpanded ? 22 : 14)
                    .stroke(Color.white.opacity(vm.isExpanded ? 0.14 : 0.08), lineWidth: 0.75)
            )
            .contentShape(NotchBottomShape(bottomRadius: vm.isExpanded ? 22 : 14))
            .onHover { hovering in
                onHoverChanged(hovering)
            }
            .animation(.interactiveSpring(response: 0.36, dampingFraction: 0.86, blendDuration: 0.08), value: vm.isExpanded)
            .animation(.spring(response: 0.28, dampingFraction: 0.88), value: currentBodyHeight)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var compactHeader: some View {
        ZStack {
            HStack(spacing: 10) {
                // Left side: crisp tabular retro timer
                HStack(spacing: 4) {
                    if vm.state == .running {
                        Circle()
                            .fill(vm.milestoneColor)
                            .frame(width: 5, height: 5)
                    } else if vm.state == .paused {
                        Circle()
                            .fill(Color(red: 0.98, green: 0.74, blue: 0.28))
                            .frame(width: 5, height: 5)
                    }

                    Text(vm.formattedTime)
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .shadow(color: vm.milestoneColor.opacity(0.45), radius: 2)
                }

                // Right side: larger Kakapo pixel parrot inside the exact same pill size
                PixelBuddyView(state: vm.state, size: 28)
            }
            .padding(.top, 2)
            .padding(.horizontal, 10)
            .frame(height: metrics.notchHeight)

            // Scroll directly on compact pill when idle/paused with smooth accumulation
            ScrollWheelCatcher(
                onScrollDelta: { deltaMinutes in
                    guard vm.state == .idle || vm.state == .paused || vm.state == .completed else { return }
                    compactScrollAcc += Double(deltaMinutes)
                    let steps = Int(compactScrollAcc.rounded(.towardZero))
                    if steps != 0 {
                        compactScrollAcc -= Double(steps)
                        vm.adjustMinutes(by: steps)
                    }
                },
                onScrollEnded: {
                    compactScrollAcc = 0
                }
            )
            .frame(height: metrics.notchHeight)
        }
        .frame(maxWidth: .infinity)
        .frame(height: metrics.notchHeight)
        .contentShape(Rectangle())
        .onTapGesture {
            onToggleExpand()
        }
        .overlay(alignment: .bottom) {
            if !vm.isExpanded && (vm.state == .running || vm.state == .paused) && vm.elapsedProgress > 0.001 {
                CleanProgressBar(
                    progress: vm.elapsedProgress,
                    color: vm.state == .running ? vm.milestoneColor : Color(red: 0.98, green: 0.74, blue: 0.28),
                    height: 4.0
                )
                .padding(.horizontal, 12)
            }
        }
    }
}

struct ExpandedDrawerView: View {
    @Bindable var vm: TimerViewModel
    let onClose: () -> Void

    @FocusState private var focusedField: Field?
    private let presets = [25, 45, 60, 90]

    enum Field {
        case task
        case tag
    }

    var body: some View {
        VStack(spacing: 10) {
            // Top segmented bar + today's focus summary + quit
            HStack {
                HStack(spacing: 2) {
                    ForEach(PopoverTab.allCases) { tab in
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.88)) {
                                vm.selectedTab = tab
                            }
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(vm.selectedTab == tab ? .black : .white.opacity(0.65))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 4.5)
                                .background(
                                    Capsule()
                                        .fill(vm.selectedTab == tab ? Color.white : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Capsule().fill(Color.white.opacity(0.10)))

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(vm.milestoneColor)
                    Text(vm.formattedTodayTotal)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.08)))

                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
                        vm.toggleMusic()
                    }
                } label: {
                    Image(systemName: "headphones")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(vm.isMusicPlaying ? .black : .white.opacity(0.65))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(vm.isMusicPlaying ? vm.milestoneColor : Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Kakapo Night Bird Study Music")
                .accessibilityLabel(vm.isMusicPlaying ? "Stop study music" : "Play study music")

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Quit Kakapo")
                .accessibilityLabel("Quit Kakapo")
            }

            ZStack(alignment: .top) {
                if vm.selectedTab == .timer {
                    timerContent
                        .transition(.asymmetric(
                            insertion: .move(edge: .leading).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        ))
                } else {
                    historyContent
                        .transition(.asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .trailing).combined(with: .opacity)
                        ))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private var timerContent: some View {
        VStack(spacing: 9) {
            ScrollableRoundDial(vm: vm)
                .frame(maxWidth: .infinity)
                .frame(height: 148)

            // Clean progress bar inside drawer when running/paused and > 0%
            if vm.state == .running || vm.state == .paused {
                CleanProgressBar(
                    progress: vm.elapsedProgress,
                    color: vm.state == .running ? vm.milestoneColor : Color(red: 0.98, green: 0.74, blue: 0.28),
                    height: 5.5
                )
                .padding(.horizontal, 10)
            }

            // Option A: Session Done -> One-tap Break choices (5m / 10m / 15m) + Skip
            if vm.state == .completed && !vm.isBreakMode {
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(red: 0.34, green: 0.76, blue: 0.98))
                        Text("Session Done · Take a break?")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .padding(.vertical, 4)

                    HStack(spacing: 6) {
                        ForEach([5, 10, 15], id: \.self) { mins in
                            Button {
                                vm.startBreak(minutes: mins)
                            } label: {
                                Text("\(mins)m Break")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(Color(red: 0.34, green: 0.76, blue: 0.98)))
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            vm.skipBreakOrResetToStudy()
                        } label: {
                            Text("Skip")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.75))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Color.white.opacity(0.10)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                // Quick presets when idle, OR +/- minute controls during active/paused session
                if vm.state == .running || vm.state == .paused {
                    HStack(spacing: 6) {
                        ForEach([-5, -1, 1, 5], id: \.self) { delta in
                            Button {
                                vm.adjustActiveSession(byMinutes: delta)
                            } label: {
                                Text(delta > 0 ? "+\(delta)m" : "\(delta)m")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.white.opacity(0.88))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.white.opacity(0.11)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    HStack(spacing: 6) {
                        ForEach(presets, id: \.self) { mins in
                            let isSelected = vm.targetMinutes == mins
                            Button {
                                vm.setMinutes(mins)
                            } label: {
                                Text("\(mins)m")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(isSelected ? .black : .white.opacity(0.75))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule().fill(isSelected ? vm.milestoneColor : Color.white.opacity(0.09))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if vm.isBreakMode {
                    HStack(spacing: 6) {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color(red: 0.34, green: 0.76, blue: 0.98))
                        Text("Resting · Break isn't logged to History")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.vertical, 7)
                } else {
                    // Task + Tag input row (Enter saves without starting)
                    HStack(spacing: 6) {
                // Task field (+ icon)
                HStack(spacing: 5) {
                    Image(systemName: vm.isTaskConfirmed ? "checkmark.circle.fill" : "plus")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(vm.milestoneColor)

                    TextField("What are you studying?", text: $vm.taskName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5, design: .rounded))
                        .foregroundStyle(.white)
                        .focused($focusedField, equals: .task)
                        .onSubmit {
                            vm.confirmTaskAndTagWithoutStarting()
                            focusedField = nil
                        }
                        .onChange(of: vm.tagName) { _, _ in
                            if vm.hasTaskAndTag { vm.showInputRequiredHint = false }
                        }
                        .onChange(of: vm.taskName) { _, _ in
                            vm.isTaskConfirmed = false
                            if vm.hasTaskAndTag { vm.showInputRequiredHint = false }
                        }

                    if !vm.taskName.isEmpty && vm.state == .idle {
                        Button {
                            vm.taskName = ""
                            vm.isTaskConfirmed = false
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.white.opacity(0.35))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear task name")
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Color.white.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke((vm.showInputRequiredHint && vm.isTaskEmpty) ? Color(red: 0.96, green: 0.36, blue: 0.36) : Color.white.opacity(focusedField == .task ? 0.30 : 0.08), lineWidth: (vm.showInputRequiredHint && vm.isTaskEmpty) ? 1.3 : 1)
                        )
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    NSApp.activate()
                    focusedField = .task
                }

                // Clean Tag field (dot icon, no #)
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color(red: 0.98, green: 0.80, blue: 0.30))
                        .frame(width: 5.5, height: 5.5)

                    TextField("Tag", text: $vm.tagName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white)
                        .focused($focusedField, equals: .tag)
                        .onSubmit {
                            vm.confirmTaskAndTagWithoutStarting()
                            focusedField = nil
                        }
                        .onChange(of: vm.tagName) { _, _ in
                            if vm.hasTaskAndTag { vm.showInputRequiredHint = false }
                        }
                }
                .frame(width: 82)
                .padding(.horizontal, 8)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Color.white.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke((vm.showInputRequiredHint && vm.isTagEmpty) ? Color(red: 0.96, green: 0.36, blue: 0.36) : Color.white.opacity(focusedField == .tag ? 0.30 : 0.08), lineWidth: (vm.showInputRequiredHint && vm.isTagEmpty) ? 1.3 : 1)
                        )
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    NSApp.activate()
                    focusedField = .tag
                }
            }

            // Autocomplete chips when typing or focused
            if focusedField == .task {
                let suggestions = vm.taskSuggestions(for: vm.taskName)
                if !suggestions.isEmpty {
                    autocompleteRow(items: suggestions) { picked in
                        vm.taskName = picked
                        vm.isTaskConfirmed = true
                        focusedField = nil
                    }
                }
            } else if focusedField == .tag {
                let suggestions = vm.tagSuggestions(for: vm.tagName)
                if !suggestions.isEmpty {
                    autocompleteRow(items: suggestions) { picked in
                        vm.tagName = picked
                        vm.rememberTag(picked)
                        focusedField = nil
                    }
                }
            }

                }
            }

            if vm.showInputRequiredHint && !vm.hasTaskAndTag && vm.state == .idle && !vm.isBreakMode {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 9.5))
                    Text("Please enter both a task and a tag to start")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                }
                .foregroundStyle(Color(red: 0.98, green: 0.45, blue: 0.45))
            }

            // Primary controls
            HStack(spacing: 8) {
                Button {
                    if (vm.state == .idle || vm.state == .completed) && !vm.hasTaskAndTag {
                        vm.toggleStartPause()
                        NSApp.activate()
                        focusedField = vm.isTaskEmpty ? .task : .tag
                    } else {
                        focusedField = nil
                        vm.toggleStartPause()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: vm.state == .running ? "pause.fill" : "play.fill")
                            .font(.system(size: 11))
                        Text(primaryButtonTitle)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Capsule().fill(
                            vm.state == .running
                                ? Color(red: 0.98, green: 0.74, blue: 0.28)
                                : vm.milestoneColor
                        )
                    )
                }
                .buttonStyle(.plain)

                if vm.state == .running || vm.state == .paused {
                    Button {
                        vm.endSessionNow()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 9.5))
                            Text(vm.isBreakMode ? "End Break" : "End")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(red: 0.85, green: 0.28, blue: 0.28).opacity(0.85)))
                    }
                    .buttonStyle(.plain)
                }

                if vm.state != .idle {
                    Button {
                        vm.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Reset timer")
                }
            }
        }
    }

    private func autocompleteRow(items: [String], onSelect: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(items, id: \.self) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        Text(item)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 22)
    }

    private var primaryButtonTitle: String {
        switch vm.state {
        case .idle: return "Start Focus"
        case .running: return "Pause"
        case .paused: return "Resume"
        case .completed: return "Start Again"
        }
    }

    private var historyContent: some View {
        let groups = vm.tagGroups(for: vm.selectedHistoryPeriod, filterTag: vm.selectedHistoryTag)
        let tags = vm.allAvailableTags

        return VStack(spacing: 8) {
            // Today Study Arc + Period Totals Card
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 5.5)
                    Circle()
                        .trim(from: 0, to: max(0.03, vm.todayGoalProgress))
                        .stroke(
                            vm.milestoneColor,
                            style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text(vm.formattedTodayTotal)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                        Text("TODAY")
                            .font(.system(size: 7.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
                .frame(width: 56, height: 56)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                    periodStatCell(period: .today)
                    periodStatCell(period: .weekly)
                    periodStatCell(period: .monthly)
                    periodStatCell(period: .yearly)
                }
            }
            .padding(9)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))

            // Period filter bar: Today | Weekly | Monthly | Yearly
            HStack(spacing: 4) {
                ForEach(HistoryPeriod.allCases) { period in
                    let active = vm.selectedHistoryPeriod == period
                    Button {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.9)) {
                            vm.selectedHistoryPeriod = period
                        }
                    } label: {
                        Text(period.rawValue)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(active ? .black : .white.opacity(0.65))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(active ? vm.milestoneColor : Color.white.opacity(0.07))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Tag filter pills (clean pills, no #)
            if !tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        tagFilterChip(title: "All", tagValue: nil)
                        ForEach(tags, id: \.self) { tag in
                            tagFilterChip(title: tag, tagValue: tag)
                        }
                    }
                }
                .frame(height: 24)
            }

            // Tag-first grouped history: Tag header first, then all tasks underneath
            if groups.isEmpty {
                Spacer()
                VStack(spacing: 6) {
                    PixelBuddyView(state: .idle, size: 28)
                    Text("No sessions here yet")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7))
                    Text("Complete a timer to log it.")
                        .font(.system(size: 10.5, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(groups) { group in
                            VStack(alignment: .leading, spacing: 5) {
                                // Tag header first
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(group.tag.isEmpty ? Color.white.opacity(0.4) : Color(red: 0.98, green: 0.80, blue: 0.30))
                                        .frame(width: 6, height: 6)
                                    Text(group.displayName)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.9))
                                    Spacer()
                                    Text(group.formattedTotal)
                                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(vm.milestoneColor)
                                }
                                .padding(.horizontal, 4)

                                // Tasks underneath this tag
                                ForEach(group.sessions) { session in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(session.taskName)
                                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)

                                            Text("\(session.dayNameAndDate) · \(session.studyHoursRange)")
                                                .font(.system(size: 9.5, design: .rounded))
                                                .foregroundStyle(.white.opacity(0.5))
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Text(session.formattedDuration)
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(vm.milestoneColor)

                                        Button {
                                            vm.deleteSession(session)
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(.white.opacity(0.32))
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Delete session \(session.taskName)")
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6.5)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.05)))
                                }
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 11).fill(Color.white.opacity(0.03)))
                        }
                    }
                }
            }
        }
    }

    private func tagFilterChip(title: String, tagValue: String?) -> some View {
        let active = vm.selectedHistoryTag == tagValue
        return Button {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.9)) {
                vm.selectedHistoryTag = tagValue
            }
        } label: {
            HStack(spacing: 4) {
                if tagValue != nil {
                    Circle()
                        .fill(active ? .black : Color(red: 0.98, green: 0.80, blue: 0.30))
                        .frame(width: 5, height: 5)
                }
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(active ? .black : .white.opacity(0.75))
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule().fill(active ? Color(red: 0.98, green: 0.80, blue: 0.30) : Color.white.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
    }

    private func periodStatCell(period: HistoryPeriod) -> some View {
        let isSelected = vm.selectedHistoryPeriod == period
        return Button {
            vm.selectedHistoryPeriod = period
        } label: {
            HStack {
                Text(period.rawValue)
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(isSelected ? 0.95 : 0.55))
                Spacer()
                Text(vm.formattedTotal(for: period, tag: vm.selectedHistoryTag))
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? vm.milestoneColor : .white)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isSelected ? Color.white.opacity(0.11) : Color.white.opacity(0.04))
            )
        }
        .buttonStyle(.plain)
    }
}


