import SwiftUI
import UIKit

/// The system share sheet, telling us how it ended (#81). A JSON file that was only prepared isn't a backup;
/// it counts once the person finishes sharing or saving it somewhere.
struct ActivityShareSheet: UIViewControllerRepresentable {
    let url: URL
    var onFinish: (_ completed: Bool, _ activity: UIActivity.ActivityType?) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.completionWithItemsHandler = { activity, completed, _, error in
            onFinish(BackupShare.counts(completed: completed, error: error), activity)
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

enum BackupShare {
    /// Only a finished share without an error is a copy we can believe in. Cancel or failure leaves reminders as they were.
    static func counts(completed: Bool, error: Error?) -> Bool { completed && error == nil }

    /// What to say after sharing. Nouri can't see where the file went, so it stays modest.
    static func message(completed: Bool, activity: UIActivity.ActivityType?) -> String {
        guard completed else { return "Not shared, so no backup was made. Your meals are still only on this phone." }
        if activity == .saveToCameraRoll || activity == .copyToPasteboard {
            return "Shared. Make sure the file ends up somewhere that keeps it, like Files or iCloud Drive."
        }
        return "Sent. Keep that file somewhere safe, like Files or iCloud Drive: it’s your backup."
    }
}

struct SharedFile: Identifiable {
    let id = UUID()
    let url: URL
}
