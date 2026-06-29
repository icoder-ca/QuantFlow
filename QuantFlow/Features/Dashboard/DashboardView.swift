//
//  DashboardView.swift
//  QuantFlow
//
//  Main dashboard view showing portfolio summary and positions
//

import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var session: TradingSession
    @State private var selectedPosition: Trade?
    @State private var showingPositionDetail = false
    @State private var showingWatchlistSheet = false
    @State private var selectedAgent: DashboardAgent = .auto

    enum DashboardAgent: String, CaseIterable {
        case auto = "Auto Trader"
        case manual = "Manual Research"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppConfig.Design.sectionSpacing) {
                    agentPicker()

                    if selectedAgent == .auto {
                        autoTraderPane()
                    } else {
                        manualResearchPane()
                    }
                }
                .padding()
            }
            .quantFlowBackdrop()
            .navigationTitle("Dashboard")
            .navigationBarTitleDisplayMode(.large)
            .quantFlowNavigationChrome()
            .refreshable {
                await session.refreshDashboardData()
            }
            .sheet(isPresented: $showingPositionDetail) {
                if let position = selectedPosition {
                    PositionDetailSheet(position: position)
                }
            }
            .sheet(isPresented: $showingWatchlistSheet) {
                WatchlistManagerSheet()
                    .environmentObject(session)
            }
            .toolbar {
                if selectedAgent == .manual {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showingWatchlistSheet = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                        }
                    }
                }
            }
            .task {
                await session.refreshDashboardData()
                await session.fetchTrades()
                await session.fetchWatchlist()
            }
        }
    }

    // MARK: - Section Layout

    @ViewBuilder
    private func agentPicker() -> some View {
        Picker("Agent", selection: $selectedAgent) {
            ForEach(DashboardAgent.allCases, id: \.self) { agent in
                Text(agent.rawValue).tag(agent)
            }
        }
        .quantFlowSegmentedControl()
    }

    @ViewBuilder
    private func autoTraderPane() -> some View {
        if let summary = session.summary {
            heroSection(summary: summary)
            if let alpha = summary.alpha {
                HStack {
                    AlphaBadge(alpha: alpha)
                    Spacer()
                }
            }
            AgentStatusStrip(summary: summary, brokerStatus: session.brokerStatus)
            statsGrid(summary: summary)
            if let gate = session.validationGate, !gate.eligibleForLive {
                ValidationProgressCard(gate: gate)
            }
        } else {
            heroSectionPlaceholder()
            statsGridPlaceholder()
        }

        activePositionsSection(positions: session.autoPositions)
        recentActivitySection(trades: session.recentAutoActivity)
    }

    @ViewBuilder
    private func manualResearchPane() -> some View {
        manualStatusSection()
        manualWatchlistSection()
        manualAlertsSection()
    }

    @ViewBuilder
    private func heroSection(summary: PortfolioSummary) -> some View {
        VStack(spacing: 16) {
            // Portfolio Value
            VStack(spacing: 8) {
                Text("Portfolio Value")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text(formatCurrency(summary.portfolioValue))
                    .font(.system(size: 48, weight: .bold))
                
                HStack(spacing: 8) {
                    Image(systemName: summary.dailyChangePercent >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption)
                    Text("\(formatPercent(summary.dailyChangePercent))")
                        .font(.headline)
                }
                .foregroundStyle(summary.dailyChangePercent >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .quantFlowCapsule(
                    tinted: summary.dailyChangePercent >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed)
                )
            }
            
            // Unrealized P&L
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Unrealized P&L")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Text(formatCurrency(summary.unrealizedPnl))
                            .font(.title3)
                            .fontWeight(.semibold)
                        Text("(\(formatPercent(summary.unrealizedPnlPercent)))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .foregroundColor(summary.unrealizedPnl >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                }
                
                Spacer()
                
                // Sparkline (mock data for now)
                if !session.performanceData.isEmpty {
                    let values = session.performanceData.suffix(30).map { $0.portfolioValue }
                    SparklineChart(
                        data: values,
                        color: summary.dailyChangePercent >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed)
                    )
                    .frame(width: 120)
                }
            }
        }
        .padding()
        .quantFlowCard(tinted: QuantFlowTheme.gradientBlue)
    }
    
    @ViewBuilder
    private func heroSectionPlaceholder() -> some View {
        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.gray.opacity(0.2))
                .frame(height: 60)
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.gray.opacity(0.2))
                .frame(height: 30)
        }
        .padding()
        .quantFlowCard()
        .redacted(reason: .placeholder)
    }
    
    // MARK: - Stats Grid
    
    @ViewBuilder
    private func statsGrid(summary: PortfolioSummary) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            StatCard(
                title: "Today's P&L",
                value: formatCurrency(summary.todaysPnl),
                subtitle: formatPercent((summary.todaysPnl / summary.portfolioValue) * 100),
                color: summary.todaysPnl >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed),
                icon: summary.todaysPnl >= 0 ? "arrow.up.right" : "arrow.down.right"
            )
            
            StatCard(
                title: "All-Time P&L",
                value: formatCurrency(summary.allTimePnl),
                subtitle: formatPercent(summary.allTimePnlPercent),
                color: summary.allTimePnl >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed),
                icon: "chart.line.uptrend.xyaxis"
            )
            
            StatCard(
                title: "Win Rate",
                value: "\(String(format: "%.1f", summary.winRate))%",
                subtitle: "\(summary.tradesWon) / \(summary.totalTrades) trades",
                color: Color(hex: AppConfig.Design.accentColor),
                icon: "target"
            )
            
            StatCard(
                title: "Total Trades",
                value: "\(summary.totalTrades)",
                subtitle: "\(summary.openPositions) open",
                color: .secondary,
                icon: "chart.bar.fill"
            )
        }
    }
    
    @ViewBuilder
    private func statsGridPlaceholder() -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: AppConfig.Design.cardCornerRadius)
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 100)
                    .redacted(reason: .placeholder)
            }
        }
    }
    
    // MARK: - Active Positions Section
    
    @ViewBuilder
    private func activePositionsSection(positions: [Trade]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Active Positions", systemImage: "chart.line.uptrend.xyaxis")
                    .quantFlowSectionHeader()
                Spacer()
                if !positions.isEmpty {
                    Text("\(positions.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .quantFlowCapsule()
                }
            }
            
            if positions.isEmpty {
                emptyStateView(
                    icon: "chart.xyaxis.line",
                    message: "No active positions"
                )
            } else {
                ForEach(positions) { position in
                    Button {
                        selectedPosition = position
                        showingPositionDetail = true
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        TradeRow(trade: position, showColorBar: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
    
    // MARK: - Recent Activity Section
    
    @ViewBuilder
    private func recentActivitySection(trades: [Trade]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Recent Activity", systemImage: "clock.arrow.circlepath")
                .quantFlowSectionHeader()
            
            if trades.isEmpty {
                emptyStateView(
                    icon: "tray",
                    message: "No recent activity"
                )
            } else {
                ForEach(trades) { trade in
                    ActivityRow(trade: trade)
                }
            }
        }
    }

    @ViewBuilder
    private func manualStatusSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Manual Researcher", systemImage: "message.badge.waveform")
                .quantFlowSectionHeader()
            VStack(alignment: .leading, spacing: 8) {
                Text("High-conviction picks are sent to iMessage via OpenClaw.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let latest = session.alerts.first {
                    Text("Latest alert: \(latest.action.uppercased()) \(latest.ticker)")
                        .font(.caption.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .quantFlowCard(cornerRadius: 12)
        }
    }

    @ViewBuilder
    private func manualWatchlistSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Manual Watchlist", systemImage: "eye")
                    .quantFlowSectionHeader()
                Spacer()
                Text("\(session.manualWatchlist.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .quantFlowCapsule()
            }

            if session.manualWatchlist.isEmpty {
                emptyStateView(icon: "list.bullet", message: "No manual watchlist items")
            } else {
                ForEach(session.manualWatchlist.prefix(5)) { item in
                    WatchlistItemRow(item: item)
                }
            }
        }
    }

    @ViewBuilder
    private func manualAlertsSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Recent iMessage Alerts", systemImage: "bell.badge")
                .quantFlowSectionHeader()

            if session.alerts.isEmpty {
                emptyStateView(icon: "bell.slash", message: "No manual alerts yet")
            } else {
                ForEach(session.alerts.prefix(5)) { alert in
                    AlertHistoryRow(alert: alert)
                }
            }
        }
    }
    
    // MARK: - Helper Views
    
    @ViewBuilder
    private func emptyStateView(icon: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text(message)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .quantFlowCard(cornerRadius: 12)
    }
    
    // MARK: - Formatting Helpers
    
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

// MARK: - Activity Row Component

struct ActivityRow: View {
    let trade: Trade
    
    private var actionIcon: String {
        switch trade.action {
        case "BUY":
            return "arrow.up.right"
        case "SELL":
            return "arrow.down.left"
        default:
            return "arrow.left.arrow.right"
        }
    }
    
    private var actionColor: Color {
        switch trade.action {
        case "BUY":
            return .green
        case "SELL":
            return .red
        default:
            return .gray
        }
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: actionIcon)
                .font(.title3)
                .foregroundColor(actionColor)
                .frame(width: 40, height: 40)
                .quantFlowCapsule(tinted: actionColor)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(trade.action) \(trade.ticker)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    SourceBadge(source: trade.source)
                    Spacer()
                    
                    Text(formatCurrency(trade.pnl))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(trade.pnl >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                }
                
                HStack {
                    Text("\(Int(trade.shares)) shares @ $\(String(format: "%.2f", trade.entryPrice))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text(formatDate(trade.entryAt))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
    
    private func formatCurrency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? "$0.00"
    }
    
    private func formatDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: dateString) else {
            return dateString
        }
        
        let relativeFormatter = RelativeDateTimeFormatter()
        relativeFormatter.unitsStyle = .abbreviated
        return relativeFormatter.localizedString(for: date, relativeTo: Date())
    }
}

#Preview {
    DashboardView()
        .environmentObject(TradingSession.shared)
}
