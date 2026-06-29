//
//  TradeRow.swift
//  QuantFlow
//
//  Row component for displaying trade information
//

import SwiftUI

struct TradeRow: View {
    let trade: Trade
    let showColorBar: Bool
    
    init(trade: Trade, showColorBar: Bool = false) {
        self.trade = trade
        self.showColorBar = showColorBar
    }
    
    private var pnlColor: Color {
        if trade.pnl >= 0 {
            return Color(hex: AppConfig.Design.profitGreen)
        } else {
            return Color(hex: AppConfig.Design.lossRed)
        }
    }
    
    private var statusBadgeColor: Color {
        Color(hex: trade.statusColor)
    }
    
    var body: some View {
        HStack(spacing: 0) {
            if showColorBar {
                Rectangle()
                    .fill(pnlColor)
                    .frame(width: 4)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(trade.ticker)
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    if trade.source.lowercased() != "auto" {
                        SourceBadge(source: trade.source)
                    }

                    Text(trade.action)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .quantFlowCapsule(tinted: trade.action == "BUY" ? .green : .red)
                        .foregroundStyle(trade.action == "BUY" ? .green : .red)
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(formatCurrency(trade.pnl))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(pnlColor)
                        
                        Text("\(formatPercent(trade.pnlPercent))")
                            .font(.caption)
                            .foregroundColor(pnlColor.opacity(0.8))
                    }
                }
                
                HStack {
                    if let companyName = trade.companyName {
                        Text(companyName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    Text(trade.status.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(statusBadgeColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .quantFlowCapsule(tinted: statusBadgeColor)
                }
                
                HStack(spacing: 12) {
                    Label("\(Int(trade.shares)) shares", systemImage: "chart.bar.fill")
                        .font(.caption2)
                    
                    Label("$\(String(format: "%.2f", trade.entryPrice))", systemImage: "arrow.down.circle")
                        .font(.caption2)
                    
                    if let currentPrice = trade.currentPrice {
                        Label("$\(String(format: "%.2f", currentPrice))", systemImage: "arrow.right.circle")
                            .font(.caption2)
                    } else if let exitPrice = trade.exitPrice {
                        Label("$\(String(format: "%.2f", exitPrice))", systemImage: "arrow.up.circle")
                            .font(.caption2)
                    }
                    
                    Spacer()
                    
                    Label("\(trade.confidence)%", systemImage: "brain.head.profile")
                        .font(.caption2)
                        .foregroundColor(.blue)
                }
                .foregroundColor(.secondary)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
        }
        .quantFlowCard(cornerRadius: 12)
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
}

#Preview {
    VStack(spacing: 16) {
        TradeRow(
            trade: Trade(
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
                reasoning: "Strong earnings beat",
                newsContext: nil,
                status: "open",
                sector: "Technology",
                entryAt: "2024-01-15T10:30:00Z",
                exitAt: nil,
                realizedPnl: nil,
                unrealizedPnl: 52.50,
                source: "auto",
                modelMetadata: nil
            ),
            showColorBar: true
        )
        
        TradeRow(
            trade: Trade(
                id: 2,
                ticker: "TSLA",
                companyName: "Tesla, Inc.",
                action: "SELL",
                shares: 5,
                entryPrice: 250.00,
                exitPrice: 240.00,
                currentPrice: nil,
                stopLoss: nil,
                takeProfit: nil,
                confidence: 72,
                reasoning: "Overvalued",
                newsContext: nil,
                status: "won",
                sector: "Automotive",
                entryAt: "2024-01-10T09:00:00Z",
                exitAt: "2024-01-14T15:30:00Z",
                realizedPnl: -50.00,
                unrealizedPnl: nil,
                source: "manual",
                modelMetadata: nil
            )
        )
    }
    .padding()
    .quantFlowBackdrop()
}
