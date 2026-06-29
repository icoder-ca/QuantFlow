//
//  AgentStatusStrip.swift
//  QuantFlow
//
//  Compact strip for broker and scan status.
//

import SwiftUI

struct AgentStatusStrip: View {
    let summary: PortfolioSummary
    let brokerStatus: BrokerStatus?

    var body: some View {
        HStack(spacing: 16) {
            statusItem(
                icon: "dot.radiowaves.left.and.right",
                label: brokerStatus?.name ?? "IBKR",
                value: brokerStatus?.connected == true ? "Connected" : "Disconnected",
                tint: brokerStatus?.connected == true ? .green : .orange
            )

            statusItem(
                icon: summary.tradingMode.lowercased() == "live" ? "exclamationmark.shield" : "testtube.2",
                label: "Mode",
                value: summary.tradingMode.uppercased(),
                tint: summary.tradingMode.lowercased() == "live" ? .red : .blue
            )

            if let nextScan = summary.nextScanAt {
                statusItem(
                    icon: "clock.arrow.circlepath",
                    label: "Next",
                    value: relativeDate(nextScan),
                    tint: .secondary
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .quantFlowCard(cornerRadius: 14)
    }

    @ViewBuilder
    private func statusItem(icon: String, label: String, value: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func relativeDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: dateString) else {
            return dateString
        }
        let relativeFormatter = RelativeDateTimeFormatter()
        relativeFormatter.unitsStyle = .abbreviated
        return relativeFormatter.localizedString(for: date, relativeTo: Date())
    }
}
