import UIKit

@MainActor
enum Haptics {
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let selection = UISelectionFeedbackGenerator()
    private static let notify = UINotificationFeedbackGenerator()

    /// One soft tap per shape landing on the plate, stronger for bigger portions.
    static func drop(amount: Double = 1) {
        soft.impactOccurred(intensity: CGFloat(min(1, max(0.35, amount * 0.7))))
    }

    static func tick() { selection.selectionChanged() }
    static func success() { notify.notificationOccurred(.success) }
    static func warning() { notify.notificationOccurred(.warning) }
}
