//
//  AlertHistoryRow.swift
//  QuantFlow
//
//  Shared row for manual researcher alert history.
//

import SwiftUI

struct AlertHistoryRow: View {
    let alert: AlertRecommendation

    private var actionColor: Color {
        alert.action.uppercased() == "BUY" ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed)
    }

    private var urgencyColor: Color {
        switch alert.urgency.lowercased() {
        case "high":
            return .red
        case "medium":
            return .orange
        default:
            return .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(alert.action.uppercased()) \(alert.ticker)")
                    .font(.headline)
                    .foregroundStyle(actionColor)
                Spacer()
                SourceBadge(source: "manual")
                Text("\(alert.confidence)%")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .quantFlowCapsule(tinted: actionColor)
            }
            Text(alert.reasoning)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            HStack {
                Text(alert.channel.uppercased())
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.blue)
                Spacer()
                Text(alert.urgency.capitalized)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(urgencyColor)
                Text(alert.status.capitalized)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
}
