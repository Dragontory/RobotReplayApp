import Foundation
import OdometryCore
import SwiftUI

struct ReplayScreen: View {
    @Bindable var session: ReplaySession
    @State private var showImporter = false

    var body: some View {
        GeometryReader { proxy in
            let landscape = proxy.size.width > proxy.size.height
            Group {
                if landscape {
                    HStack(spacing: 0) {
                        map
                        Divider()
                        panel.frame(width: min(380, proxy.size.width * 0.38))
                    }
                } else {
                    VStack(spacing: 0) {
                        map
                        Divider()
                        panel.frame(maxHeight: proxy.size.height * 0.42)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(nil, value: session.playbackTime)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .background {
            playbackClock.allowsHitTesting(false)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: ReplaySession.csvTypes,
            allowsMultipleSelection: false
        ) { (result: Result<[URL], Error>) in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    session.importFile(at: url)
                }
            case .failure(let error):
                if error.isUserCancellation { return }
                session.importError = error.localizedDescription
            }
        }
        .alert(
            "Couldn't load the run",
            isPresented: Binding(
                get: { session.importError != nil },
                set: { if !$0 { session.importError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(session.importError ?? "")
        }
    }

    private var map: some View {
        TrajectoryMapView(samples: session.samples, playbackTime: session.playbackTime)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var panel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                title
                PlaybackControls(session: session)
                if let state = session.currentState {
                    positionReadout(state)
                    headingReadout(state)
                }
                ErrorChartView(session: session)
                importButtons
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(uiColor: .systemBackground))
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Odometry Replay")
                .font(.title2.weight(.semibold))
            Text(session.sourceName)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var importButtons: some View {
        HStack(spacing: 12) {
            Button("Load Demo") {
                session.loadDemo()
            }
            .accessibilityLabel("Load Demo")

            Button("Import CSV") {
                showImporter = true
            }
            .accessibilityLabel("Import CSV")
        }
        .buttonStyle(.bordered)
    }

    private var playbackClock: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !session.isPlaying)) { timeline in
            Color.clear
                .onChange(of: timeline.date) { _, date in
                    session.tick(at: date)
                }
        }
        .accessibilityHidden(true)
    }

    private func positionReadout(_ state: TrajectorySample) -> some View {
        readout(
            "Position error",
            String(format: "%.3f m", state.error.positionMeters),
            accessibility: "Position error \(String(format: "%.3f", state.error.positionMeters)) meters"
        )
    }

    private func headingReadout(_ state: TrajectorySample) -> some View {
        readout(
            "Heading error",
            String(format: "%+.2f°", state.error.headingDegrees),
            accessibility: "Heading error \(String(format: "%+.2f", state.error.headingDegrees)) degrees"
        )
    }

    private func readout(_ title: String, _ value: String, accessibility: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.monospacedDigit().weight(.semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }
}

private extension Error {
    var isUserCancellation: Bool {
        let nsError = self as NSError
        return nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError
    }
}
