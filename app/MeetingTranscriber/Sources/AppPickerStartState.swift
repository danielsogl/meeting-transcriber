import Foundation

/// Whether the app picker can start a recording, and if not, why.
///
/// A value rather than two booleans in the view because the two blockers are not
/// interchangeable. A missing selection is visible on screen and needs no words;
/// a recording already running is invisible from the picker and is the reason a
/// press would otherwise appear to do nothing. So the recording case outranks the
/// selection case: picking an app would not help, and saying "pick an app" there
/// would send the user the wrong way.
enum AppPickerStartState: Equatable {
    /// Nothing in the way.
    case ready
    /// No app picked yet.
    case noSelection
    /// A manual recording owns the watch loop, or is on its way to owning it.
    /// Starting a second one used to abandon the first: its audio was never
    /// enqueued while its recorder kept capturing, retained by its own monitor
    /// task (issue #624).
    case manualRecordingActive

    /// - Parameter startWouldBeRefused: `WatchingController.isManualRecording`,
    ///   the *wide* predicate. The picker asks whether a start would be refused,
    ///   and it is refused in both halves: while a manual start is still in
    ///   flight, and once its loop exists. The loop-only predicate is the menu
    ///   bar's question ("is there a recording I can stop"), and using it here
    ///   would leave the one reachable case uncovered: during an in-flight start
    ///   the menu still offers Record App, precisely because no loop exists yet.
    static func resolve(hasSelection: Bool, startWouldBeRefused: Bool) -> Self {
        if startWouldBeRefused { return .manualRecordingActive }
        return hasSelection ? .ready : .noSelection
    }

    var allowsStart: Bool {
        self == .ready
    }

    /// What to tell the user, or nil when the state speaks for itself.
    var explanation: String? {
        switch self {
        case .ready, .noSelection:
            nil

        case .manualRecordingActive:
            "Another recording is already in progress. The menu bar shows it once it is running."
        }
    }
}
