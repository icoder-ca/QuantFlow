//
//  BackendConnectionBanner.swift
//  QuantFlow
//
//  Overlay banner for backend connectivity state.
//

import SwiftUI

struct BackendConnectionBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    let isConnected: Bool
    let lastRefreshDate: Date?

    var body: some View {
        if !isConnected {
            HStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Can't reach Mac Mini backend")
                        .font(.caption.weight(.semibold))
                    if let lastRefreshDate {
                        Text("Last update \(relativeDate(lastRefreshDate))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(QuantFlowTheme.cardFill(for: colorScheme).opacity(0.92))
                    .glassEffect(in: .rect(cornerRadius: 14))
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func relativeDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
