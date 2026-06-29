//
//  TradingSession.swift
//  QuantFlow
//
//  Central observable data layer for the trading app
//

import Foundation
import SwiftUI

@MainActor
class TradingSession: ObservableObject {
    static let shared = TradingSession()
    
    // MARK: - Published Properties
    
    @Published var summary: PortfolioSummary?
    @Published var allTrades: [Trade] = []
    @Published var openPositions: [Trade] = []
    @Published var research: AgentResearch?
    @Published var watchlist: [WatchlistItem] = []
    @Published var performanceData: [PerformancePoint] = []
    @Published var settings: ControlSettings?
    @Published var brokerStatus: BrokerStatus?
    @Published var alerts: [AlertRecommendation] = []
    @Published var validationGate: ValidationGate?
    @Published var weeklyReport: WeeklyReport?
    @Published var isBackendConnected = true
    
    @Published var isLoading = false
    @Published var lastError: String?
    @Published var lastRefreshDate: Date?
    
    // MARK: - Auto-refresh Timer
    
    private var refreshTimer: Timer?
    
    private init() {
        startAutoRefresh()
    }
    
    // MARK: - Auto-refresh Management
    
    func startAutoRefresh() {
        stopAutoRefresh()
        refreshTimer = Timer.scheduledTimer(
            withTimeInterval: AppConfig.autoRefreshInterval,
            repeats: true
        ) { [weak self] _ in
            Task {
                await self?.refreshDashboardData()
            }
        }
    }
    
    func stopAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }
    
    // MARK: - Data Fetching Methods
    
    func refreshAll() async {
        isLoading = true
        lastError = nil
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.fetchSummary() }
            group.addTask { await self.fetchTrades() }
            group.addTask { await self.fetchPositions() }
            group.addTask { await self.fetchResearch() }
            group.addTask { await self.fetchWatchlist() }
            group.addTask { await self.fetchPerformance(period: "ALL") }
            group.addTask { await self.fetchBrokerStatus() }
            group.addTask { await self.fetchAlerts() }
            group.addTask { await self.fetchValidationGate() }
            group.addTask { await self.fetchControl() }
            group.addTask { await self.fetchWeeklyReport() }
            group.addTask { await self.checkConnection() }
        }
        
        isLoading = false
        lastRefreshDate = Date()
    }
    
    func refreshDashboardData() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.fetchSummary() }
            group.addTask { await self.fetchTrades() }
            group.addTask { await self.fetchPositions() }
            group.addTask { await self.fetchPerformance(period: "1M") }
            group.addTask { await self.fetchBrokerStatus() }
            group.addTask { await self.fetchAlerts() }
            group.addTask { await self.fetchValidationGate() }
            group.addTask { await self.checkConnection() }
        }
        lastRefreshDate = Date()
    }
    
    func fetchSummary() async {
        do {
            summary = try await BackendService.shared.fetchSummary()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching summary: \(error)")
        }
    }
    
    func fetchTrades(status: String? = nil) async {
        do {
            allTrades = try await BackendService.shared.fetchTrades(status: status)
        } catch {
            lastError = error.localizedDescription
            print("Error fetching trades: \(error)")
        }
    }
    
    func fetchPositions() async {
        do {
            openPositions = try await BackendService.shared.fetchPositions()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching positions: \(error)")
        }
    }
    
    func fetchResearch() async {
        do {
            research = try await BackendService.shared.fetchResearch()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching research: \(error)")
        }
    }
    
    func fetchWatchlist() async {
        do {
            watchlist = try await BackendService.shared.fetchWatchlist()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching watchlist: \(error)")
        }
    }
    
    func fetchPerformance(period: String) async {
        do {
            performanceData = try await BackendService.shared.fetchPerformance(period: period)
        } catch {
            lastError = error.localizedDescription
            print("Error fetching performance: \(error)")
        }
    }

    func fetchBrokerStatus() async {
        do {
            brokerStatus = try await BackendService.shared.fetchBrokerStatus()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching broker status: \(error)")
        }
    }

    func fetchAlerts() async {
        do {
            alerts = try await BackendService.shared.fetchAlerts()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching alerts: \(error)")
        }
    }

    func fetchValidationGate() async {
        do {
            validationGate = try await BackendService.shared.fetchValidationGate()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching validation gate: \(error)")
        }
    }

    func fetchControl() async {
        do {
            settings = try await BackendService.shared.fetchControl()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching control settings: \(error)")
        }
    }

    func fetchWeeklyReport() async {
        do {
            weeklyReport = try await BackendService.shared.fetchWeeklyReport()
        } catch {
            lastError = error.localizedDescription
            print("Error fetching weekly report: \(error)")
        }
    }

    func syncBrokerPositions() async {
        do {
            try await BackendService.shared.syncBrokerPositions()
            await fetchPositions()
            await fetchBrokerStatus()
        } catch {
            lastError = error.localizedDescription
            print("Error syncing broker positions: \(error)")
        }
    }

    func checkConnection() async {
        isBackendConnected = await BackendService.shared.isBackendReachable()
    }

    func addWatchlistItem(ticker: String, sector: String = "Unknown") async {
        do {
            _ = try await BackendService.shared.addWatchlistItem(ticker: ticker, sector: sector)
            await fetchWatchlist()
        } catch {
            lastError = error.localizedDescription
            print("Error adding watchlist item: \(error)")
        }
    }

    func removeWatchlistItem(ticker: String) async {
        do {
            try await BackendService.shared.removeWatchlistItem(ticker: ticker)
            await fetchWatchlist()
        } catch {
            lastError = error.localizedDescription
            print("Error removing watchlist item: \(error)")
        }
    }
    
    func updateSettings(_ settings: ControlSettings) async {
        do {
            self.settings = try await BackendService.shared.updateControl(settings: settings)
        } catch {
            lastError = error.localizedDescription
            print("Error updating settings: \(error)")
        }
    }
    
    func resetPaperTrading() async {
        do {
            try await BackendService.shared.resetPaperTrading()
            await refreshAll()
        } catch {
            lastError = error.localizedDescription
            print("Error resetting paper trading: \(error)")
        }
    }
    
    // MARK: - Computed Properties
    
    var recentActivity: [Trade] {
        Array(allTrades.prefix(5))
    }

    var autoTrades: [Trade] {
        allTrades.filter { $0.source.lowercased() == "auto" || $0.source.lowercased() == "broker_sync" }
    }

    var autoPositions: [Trade] {
        openPositions.filter { $0.source.lowercased() == "auto" || $0.source.lowercased() == "broker_sync" }
    }

    var manualWatchlist: [WatchlistItem] {
        watchlist.filter { ($0.source ?? "manual").lowercased() == "manual" }
    }

    var recentAlerts: [AlertRecommendation] {
        Array(alerts.prefix(8))
    }

    var recentAutoActivity: [Trade] {
        Array(autoTrades.prefix(5))
    }
    
    var wonTrades: [Trade] {
        allTrades.filter { $0.isWin }
    }
    
    var lostTrades: [Trade] {
        allTrades.filter { $0.isLoss }
    }
    
    var stoppedTrades: [Trade] {
        allTrades.filter { $0.isStopped }
    }
}
