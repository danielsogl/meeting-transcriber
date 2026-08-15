@testable import MeetingTranscriber
import XCTest

/// Manual-recording ownership rules for `WatchingController`, in their own file
/// because `WatchingControllerTests` sits at the 600-line cap.
@MainActor
final class WatchingControllerManualRecordingTests: XCTestCase {
    // swiftlint:disable:next implicitly_unwrapped_optional
    private var tmpDir: URL!

    override func setUp() async throws {
        try await super.setUp()
        tmpDir = try makeTempDirectory(prefix: "WatchingControllerManualRecordingTests")
    }

    override func tearDown() async throws {
        if let tmpDir { try? FileManager.default.removeItem(at: tmpDir) }
        try await super.tearDown()
    }

    /// Issue #624: a second manual start while one is already recording used to
    /// overwrite `watchLoop` without stopping the live loop, so its audio was
    /// never enqueued while its recorder kept capturing, retained by its own
    /// monitor task and unreachable. The refusal is what prevents the loss; the
    /// picker is only what explains it.
    func testSecondManualStartIsRefusedWhileOneIsRecording() async throws {
        let micGate = AsyncGate()
        // swiftlint:disable:next trailing_closure
        let controller = WatchingControllerFactory.make(logDir: tmpDir, ensureMicAccess: {
            await micGate.wait()
            return true
        })
        let (loop, _) = makeTestWatchLoop()
        controller.watchLoop = loop
        try await loop.startManualRecording(pid: 99, appName: "Chrome", title: "Meeting")
        addTeardownBlock {
            await micGate.open()
            await loop.stop()
        }

        controller.startManualRecording(pid: 1234, appName: "Safari", title: "Second")

        // Proving a negative needs a window: a start that was *not* refused
        // reaches the injected mic gate within a few main-actor hops and parks
        // there. Kept short deliberately, because `monitorManualRecording` ends
        // a recording whose pid does not exist, which would race a longer wait.
        await waitFor({ await micGate.hasWaiter }, timeout: .milliseconds(300))
        let reachedTheMicGate = await micGate.hasWaiter

        XCTAssertFalse(reachedTheMicGate, "a second manual start must not run while one is recording")
        XCTAssertIdentical(controller.watchLoop, loop, "the live recording's loop must still be the owner")
    }
}
