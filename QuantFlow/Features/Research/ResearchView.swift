//
//  ResearchView.swift
//  QuantFlow
//
//  View for displaying agent research and market analysis
//

import SwiftUI

struct ResearchView: View {
    @EnvironmentObject var session: TradingSession
    @State private var showingWatchlistSheet = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppConfig.Design.sectionSpacing) {
                    Text("High-conviction picks are sent to iMessage automatically.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .quantFlowCard(cornerRadius: 12)

                    // Market Regime
                    if let research = session.research {
                        marketRegimeSection(research: research)
                        
                        // Sector Sentiment
                        sectorSentimentSection(research: research)
                        
                        // Agent Thinking
                        if let analysis = research.lastAnalysis {
                            agentThinkingSection(analysis: analysis)
                        }
                    }
                    
                    // Watchlist
                    watchlistSection()
                    
                    // News Feed
                    if let research = session.research {
                        newsFeedSection(news: research.newsHeadlines)
                    }

                    alertHistorySection()
                }
                .padding()
            }
            .quantFlowBackdrop()
            .navigationTitle("Research")
            .navigationBarTitleDisplayMode(.large)
            .quantFlowNavigationChrome()
            .refreshable {
                await refreshData()
            }
            .task {
                await refreshData()
            }
            .sheet(isPresented: $showingWatchlistSheet) {
                WatchlistManagerSheet()
                    .environmentObject(session)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingWatchlistSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
        }
    }
    
    // MARK: - Market Regime Section
    
    @ViewBuilder
    private func marketRegimeSection(research: AgentResearch) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Market Regime", systemImage: "chart.line.uptrend.xyaxis")
                .quantFlowSectionHeader()
            
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(research.marketRegime.uppercased())
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(Color(hex: research.regimeColor))
                    
                    Spacer()
                    
                    Image(systemName: getRegimeIcon(research.marketRegime))
                        .font(.system(size: 32))
                        .foregroundColor(Color(hex: research.regimeColor))
                }
                
                if let reasoning = research.regimeReasoning {
                    Text(reasoning)
                        .font(.body)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .quantFlowCard(tinted: Color(hex: research.regimeColor))
        }
    }
    
    // MARK: - Sector Sentiment Section
    
    @ViewBuilder
    private func sectorSentimentSection(research: AgentResearch) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Sector Sentiment", systemImage: "building.2")
                .quantFlowSectionHeader()
            
            if research.sectorSentiment.isEmpty {
                emptyCard(message: "No sector data available")
            } else {
                SectorHeatmap(sectorSentiment: research.sectorSentiment)
            }
        }
    }
    
    // MARK: - Agent Thinking Section
    
    @ViewBuilder
    private func agentThinkingSection(analysis: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Agent Analysis", systemImage: "brain.head.profile")
                .font(.headline)
                .foregroundColor(.blue)
            
            ScrollView {
                Text(analysis)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(.primary)
                    .padding()
            }
            .frame(maxHeight: 300)
            .quantFlowCard(cornerRadius: 12, tinted: QuantFlowTheme.gradientBlue)
        }
    }
    
    // MARK: - Watchlist Section
    
    @ViewBuilder
    private func watchlistSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Watchlist", systemImage: "eye")
                    .quantFlowSectionHeader()
                
                Spacer()
                
                if !session.manualWatchlist.isEmpty {
                    Text("\(session.manualWatchlist.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .quantFlowCapsule()
                }
            }
            
            if session.manualWatchlist.isEmpty {
                emptyCard(message: "No stocks in watchlist")
            } else {
                ForEach(session.manualWatchlist) { item in
                    WatchlistItemRow(item: item)
                }
            }
        }
    }
    
    // MARK: - News Feed Section
    
    @ViewBuilder
    private func newsFeedSection(news: [NewsItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Latest News", systemImage: "newspaper")
                .quantFlowSectionHeader()
            
            if news.isEmpty {
                emptyCard(message: "No recent news")
            } else {
                ForEach(news) { item in
                    NewsItemRow(item: item)
                }
            }
        }
    }

    @ViewBuilder
    private func alertHistorySection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Manual Alerts", systemImage: "bell.badge")
                .quantFlowSectionHeader()

            if session.alerts.isEmpty {
                emptyCard(message: "No manual alerts yet")
            } else {
                ForEach(session.recentAlerts) { alert in
                    AlertHistoryRow(alert: alert)
                }
            }
        }
    }
    
    // MARK: - Helper Views
    
    @ViewBuilder
    private func emptyCard(message: String) -> some View {
        VStack {
            Text(message)
                .foregroundColor(.secondary)
                .padding()
        }
        .frame(maxWidth: .infinity)
        .quantFlowCard(cornerRadius: 12)
    }
    
    // MARK: - Helper Functions
    
    private func getRegimeIcon(_ regime: String) -> String {
        switch regime.lowercased() {
        case "bull":
            return "arrow.up.right.circle.fill"
        case "bear":
            return "arrow.down.right.circle.fill"
        default:
            return "arrow.left.and.right.circle.fill"
        }
    }
    
    private func refreshData() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await session.fetchResearch() }
            group.addTask { await session.fetchWatchlist() }
            group.addTask { await session.fetchAlerts() }
        }
    }
}

// MARK: - Watchlist Item Row

struct WatchlistItemRow: View {
    let item: WatchlistItem
    
    private var signalColor: Color {
        Color(hex: item.signalColor)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.ticker)
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Text(item.companyName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text("$\(String(format: "%.2f", item.currentPrice))")
                        .font(.headline)
                    
                    if let valuationDiff = item.valuationDiff {
                        Text("\(formatPercent(valuationDiff))")
                            .font(.caption)
                            .foregroundColor(valuationDiff >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                    }
                }
            }
            
            HStack {
                Text(item.sector)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .quantFlowCapsule()
                
                Spacer()
                
                HStack(spacing: 4) {
                    Text(item.signal.uppercased())
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(signalColor)
                    
                    ForEach(0..<5, id: \.self) { index in
                        Circle()
                            .fill(index < item.signalStrength ? signalColor : Color.gray.opacity(0.3))
                            .frame(width: 6, height: 6)
                    }
                }
            }
            
            if let reasoning = item.reasoning {
                Text(reasoning)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
    
    private func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.1f", value))%"
    }
}

// MARK: - News Item Row

struct NewsItemRow: View {
    let item: NewsItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.source)
                    .font(.caption)
                    .foregroundColor(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .quantFlowCapsule(tinted: .blue)
                
                Spacer()
                
                if !item.relativeTimeString.isEmpty {
                    Text(item.relativeTimeString)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Text(item.headline)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            
            if let tickers = item.relevantTickers, !tickers.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "tag")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    ForEach(tickers.prefix(5), id: \.self) { ticker in
                        Text(ticker)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .quantFlowCapsule()
                    }
                }
            }
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
}

#Preview {
    ResearchView()
        .environmentObject(TradingSession.shared)
}
