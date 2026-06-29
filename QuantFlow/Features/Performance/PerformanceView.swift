//
//  PerformanceView.swift
//  QuantFlow
//
//  View for displaying performance metrics and analytics
//

import SwiftUI
import Charts

struct PerformanceView: View {
    @EnvironmentObject var session: TradingSession
    @State private var selectedPeriod: TimePeriod = .all
    
    enum TimePeriod: String, CaseIterable {
        case week = "1W"
        case month = "1M"
        case threeMonths = "3M"
        case all = "ALL"
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppConfig.Design.sectionSpacing) {
                    if let gate = session.validationGate {
                        ValidationProgressCard(gate: gate)
                    }

                    if let report = session.weeklyReport {
                        weeklyReportSection(report: report)
                    }

                    // Period Selector
                    periodSelector()
                    
                    // Performance Chart
                    performanceChartSection()
                    
                    // Key Metrics
                    if let summary = session.summary {
                        keyMetricsSection(summary: summary)
                    }
                    
                    // Trade Statistics
                    tradeStatisticsSection()
                    
                    // Monthly Calendar Heatmap
                    monthlyCalendarSection()
                    
                    // Sector Performance
                    sectorPerformanceSection()
                }
                .padding()
            }
            .quantFlowBackdrop()
            .navigationTitle("Performance")
            .navigationBarTitleDisplayMode(.large)
            .quantFlowNavigationChrome()
            .refreshable {
                await refreshData()
            }
            .task {
                await refreshData()
            }
        }
    }
    
    // MARK: - Period Selector
    
    @ViewBuilder
    private func periodSelector() -> some View {
        Picker("Period", selection: $selectedPeriod) {
            ForEach(TimePeriod.allCases, id: \.self) { period in
                Text(period.rawValue).tag(period)
            }
        }
        .quantFlowSegmentedControl()
        .onChange(of: selectedPeriod) { _, newValue in
            Task {
                await session.fetchPerformance(period: newValue.rawValue)
            }
        }
    }
    
    // MARK: - Performance Chart Section
    
    @ViewBuilder
    private func performanceChartSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Portfolio vs S&P 500", systemImage: "chart.line.uptrend.xyaxis")
                .font(.headline)
            
            if session.performanceData.isEmpty {
                emptyChartPlaceholder()
            } else {
                performanceChart()
            }
        }
    }
    
    @ViewBuilder
    private func performanceChart() -> some View {
        Chart {
            ForEach(session.performanceData, id: \.date) { point in
                if let date = point.parsedDate {
                    LineMark(
                        x: .value("Date", date),
                        y: .value("Portfolio", point.portfolioValue)
                    )
                    .foregroundStyle(Color(hex: AppConfig.Design.accentColor))
                    .interpolationMethod(.catmullRom)
                    
                    LineMark(
                        x: .value("Date", date),
                        y: .value("SPY", point.spyValue)
                    )
                    .foregroundStyle(Color.gray)
                    .interpolationMethod(.catmullRom)
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading)
        }
        .chartLegend(position: .bottom) {
            HStack(spacing: 20) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: AppConfig.Design.accentColor))
                        .frame(width: 8, height: 8)
                    Text("Portfolio")
                        .font(.caption)
                }
                
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.gray)
                        .frame(width: 8, height: 8)
                    Text("S&P 500")
                        .font(.caption)
                }
            }
        }
        .frame(height: 250)
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
    
    @ViewBuilder
    private func emptyChartPlaceholder() -> some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text("No performance data yet")
                .foregroundColor(.secondary)
        }
        .frame(height: 250)
        .frame(maxWidth: .infinity)
        .quantFlowCard(cornerRadius: 12)
    }
    
    // MARK: - Key Metrics Section
    
    @ViewBuilder
    private func keyMetricsSection(summary: PortfolioSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Key Metrics")
                .font(.headline)
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                if let alpha = summary.alpha {
                    StatCard(
                        title: "Alpha",
                        value: "\(formatPercent(alpha))",
                        subtitle: "vs SPY",
                        color: alpha >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed),
                        icon: "chart.line.uptrend.xyaxis"
                    )
                }
                
                if let sharpe = summary.sharpeRatio {
                    StatCard(
                        title: "Sharpe Ratio",
                        value: String(format: "%.2f", sharpe),
                        color: sharpe > 1 ? Color(hex: AppConfig.Design.profitGreen) : .secondary,
                        icon: "chart.bar"
                    )
                }
                
                if let maxDrawdown = summary.maxDrawdown {
                    StatCard(
                        title: "Max Drawdown",
                        value: "\(formatPercent(maxDrawdown))",
                        color: Color(hex: AppConfig.Design.lossRed),
                        icon: "arrow.down.right"
                    )
                }
                
                StatCard(
                    title: "Win Rate",
                    value: "\(String(format: "%.1f", summary.winRate))%",
                    subtitle: "\(summary.tradesWon) / \(summary.totalTrades)",
                    color: Color(hex: AppConfig.Design.accentColor),
                    icon: "target"
                )
            }
        }
    }

    @ViewBuilder
    private func weeklyReportSection(report: WeeklyReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Weekly Report", systemImage: "calendar.badge.clock")
                .quantFlowSectionHeader()

            VStack(spacing: 10) {
                StatRow(
                    label: "Portfolio Return",
                    value: formatPercent(report.portfolioReturnPct),
                    color: report.portfolioReturnPct >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed)
                )
                StatRow(
                    label: "SPY Return",
                    value: formatPercent(report.spyReturnPct),
                    color: .secondary
                )
                StatRow(
                    label: "Alpha",
                    value: formatPercent(report.alphaPct),
                    color: report.alphaPct >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed)
                )
                StatRow(
                    label: "Max Drawdown",
                    value: formatPercent(report.maxDrawdownPct),
                    color: Color(hex: AppConfig.Design.lossRed)
                )
                Text(report.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
            .padding()
            .quantFlowCard(cornerRadius: 12)
        }
    }
    
    // MARK: - Trade Statistics Section
    
    @ViewBuilder
    private func tradeStatisticsSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Trade Statistics")
                .font(.headline)
            
            if session.allTrades.isEmpty {
                emptyCard(message: "No trades yet")
            } else {
                VStack(spacing: 12) {
                    let bestTrade = session.allTrades.max(by: { $0.pnl < $1.pnl })
                    let worstTrade = session.allTrades.min(by: { $0.pnl < $1.pnl })
                    
                    if let bestTrade = bestTrade {
                        StatRow(
                            label: "Best Trade",
                            value: "\(bestTrade.ticker) • \(formatCurrency(bestTrade.pnl))",
                            color: Color(hex: AppConfig.Design.profitGreen)
                        )
                    }
                    
                    if let worstTrade = worstTrade {
                        StatRow(
                            label: "Worst Trade",
                            value: "\(worstTrade.ticker) • \(formatCurrency(worstTrade.pnl))",
                            color: Color(hex: AppConfig.Design.lossRed)
                        )
                    }
                    
                    Divider()
                    
                    let avgHoldTime = calculateAverageHoldTime()
                    if avgHoldTime > 0 {
                        StatRow(
                            label: "Avg Hold Time",
                            value: "\(avgHoldTime) days",
                            color: .secondary
                        )
                    }
                    
                    let tradesPerWeek = calculateTradesPerWeek()
                    if tradesPerWeek > 0 {
                        StatRow(
                            label: "Trades Per Week",
                            value: String(format: "%.1f", tradesPerWeek),
                            color: .secondary
                        )
                    }
                }
                .padding()
                .quantFlowCard(cornerRadius: 12)
            }
        }
    }
    
    // MARK: - Monthly Calendar Section
    
    @ViewBuilder
    private func monthlyCalendarSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Monthly Performance")
                .quantFlowSectionHeader()
            
            Text("Calendar heatmap coming soon")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding()
                .frame(maxWidth: .infinity)
                .quantFlowCard(cornerRadius: 12)
        }
    }
    
    // MARK: - Sector Performance Section
    
    @ViewBuilder
    private func sectorPerformanceSection() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Win Rate by Sector")
                .font(.headline)
            
            if session.allTrades.isEmpty {
                emptyCard(message: "No sector data yet")
            } else {
                let sectorStats = calculateSectorStats()
                
                if sectorStats.isEmpty {
                    emptyCard(message: "No sector data available")
                } else {
                    ForEach(sectorStats.sorted(by: { $0.winRate > $1.winRate }), id: \.sector) { stat in
                        SectorStatRow(stat: stat)
                    }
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
    
    private func refreshData() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await session.fetchSummary() }
            group.addTask { await session.fetchPerformance(period: selectedPeriod.rawValue) }
            group.addTask { await session.fetchTrades() }
            group.addTask { await session.fetchValidationGate() }
            group.addTask { await session.fetchWeeklyReport() }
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
    
    private func calculateAverageHoldTime() -> Int {
        let completedTrades = session.allTrades.filter { !$0.isOpen && $0.exitAt != nil }
        guard !completedTrades.isEmpty else { return 0 }
        
        let formatter = ISO8601DateFormatter()
        var totalDays = 0
        var count = 0
        
        for trade in completedTrades {
            guard let entryDate = formatter.date(from: trade.entryAt),
                  let exitDate = trade.exitAt.flatMap({ formatter.date(from: $0) }) else {
                continue
            }
            
            let days = Calendar.current.dateComponents([.day], from: entryDate, to: exitDate).day ?? 0
            totalDays += days
            count += 1
        }
        
        return count > 0 ? totalDays / count : 0
    }
    
    private func calculateTradesPerWeek() -> Double {
        guard !session.allTrades.isEmpty else { return 0 }
        
        let formatter = ISO8601DateFormatter()
        let dates = session.allTrades.compactMap { formatter.date(from: $0.entryAt) }
        guard !dates.isEmpty, let firstDate = dates.min(), let lastDate = dates.max() else {
            return 0
        }
        
        let weeks = Calendar.current.dateComponents([.weekOfYear], from: firstDate, to: lastDate).weekOfYear ?? 1
        let weeksCount = max(weeks, 1)
        
        return Double(session.allTrades.count) / Double(weeksCount)
    }
    
    private func calculateSectorStats() -> [SectorStat] {
        var sectorGroups: [String: [Trade]] = [:]
        
        for trade in session.allTrades where !trade.isOpen {
            guard let sector = trade.sector else { continue }
            sectorGroups[sector, default: []].append(trade)
        }
        
        return sectorGroups.map { sector, trades in
            let wins = trades.filter { $0.isWin }.count
            let total = trades.count
            let winRate = total > 0 ? (Double(wins) / Double(total)) * 100 : 0
            let totalPnl = trades.reduce(0) { $0 + $1.pnl }
            
            return SectorStat(
                sector: sector,
                winRate: winRate,
                totalTrades: total,
                totalPnl: totalPnl
            )
        }
    }
}

// MARK: - Supporting Types

struct SectorStat {
    let sector: String
    let winRate: Double
    let totalTrades: Int
    let totalPnl: Double
}

struct StatRow: View {
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
    }
}

struct SectorStatRow: View {
    let stat: SectorStat
    
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(stat.sector)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("\(stat.totalTrades) trades")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(String(format: "%.1f", stat.winRate))%")
                    .font(.headline)
                    .foregroundColor(stat.winRate >= 50 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                
                Text(formatCurrency(stat.totalPnl))
                    .font(.caption)
                    .foregroundColor(stat.totalPnl >= 0 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
            }
            
            ProgressView(value: stat.winRate, total: 100)
                .progressViewStyle(.linear)
                .tint(stat.winRate >= 50 ? Color(hex: AppConfig.Design.profitGreen) : Color(hex: AppConfig.Design.lossRed))
                .frame(width: 80)
        }
        .padding()
        .quantFlowCard(cornerRadius: 12)
    }
    
    private func formatCurrency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "$0"
    }
}

#Preview {
    PerformanceView()
        .environmentObject(TradingSession.shared)
}
