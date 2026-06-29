//
//  PositionDetailSheet.swift
//  QuantFlow
//
//  Detail sheet for viewing position information
//

import SwiftUI

struct PositionDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let position: Trade
    
    private var pnlColor: Color {
        if position.pnl >= 0 {
            return Color(hex: AppConfig.Design.profitGreen)
        } else {
            return Color(hex: AppConfig.Design.lossRed)
        }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(position.ticker)
                                .font(.system(size: 40, weight: .bold))
                            
                            Spacer()
                            
                            Text(position.action)
                                .font(.headline)
                                .foregroundColor(position.action == "BUY" ? .green : .red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .quantFlowCapsule(tinted: position.action == "BUY" ? .green : .red)
                        }
                        
                        if let companyName = position.companyName {
                            Text(companyName)
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                        
                        if let sector = position.sector {
                            Label(sector, systemImage: "building.2")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }

                        SourceBadge(source: position.source)
                    }
                    
                    Divider()
                    
                    // P&L Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Profit & Loss")
                            .font(.headline)
                        
                        HStack {
                            VStack(alignment: .leading) {
                                Text("Unrealized P&L")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Text(formatCurrency(position.pnl))
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(pnlColor)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing) {
                                Text("Return")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Text("\(formatPercent(position.pnlPercent))")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(pnlColor)
                            }
                        }
                    }
                    
                    Divider()
                    
                    // Position Details
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Position Details")
                            .font(.headline)
                        
                        DetailRow(label: "Shares", value: "\(Int(position.shares))")
                        DetailRow(label: "Entry Price", value: "$\(String(format: "%.2f", position.entryPrice))")
                        
                        if let currentPrice = position.currentPrice {
                            DetailRow(label: "Current Price", value: "$\(String(format: "%.2f", currentPrice))")
                        }
                        
                        if let stopLoss = position.stopLoss {
                            DetailRow(
                                label: "Stop Loss",
                                value: "$\(String(format: "%.2f", stopLoss))",
                                valueColor: .red
                            )
                        }
                        
                        if let takeProfit = position.takeProfit {
                            DetailRow(
                                label: "Take Profit",
                                value: "$\(String(format: "%.2f", takeProfit))",
                                valueColor: .green
                            )
                        }
                        
                        DetailRow(label: "Entry Date", value: formatDate(position.entryAt))
                        DetailRow(label: "Source", value: position.sourceLabel)
                        DetailRow(label: "Confidence", value: "\(position.confidence)%")
                    }
                    
                    if let reasoning = position.reasoning {
                        Divider()
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Agent Reasoning", systemImage: "brain.head.profile")
                                .font(.headline)
                                .foregroundColor(.blue)
                            
                            Text(reasoning)
                                .font(.body)
                                .foregroundColor(.primary)
                                .padding()
                                .quantFlowCard(cornerRadius: 12, tinted: QuantFlowTheme.gradientBlue)
                        }
                    }
                    
                    if let newsContext = position.newsContext {
                        Divider()
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Label("News Context", systemImage: "newspaper")
                                .font(.headline)
                            
                            Text(newsContext)
                                .font(.body)
                                .foregroundColor(.primary)
                                .padding()
                                .quantFlowCard(cornerRadius: 12)
                        }
                    }
                }
                .padding()
            }
            .quantFlowBackdrop()
            .navigationBarTitleDisplayMode(.inline)
            .quantFlowNavigationChrome()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func formatCurrency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? "$0.00"
    }
    
    private func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.1f", value))%"
    }
    
    private func formatDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: dateString) else {
            return dateString
        }
        
        let displayFormatter = DateFormatter()
        displayFormatter.dateStyle = .medium
        displayFormatter.timeStyle = .short
        return displayFormatter.string(from: date)
    }
}

struct DetailRow: View {
    let label: String
    let value: String
    var valueColor: Color = .primary
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .foregroundColor(valueColor)
        }
    }
}

#Preview {
    PositionDetailSheet(
        position: Trade(
            id: 1,
            ticker: "AAPL",
            companyName: "Apple Inc.",
            action: "BUY",
            shares: 10,
            entryPrice: 180.50,
            exitPrice: nil,
            currentPrice: 185.75,
            stopLoss: 175.0,
            takeProfit: 195.0,
            confidence: 85,
            reasoning: "Strong earnings beat with revenue exceeding expectations. iPhone sales showing robust growth in emerging markets. Services segment continues to expand margins.",
            newsContext: "Apple announces record Q4 results, beating analyst expectations across all segments.",
            status: "open",
            sector: "Technology",
            entryAt: "2024-01-15T10:30:00Z",
            exitAt: nil,
            realizedPnl: nil,
            unrealizedPnl: 52.50,
            source: "auto",
            modelMetadata: nil
        )
    )
}
