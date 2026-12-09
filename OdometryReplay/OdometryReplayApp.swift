import OdometryCore
import SwiftUI

@main
struct OdometryReplayApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    @State private var session: ReplaySession?
    private let loadError: String?

    init() {
        do {
            let samples = try SampleRun.load()
            if samples.isEmpty {
                loadError = "The demo run has a header but no samples."
                _session = State(initialValue: nil)
            } else {
                loadError = nil
                _session = State(initialValue: ReplaySession(samples: samples, sourceName: "Demo run"))
            }
        } catch {
            loadError = String(describing: error)
            _session = State(initialValue: nil)
        }
    }

    var body: some View {
        if let session {
            ReplayScreen(session: session)
        } else {
            ContentUnavailableView(
                "Demo run unavailable",
                systemImage: "map",
                description: Text(loadError ?? "The bundled sample run could not be loaded.")
            )
        }
    }
}

#Preview {
    RootView()
}
