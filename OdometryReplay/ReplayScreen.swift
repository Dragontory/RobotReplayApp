import Foundation
import OdometryCore
import SwiftUI

struct ReplayScreen: View {
    let samples: [TrajectorySample]
    /// Selected instant shared by the map and the numeric readouts.
    private let playbackTime = 6.7

    var body: some View {
        GeometryReader { proxy in
            let landscape = proxy.size.width > proxy.size.height
            if landscape {
                HStack(spacing: 0) {
                    map
                    Divider()
                    readoutColumn
                        .frame(width: min(300, proxy.size.width * 0.34))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    map
                    Divider()
                    readoutRow
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var map: some View {
        TrajectoryMapView(samples: samples, playbackTime: playbackTime)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var readoutColumn: some View {
        VStack(alignment: .leading, spacing: 16) {
            title
            timeReadout
            if let state = currentState {
                positionReadout(state)
                headingReadout(state)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(uiColor: .systemBackground))
    }

    private var readoutRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
            HStack(alignment: .top, spacing: 24) {
                timeReadout
                if let state = currentState {
                    positionReadout(state)
                    headingReadout(state)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .systemBackground))
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Odometry Replay")
                .font(.title2.weight(.semibold))
            Text("Demo run")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var timeReadout: some View {
        readout(
            "Time",
            String(format: "%.3f s", playbackTime),
            accessibility: "Time \(String(format: "%.3f", playbackTime)) seconds"
        )
    }

    private var currentState: TrajectorySample? {
        PoseInterpolation.state(in: samples, at: playbackTime)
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
