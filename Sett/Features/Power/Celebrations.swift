import SwiftUI
import Combine
import SettCore

// MARK: - BreathingAura

/// The soft idle aura behind character art. It deliberately holds still: this view
/// can appear several times on Power, and perpetual blur animations keep SwiftUI's
/// render loop alive even while the user is trying to scroll.
struct BreathingAura: View {
    let gradient: LinearGradient

    init(gradient: LinearGradient = Aura.cyan) {
        self.gradient = gradient
    }

    var body: some View {
        Circle()
            .fill(gradient)
            .blur(radius: 20)
            .scaleEffect(1.03)
            .opacity(0.6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - AuraBurstView

/// One-shot celebration burst: 32 particles fly out radially with gravity and
/// opacity decay over 0.8 s from the moment the view appears.
/// Gold for earned moments, cyan otherwise. Draws nothing under Reduce Motion.
struct AuraBurstView: View {
    let gold: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.settTabIsActive) private var tabIsActive
    @State private var startDate: Date = .now
    @State private var lowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
    /// Flips true once the burst is spent so the driving TimelineView unmounts (below).
    @State private var finished = false

    private let particles: [Particle]

    private static let duration: TimeInterval = 0.8
    private static let gravity: Double = 220
    private static let particleCount = 32

    init(gold: Bool) {
        self.gold = gold
        self.particles = Self.makeParticles()
    }

    var body: some View {
        // `finished` collapses the burst to nothing once it's spent. TimelineView(.animation)
        // redraws every frame for as long as it is mounted and never stops on its own, so a
        // burst left in the view tree pins a CPU core the entire time its surface is visible.
        // Self-terminating here means every call site is safe by construction — no one has to
        // remember to gate or remove the burst (this class of bug bit the app repeatedly).
        Group {
            if reduceMotion || lowPowerModeEnabled || scenePhase != .active
                || !tabIsActive || finished {
                Color.clear
                    .allowsHitTesting(false)
            } else {
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        let elapsed = timeline.date.timeIntervalSince(startDate)
                        guard elapsed >= 0, elapsed <= Self.duration else { return }
                        let progress = elapsed / Self.duration
                        let center = CGPoint(x: size.width / 2, y: size.height / 2)
                        let color = gold ? SettColor.saiyanGold : SettColor.heroCyan
                        for particle in particles {
                            let distance = particle.speed * elapsed
                            let drop = 0.5 * Self.gravity * elapsed * elapsed
                            let x = center.x + CGFloat(cos(particle.angle) * distance)
                            let y = center.y + CGFloat(sin(particle.angle) * distance + drop)
                            let diameter = CGFloat(particle.diameter)
                            let rect = CGRect(x: x - diameter / 2, y: y - diameter / 2,
                                              width: diameter, height: diameter)
                            context.opacity = 1 - progress
                            context.fill(Path(ellipseIn: rect), with: .color(color))
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .task {
                    try? await Task.sleep(for: .seconds(Self.duration + 0.15))
                    finished = true
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { finished = true }
        }
        .onChange(of: tabIsActive) { _, active in
            if !active { finished = true }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: .NSProcessInfoPowerStateDidChange
        )) { _ in
            lowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
            if lowPowerModeEnabled { finished = true }
        }
    }

    // MARK: Particles (deterministic — same burst every time)

    private struct Particle: Sendable {
        let angle: Double     // radians
        let speed: Double     // pt/s radial velocity
        let diameter: Double  // 2–5 pt per the design spec
    }

    private static func makeParticles() -> [Particle] {
        var generator = SplitMix64(seed: 0x5E77_AB01)
        return (0..<particleCount).map { index in
            let baseAngle = Double(index) / Double(particleCount) * 2 * .pi
            return Particle(
                angle: baseAngle + Double.random(in: -0.12...0.12, using: &generator),
                speed: Double.random(in: 70...170, using: &generator),
                diameter: Double.random(in: 2...5, using: &generator)
            )
        }
    }

    private struct SplitMix64: RandomNumberGenerator {
        private var state: UInt64
        init(seed: UInt64) { self.state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }
}
