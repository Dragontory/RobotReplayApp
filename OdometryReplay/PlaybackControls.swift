import Foundation
import SwiftUI

struct PlaybackControls: View {
    @Bindable var session: ReplaySession

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    session.togglePlay()
                } label: {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!session.canPlay)
                .accessibilityLabel(session.isPlaying ? "Pause" : "Play")

                Button {
                    session.restart()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Restart")

                Picker("Speed", selection: $session.speed) {
                    ForEach(PlaybackSpeed.allCases) { speed in
                        Text(speed.label)
                            .tag(speed)
                            .accessibilityLabel(speed.accessibilityName)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Playback speed")
            }

            Slider(
                value: $session.playbackTime,
                in: session.timeRange,
                onEditingChanged: { editing in
                    if editing {
                        session.pause()
                    }
                }
            )
            .disabled(!session.canPlay)
            .accessibilityLabel("Playback position")
            .accessibilityValue("\(clock(session.playbackTime)) of \(clock(session.endTime)) seconds")

            Text("\(clock(session.playbackTime)) / \(clock(session.endTime)) s")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel("Elapsed \(clock(session.playbackTime)) seconds of \(clock(session.endTime)) seconds")
        }
    }

    private func clock(_ time: Double) -> String {
        String(format: "%.3f", time)
    }
}
