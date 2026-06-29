//
//  SourceBadge.swift
//  QuantFlow
//
//  Badge for trade/recommendation source attribution.
//

import SwiftUI

struct SourceBadge: View {
    let source: String

    private var normalizedSource: String {
        source.lowercased()
    }

    private var label: String {
        switch normalizedSource {
        case "auto":
            return "Auto"
        case "manual":
            return "Manual"
        case "broker_sync":
            return "Synced"
        default:
            return source.capitalized
        }
    }

    private var tint: Color {
        switch normalizedSource {
        case "manual":
            return .orange
        case "broker_sync":
            return .secondary
        default:
            return QuantFlowTheme.gradientBlue
        }
    }

    var body: some View {
        Text(label)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .quantFlowCapsule(tinted: tint)
    }
}
