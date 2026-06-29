//
//  AppConfig.swift
//  QuantFlow
//
//  Configuration constants for the QuantFlow app
//

import Foundation

struct AppConfig {
    // Backend Configuration
    static let baseURL = "http://localhost:8000"
    static let apiSecret = "your-secret-key-here"
    
    // Auto-refresh interval (seconds)
    static let autoRefreshInterval: TimeInterval = 30
    
    // App Info
    static let appName = "QuantFlow"
    static let appVersion = "1.0.0"
    
    // API Endpoints
    struct Endpoints {
        static let health = "/health"
        static let summary = "/summary"
        static let trades = "/trades"
        static let positions = "/positions"
        static let research = "/research"
        static let watchlist = "/watchlist"
        static let performance = "/performance"
        static let control = "/control"
        static let reset = "/admin/reset"
        static let brokerStatus = "/broker/status"
        static let alerts = "/alerts"
        static let weeklyReport = "/reports/weekly"
        static let validationReport = "/reports/validation"
        static let brokerSync = "/internal/sync/broker"
    }
    
    // Design Constants
    struct Design {
        static let accentColor = "#4A85D4"
        static let profitGreen = "#34C759"
        static let lossRed = "#FF3B30"
        static let cardCornerRadius: CGFloat = 20
        static let cardPadding: CGFloat = 16
        static let sectionSpacing: CGFloat = 20
    }
}
