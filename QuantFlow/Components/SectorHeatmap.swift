//
//  SectorHeatmap.swift
//  QuantFlow
//
//  Heatmap visualization for sector sentiment
//

import SwiftUI

struct SectorHeatmap: View {
    let sectorSentiment: [String: String]
    
    private let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Array(sectorSentiment.keys.sorted()), id: \.self) { sector in
                SectorCell(
                    sector: sector,
                    sentiment: sectorSentiment[sector] ?? "neutral"
                )
            }
        }
    }
}

struct SectorCell: View {
    let sector: String
    let sentiment: String
    
    private var sentimentColor: Color {
        switch sentiment.lowercased() {
        case "bullish", "strong buy":
            return Color(hex: AppConfig.Design.profitGreen)
        case "bearish", "strong sell":
            return Color(hex: AppConfig.Design.lossRed)
        case "positive":
            return Color(hex: AppConfig.Design.profitGreen).opacity(0.7)
        case "negative":
            return Color(hex: AppConfig.Design.lossRed).opacity(0.7)
        default:
            return Color.gray
        }
    }
    
    private var sentimentIcon: String {
        switch sentiment.lowercased() {
        case "bullish", "strong buy", "positive":
            return "arrow.up.right"
        case "bearish", "strong sell", "negative":
            return "arrow.down.right"
        default:
            return "minus"
        }
    }
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: sentimentIcon)
                .font(.title3)
                .foregroundColor(sentimentColor)
            
            Text(sector)
                .font(.caption)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            
            Text(sentiment.capitalized)
                .font(.caption2)
                .foregroundColor(sentimentColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .quantFlowCard(cornerRadius: 12, tinted: sentimentColor)
    }
}

#Preview {
    SectorHeatmap(
        sectorSentiment: [
            "Technology": "bullish",
            "Healthcare": "positive",
            "Finance": "neutral",
            "Energy": "bearish",
            "Consumer": "positive",
            "Industrial": "neutral"
        ]
    )
    .padding()
    .quantFlowBackdrop()
}
