import SwiftUI

struct PixelBuddyView: View {
    let state: TimerState
    var size: CGFloat = 20

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    // 11x9 Kakapo (green nocturnal parrot) pixel sprite:
    // 0 = empty, 1 = moss green body, 2 = bright lime wing/highlight, 3 = golden beak/feet, 4 = eye
    private let grid: [[Int]] = [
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

    var body: some View {
        Canvas { context, canvasSize in
            let rows = grid.count
            let cols = grid[0].count
            let cellW = canvasSize.width / CGFloat(cols)
            let cellH = canvasSize.height / CGFloat(rows)

            let bodyColor: Color = switch state {
            case .idle: Color(red: 0.30, green: 0.78, blue: 0.36)
            case .running: Color(red: 0.24, green: 0.88, blue: 0.44)
            case .paused: Color(red: 0.88, green: 0.66, blue: 0.24)
            case .completed: Color(red: 0.22, green: 0.92, blue: 0.68)
            }

            let highlightColor: Color = switch state {
            case .idle: Color(red: 0.56, green: 0.94, blue: 0.46)
            case .running: Color(red: 0.58, green: 0.98, blue: 0.52)
            case .paused: Color(red: 0.98, green: 0.80, blue: 0.38)
            case .completed: Color(red: 0.52, green: 0.98, blue: 0.80)
            }

            let beakColor = Color(red: 0.98, green: 0.78, blue: 0.28)

            for r in 0..<rows {
                for c in 0..<cols {
                    let val = grid[r][c]
                    guard val != 0 else { continue }
                    let rect = CGRect(
                        x: CGFloat(c) * cellW,
                        y: CGFloat(r) * cellH,
                        width: ceil(cellW),
                        height: ceil(cellH)
                    )
                    switch val {
                    case 1:
                        context.fill(Path(rect), with: .color(bodyColor))
                    case 2:
                        context.fill(Path(rect), with: .color(highlightColor))
                    case 3:
                        context.fill(Path(rect), with: .color(beakColor))
                    case 4:
                        let eyeColor: Color = (state == .paused) ? bodyColor.opacity(0.45) : .black
                        context.fill(Path(rect), with: .color(eyeColor))
                    default:
                        break
                    }
                }
            }
        }
        .frame(width: size, height: size * 9.0 / 11.0)
        .offset(y: (!reduceMotion && state == .running && pulse) ? -1.0 : 0)
        .scaleEffect((!reduceMotion && state == .completed && pulse) ? 1.12 : 1.0)
        .onAppear {
            updatePulseAnimation()
        }
        .onChange(of: state) { _, _ in
            updatePulseAnimation()
        }
    }

    private func updatePulseAnimation() {
        let shouldAnimate = !reduceMotion && (state == .running || state == .completed)
        if shouldAnimate {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        } else {
            withAnimation(.default) {
                pulse = false
            }
        }
    }
}
