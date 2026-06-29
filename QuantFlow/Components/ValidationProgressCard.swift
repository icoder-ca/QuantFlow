//
//  ValidationProgressCard.swift
//  QuantFlow
//
//  Paper-to-live readiness checklist card.
//

import SwiftUI

struct ValidationProgressCard: View {
    let gate: ValidationGate

    private var checks: [(String, Bool)] {
        [
            ("Alpha vs SPY is positive", gate.paperAlphaPositive),
            ("Max drawdown is in bounds", gate.maxDrawdownOk),
            ("Win rate is stable", gate.winRateStable),
            ("Enough paper trades", gate.enoughTrades)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Paper Readiness", systemImage: "checklist")
                    .font(.headline)
                Spacer()
                Text(gate.eligibleForLive ? "Eligible" : "In Progress")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(gate.eligibleForLive ? .green : .orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .quantFlowCapsule(tinted: gate.eligibleForLive ? .green : .orange)
            }

            ForEach(checks, id: \.0) { item in
                HStack(spacing: 10) {
                    Image(systemName: item.1 ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(item.1 ? .green : .secondary)
                    Text(item.0)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
        .padding()
        .quantFlowCard(cornerRadius: 14)
    }
}
