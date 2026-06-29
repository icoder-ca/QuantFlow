//
//  StatCard.swift
//  QuantFlow
//
//  Reusable card component for displaying statistics
//

import SwiftUI

struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String?
    let color: Color
    let icon: String?

    init(
        title: String,
        value: String,
        subtitle: String? = nil,
        color: Color = .secondary,
        icon: String? = nil
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.color = color
        self.icon = icon
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Spacer()

                if let icon = icon {
                    Image(systemName: icon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(color)
                }
            }

            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(color)
                .contentTransition(.numericText())

            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(AppConfig.Design.cardPadding)
        .quantFlowCard()
    }
}

#Preview {
    VStack(spacing: 16) {
        StatCard(
            title: "Today's P&L",
            value: "$1,234.56",
            subtitle: "+2.5%",
            color: .green,
            icon: "arrow.up.right"
        )

        StatCard(
            title: "Win Rate",
            value: "68.5%",
            color: QuantFlowTheme.gradientBlue
        )
    }
    .padding()
    .quantFlowBackdrop()
}
