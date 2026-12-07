import SwiftUI
import Observation

/// The one place a failed save is reported, so a change is never shown as done when it wasn't stored (#18).
@MainActor
@Observable
final class SaveProblem {
    static let shared = SaveProblem()

    var message: String?
    /// Sheets showing their own copy of the alert; the root one waits while any are open.
    var openSheets = 0

    func report(_ error: Error) {
        message = "Nouri couldn’t save that change, so it wasn’t kept. Please try again. If it keeps happening, check your iPhone has free storage."
        UsageLog.shared.error("Save failed: \(error.localizedDescription)")
    }
}

private struct SaveProblemAlert: ViewModifier {
    let inSheet: Bool
    @State private var problem = SaveProblem.shared

    func body(content: Content) -> some View {
        content
            .onAppear { if inSheet { problem.openSheets += 1 } }
            .onDisappear { if inSheet { problem.openSheets = max(0, problem.openSheets - 1) } }
            .alert("Not saved", isPresented: Binding(
            get: { problem.message != nil && (inSheet || problem.openSheets == 0) },
            set: { if !$0 { problem.message = nil } }
        )) {
            Button("OK", role: .cancel) { problem.message = nil }
        } message: {
            Text(problem.message ?? "")
        }
    }
}

extension View {
    /// Shows save failures. Attach to the root, and with `inSheet: true` to each sheet,
    /// since an alert can't appear over a sheet from the view below it.
    func saveProblemAlert(inSheet: Bool = false) -> some View { modifier(SaveProblemAlert(inSheet: inSheet)) }
}
