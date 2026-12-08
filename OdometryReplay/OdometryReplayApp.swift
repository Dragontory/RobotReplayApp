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
    private let loaded: Result<[TrajectorySample], Error>

    init() {
        loaded = Result { try SampleRun.load() }
    }

    var body: some View {
        switch loaded {
        case .success(let samples) where samples.isEmpty:
            missingRun("The demo run has a header but no samples.")
        case .success(let samples):
            ReplayScreen(samples: samples)
        case .failure(let error):
            missingRun(error.localizedDescription)
        }
    }

    private func missingRun(_ message: String) -> some View {
        ContentUnavailableView(
            "Demo run unavailable",
            systemImage: "map",
            description: Text(message)
        )
    }
}

#Preview {
    RootView()
}
