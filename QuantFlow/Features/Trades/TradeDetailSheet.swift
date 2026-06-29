//
//  TradeDetailSheet.swift
//  QuantFlow
//
//  Detail sheet for viewing complete trade information
//

import SwiftUI

struct TradeDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let trade: Trade
    
    private var pnlColor: Color {
        if trade.pnl >= 0 {
            return Color(hex: AppConfig.Design.profitGreen)
        } else {
            return Color(hex: AppConfig.Design.lossRed)
        }
    }
    
    private var statusColor: Color {
        Color(hex: trade.statusColor)
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    headerSection()
                    
                    Divider()
                    
                    // P&L Section
                    pnlSection()
                    
                    Divider()
                    
                    // Trade Details
                    tradeDetailsSection()
                    
                    // Reasoning
                    if let reasoning = trade.reasoning {
                        Divider()
                        reasoningSection(reasoning: reasoning)
                    }
                    
                    // News Context
                    if let newsContext = trade.newsContext {
                        Divider()
                        newsContextSection(newsContext: newsContext)
                    }

                    if let metadata = trade.modelMetadata, !metadata.isEmpty {
                        Divider()
                        modelMetadataSection(metadata: metadata)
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
    
    // MARK: - Header Section
    
    @ViewBuilder
    private func headerSection() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(trade.ticker)
                    .font(.system(size: 40, weight: .bold))
                
                Spacer()
                
                Text(trade.action)
                    .font(.headline)
                    .foregroundColor(trade.action == "BUY" ? .green : .red)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .quantFlowCapsule(tinted: trade.action == "BUY" ? .green : .red)
            }
            
            if let companyName = trade.companyName {
                Text(companyName)
                    .font(.title3)
                    .foregroundColor(.secondary)
            }
            
            HStack {
                if let sector = trade.sector {
                    Label(sector, systemImage: "building.2")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                SourceBadge(source: trade.source)
                
                Text(trade.status.uppercased())
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .quantFlowCapsule(tinted: statusColor)
            }
        }
    }
    
    // MARK: - P&L Section
    
    @ViewBuilder
    private func pnlSection() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(trade.isOpen ? "Unrealized P&L" : "Realized P&L")
                .font(.headline)
            
            HStack {
                VStack(alignment: .leading) {
                    Text("Profit/Loss")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text(formatCurrency(trade.pnl))
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(pnlColor)
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("Return")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text("\(formatPercent(trade.pnlPercent))")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(pnlColor)
                }
            }
        }
    }
    
    // MARK: - Trade Details Section
    
    @ViewBuilder
    private func tradeDetailsSection() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Trade Details")
                .font(.headline)
            
            DetailRow(label: "Shares", value: "\(Int(trade.shares))")
            DetailRow(label: "Entry Price", value: "$\(String(format: "%.2f", trade.entryPrice))")
            
            if let exitPrice = trade.exitPrice {
                DetailRow(label: "Exit Price", value: "$\(String(format: "%.2f", exitPrice))")
            }
            
            if let currentPrice = trade.currentPrice {
                DetailRow(label: "Current Price", value: "$\(String(format: "%.2f", currentPrice))")
            }
            
            if let stopLoss = trade.stopLoss {
                DetailRow(
                    label: "Stop Loss",
                    value: "$\(String(format: "%.2f", stopLoss))",
                    valueColor: Color(hex: AppConfig.Design.lossRed)
                )
            }
            
            if let takeProfit = trade.takeProfit {
                DetailRow(
                    label: "Take Profit",
                    value: "$\(String(format: "%.2f", takeProfit))",
                    valueColor: Color(hex: AppConfig.Design.profitGreen)
                )
            }
            
            DetailRow(label: "Entry Date", value: formatDate(trade.entryAt))
            DetailRow(label: "Source", value: trade.sourceLabel)
            
            if let exitAt = trade.exitAt {
                DetailRow(label: "Exit Date", value: formatDate(exitAt))
                
                if let entryDate = parseDate(trade.entryAt), let exitDate = parseDate(exitAt) {
                    let days = Calendar.current.dateComponents([.day], from: entryDate, to: exitDate).day ?? 0
                    DetailRow(label: "Hold Time", value: "\(days) days")
                }
            }
            
            Divider()
            
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Confidence")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Image(systemName: "brain.head.profile")
                            .font(.caption)
                        Text("\(trade.confidence)%")
                            .font(.headline)
                    }
                    .foregroundColor(.blue)
                }
                
                Spacer()
                
                // Confidence bar
                ProgressView(value: Double(trade.confidence), total: 100)
                    .progressViewStyle(.linear)
                    .tint(.blue)
                    .frame(width: 150)
            }
        }
    }
    
    // MARK: - Reasoning Section
    
    @ViewBuilder
    private func reasoningSection(reasoning: String) -> some View {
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
    
    // MARK: - News Context Section
    
    @ViewBuilder
    private func newsContextSection(newsContext: String) -> some View {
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

    @ViewBuilder
    private func modelMetadataSection(metadata: [String: JSONValue]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Model Metadata", systemImage: "cpu")
                .font(.headline)
            ForEach(metadata.keys.sorted(), id: \.self) { key in
                if let value = metadata[key] {
                    DetailRow(
                        label: key.replacingOccurrences(of: "_", with: " ").capitalized,
                        value: value.stringValue
                    )
                }
            }
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
    
    // MARK: - Helper Functions
    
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
        guard let date = parseDate(dateString) else {
            return dateString
        }
        
        let displayFormatter = DateFormatter()
        displayFormatter.dateStyle = .medium
        displayFormatter.timeStyle = .short
        return displayFormatter.string(from: date)
    }
    
    private func parseDate(_ dateString: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: dateString)
    }
}

#Preview {
    TradeDetailSheet(
        trade: Trade(
            id: 1,
            ticker: "AAPL",
            companyName: "Apple Inc.",
            action: "BUY",
            shares: 10,
            entryPrice: 180.50,
            exitPrice: 195.75,
            currentPrice: nil,
            stopLoss: 175.0,
            takeProfit: 195.0,
            confidence: 85,
            reasoning: "Strong earnings beat with revenue exceeding expectations. iPhone sales showing robust growth in emerging markets. Services segment continues to expand margins. Technical indicators showing bullish momentum.",
            newsContext: "Apple announces record Q4 results, beating analyst expectations across all segments. CEO Tim Cook highlights strong international growth and services momentum.",
            status: "won",
            sector: "Technology",
            entryAt: "2024-01-15T10:30:00Z",
            exitAt: "2024-01-22T15:45:00Z",
            realizedPnl: 152.50,
            unrealizedPnl: nil,
            source: "auto",
            modelMetadata: nil
        )
    )
}
