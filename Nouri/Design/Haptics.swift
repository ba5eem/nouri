import UIKit

@MainActor
enum Haptics {
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let selection = UISelectionFeedbackGenerator()
    private static let notify = UINotificationFeedbackGenerator()
    /// Mirrors Profile.hapticsEnabled (#59).
    static var enabled = true

    /// One soft tap per shape landing on the plate, stronger for bigger portions.
    static func drop(amount: Double = 1) {
        guard enabled else { return }
        soft.impactOccurred(intensity: CGFloat(min(1, max(0.35, amount * 0.7))))
    }

    static func tick() { if enabled { selection.selectionChanged() } }
    static func success() { if enabled { notify.notificationOccurred(.success) } }
    static func warning() { if enabled { notify.notificationOccurred(.warning) } }
}
