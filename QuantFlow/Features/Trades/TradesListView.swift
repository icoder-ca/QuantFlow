//
//  TradesListView.swift
//  QuantFlow
//
//  List view for browsing and filtering trades
//

import SwiftUI

struct TradesListView: View {
    @EnvironmentObject var session: TradingSession
    @State private var selectedFilter: TradeFilter = .all
    @State private var selectedSource: TradeSourceFilter = .all
    @State private var selectedTrade: Trade?
    @State private var showingTradeDetail = false
    
    enum TradeFilter: String, CaseIterable {
        case all = "All"
        case open = "Open"
        case won = "Won"
        case lost = "Lost"
        case stopped = "Stopped"
    }

    enum TradeSourceFilter: String, CaseIterable {
        case all = "All Sources"
        case auto = "Auto"
        case manual = "Manual"
    }
    
    private var filteredTrades: [Trade] {
        let statusFiltered: [Trade]
        switch selectedFilter {
        case .all:
            statusFiltered = session.allTrades
        case .open:
            statusFiltered = session.allTrades.filter { $0.isOpen }
        case .won:
            statusFiltered = session.wonTrades
        case .lost:
            statusFiltered = session.lostTrades
        case .stopped:
            statusFiltered = session.stoppedTrades
        }

        switch selectedSource {
        case .all:
            return statusFiltered
        case .auto:
            return statusFiltered.filter { ["auto", "broker_sync"].contains($0.source.lowercased()) }
        case .manual:
            return statusFiltered.filter { $0.source.lowercased() == "manual" }
        }
    }
    
    private var totalPnL: Double {
        filteredTrades.reduce(0) { $0 + $1.pnl }
    }
    
    private var avgConfidence: Double {
        guard !filteredTrades.isEmpty else { return 0 }
        let total = filteredTrades.reduce(0) { $0 + Double($1.confidence) }
        return total / Double(filteredTrades.count)
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppConfig.Design.sectionSpacing) {
                    Picker("Filter", selection: $selectedFilter) {
                        ForEach(TradeFilter.allCases, id: \.self) { filter in
                            Text(filter.rawValue).tag(filter)
                        }
                    }
                    .quantFlowSegmentedControl()

                    Picker("Source", selection: $selectedSource) {
                        ForEach(TradeSourceFilter.allCases, id: \.self) { source in
                            Text(source.rawValue).tag(source)
                        }
                    }
                    .quantFlowSegmentedControl()

                    summaryBar()

                    if filteredTrades.isEmpty {
                        emptyStateView()
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredTrades) { trade in
                                Button {
                                    selectedTrade = trade
                                    showingTradeDetail = true
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                } label: {
                                    TradeRow(trade: trade)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
            }
            .quantFlowBackdrop()
            .navigationTitle("Trades")
            .navigationBarTitleDisplayMode(.large)
            .quantFlowNavigationChrome()
            .refreshable {
                await session.fetchTrades()
            }
            .sheet(isPresented: $showingTradeDetail) {
                if let trade = selectedTrade {
                    TradeDetailSheet(trade: trade)
                }
            }
            .task {
                await session.fetchTrades()
            }
        }
    }
    
    // MARK: - Summary Bar
    
    @ViewBuilder
    private func summaryBar() -> some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Total Trades")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(filteredTrades.count)")
                    .font(.title3.weight(.bold))
                    .contentTransition(.numericText())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Total P&L")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(formatCurrency(totalPnL))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(totalPnL >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                    .contentTransition(.numericText())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Avg Confidence")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(String(format: "%.0f", avgConfidence))%")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(QuantFlowTheme.gradientBlue)
                    .contentTransition(.numericText())
            }

            Spacer()
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
    
    // MARK: - Empty State
    
    @ViewBuilder
    private func emptyStateView() -> some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 50))
                .foregroundColor(.secondary)
            
            Text("No \(selectedFilter.rawValue.lowercased()) trades")
                .font(.headline)
                .foregroundColor(.secondary)
            
            if selectedFilter == .all {
                Text("Trades will appear here once the agent starts trading")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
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
}

#Preview {
    TradesListView()
        .environmentObject(TradingSession.shared)
}
