import Charts
import Foundation
import SwiftUI

struct ErrorChartView: View {
    @Bindable var session: ReplaySession

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Error", selection: $session.metric) {
                ForEach(ErrorChartMetric.allCases) { metric in
                    Text(metric.title).tag(metric)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Error shown on the chart")

            Chart {
                ForEach(session.samples, id: \.timeSeconds) { sample in
                    LineMark(
                        x: .value("Time", sample.timeSeconds),
                        y: .value("Error", session.metric.value(sample))
                    )
                    .foregroundStyle(Color(red: 0.90, green: 0.42, blue: 0.12))
                    .interpolationMethod(.linear)
                }
                RuleMark(x: .value("Time", session.playbackTime))
                    .foregroundStyle(.primary)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            .chartXScale(domain: session.timeRange)
            .chartXAxisLabel("Time (s)")
            .chartYAxisLabel(session.metric.axisLabel)
            .chartLegend(.hidden)
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .highPriorityGesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    seek(proxy: proxy, geometry: geometry, at: value.location)
                                }
                        )
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 180)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(chartLabel)
            .accessibilityAdjustableAction { direction in
                let span = max(session.endTime - session.startTime, 0)
                let step = max(span / 40, 0.05)
                switch direction {
                case .increment:
                    session.scrub(to: session.playbackTime + step)
                case .decrement:
                    session.scrub(to: session.playbackTime - step)
                @unknown default:
                    break
                }
            }
        }
    }

    private var chartLabel: String {
        let time = String(format: "%.3f", session.playbackTime)
        guard let state = session.currentState else {
            return "Error chart at \(time) seconds. Swipe up or down to move the playback time."
        }
        switch session.metric {
        case .position:
            let meters = String(format: "%.3f", state.error.positionMeters)
            return "Position error chart at \(time) seconds, \(meters) meters. Swipe up or down to move the playback time."
        case .heading:
            let degrees = String(format: "%+.2f", state.error.headingDegrees)
            return "Heading error chart at \(time) seconds, \(degrees) degrees. Swipe up or down to move the playback time."
        }
    }

    private func seek(proxy: ChartProxy, geometry: GeometryProxy, at location: CGPoint) {
        guard let plotAnchor = proxy.plotFrame else { return }
        let plot = geometry[plotAnchor]
        let xInPlot = location.x - plot.origin.x
        guard let time = proxy.value(atX: xInPlot, as: Double.self) else { return }
        session.scrub(to: time)
    }
}
