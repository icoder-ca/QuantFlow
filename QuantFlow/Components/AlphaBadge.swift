//
//  AlphaBadge.swift
//  QuantFlow
//
//  Compact performance badge for alpha vs SPY.
//

import SwiftUI

struct AlphaBadge: View {
    let alpha: Double

    private var tint: Color {
        alpha >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed)
    }

    private var valueText: String {
        let sign = alpha >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", alpha))%"
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: alpha >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.caption2)
            Text("\(valueText) vs SPY")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .quantFlowCapsule(tinted: tint)
    }
}
