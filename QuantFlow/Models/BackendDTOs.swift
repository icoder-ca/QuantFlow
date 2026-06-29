//
//  BackendDTOs.swift
//  QuantFlow
//
//  Data Transfer Objects matching backend API responses
//

import Foundation

enum JSONValue: Codable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .number(let value):
            try container.encode(value)
        case .bool(let value):
            try container.encode(value)
        case .object(let value):
            try container.encode(value)
        case .array(let value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }

    var stringValue: String {
        switch self {
        case .string(let value):
            return value
        case .number(let value):
            return String(format: "%.2f", value)
        case .bool(let value):
            return value ? "true" : "false"
        case .array(let value):
            return "[\(value.count) items]"
        case .object(let value):
            return "{\(value.count) fields}"
        case .null:
            return "null"
        }
    }
}

struct PortfolioSummary: Codable {
    let portfolioValue: Double
    let unrealizedPnl: Double
    let todaysPnl: Double
    let allTimePnl: Double
    let winRate: Double
    let totalTrades: Int
    let tradesWon: Int
    let tradesLost: Int
    let tradesStopped: Int
    let openPositions: Int
    let buyingPower: Double
    let cashBalance: Double
    let agentStatus: String
    let lastScanAt: String?
    let nextScanAt: String?
    let tradingMode: String
    let spyComparison: Double?
    let alpha: Double?
    let sharpeRatio: Double?
    let maxDrawdown: Double?
    let brokerConnected: Bool?
    let brokerName: String?
    
    var dailyChangePercent: Double {
        guard portfolioValue > 0 else { return 0 }
        return (todaysPnl / (portfolioValue - todaysPnl)) * 100
    }
    
    var unrealizedPnlPercent: Double {
        guard portfolioValue > 0 else { return 0 }
        return (unrealizedPnl / portfolioValue) * 100
    }
    
    var allTimePnlPercent: Double {
        guard portfolioValue > 0 else { return 0 }
        return (allTimePnl / portfolioValue) * 100
    }
}

struct Trade: Codable, Identifiable {
    let id: Int
    let ticker: String
    let companyName: String?
    let action: String
    let shares: Double
    let entryPrice: Double
    let exitPrice: Double?
    let currentPrice: Double?
    let stopLoss: Double?
    let takeProfit: Double?
    let confidence: Int
    let reasoning: String?
    let newsContext: String?
    let status: String
    let sector: String?
    let entryAt: String
    let exitAt: String?
    let realizedPnl: Double?
    let unrealizedPnl: Double?
    let source: String
    let modelMetadata: [String: JSONValue]?
    
    var isWin: Bool { status == "won" }
    var isLoss: Bool { status == "lost" }
    var isStopped: Bool { status == "stopped" }
    var isOpen: Bool { status == "open" }
    
    var pnl: Double {
        if isOpen {
            return unrealizedPnl ?? 0
        } else {
            return realizedPnl ?? 0
        }
    }
    
    var pnlPercent: Double {
        let price = exitPrice ?? currentPrice ?? entryPrice
        let diff = price - entryPrice
        return (diff / entryPrice) * 100
    }
    
    var statusColor: String {
        switch status {
        case "open": return AppConfig.Design.accentColor
        case "won": return AppConfig.Design.profitGreen
        case "lost": return AppConfig.Design.lossRed
        case "stopped": return "#FF9500"
        default: return "#8E8E93"
        }
    }
    
    var displayPrice: Double {
        currentPrice ?? exitPrice ?? entryPrice
    }

    var sourceLabel: String {
        switch source.lowercased() {
        case "auto":
            return "Auto"
        case "manual":
            return "Manual"
        case "broker_sync":
            return "Synced"
        default:
            return source.capitalized
        }
    }
}

struct WatchlistItem: Codable, Identifiable {
    let id: Int
    let ticker: String
    let companyName: String
    let currentPrice: Double
    let fairValue: Double?
    let signal: String
    let signalStrength: Int
    let reasoning: String?
    let sector: String
    let source: String?
    
    var signalColor: String {
        switch signal.lowercased() {
        case "buy": return AppConfig.Design.profitGreen
        case "sell": return AppConfig.Design.lossRed
        default: return "#8E8E93"
        }
    }
    
    var valuationDiff: Double? {
        guard let fairValue = fairValue else { return nil }
        return ((fairValue - currentPrice) / currentPrice) * 100
    }
}

struct PerformancePoint: Codable {
    let date: String
    let portfolioValue: Double
    let spyValue: Double
    
    var parsedDate: Date? {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: date)
    }
}

struct AgentResearch: Codable {
    let marketRegime: String
    let regimeReasoning: String?
    let lastAnalysis: String?
    let newsHeadlines: [NewsItem]
    let sectorSentiment: [String: String]
    
    var regimeColor: String {
        switch marketRegime.lowercased() {
        case "bull": return AppConfig.Design.profitGreen
        case "bear": return AppConfig.Design.lossRed
        default: return "#FF9500"
        }
    }
}

struct NewsItem: Codable, Identifiable {
    let id: Int?
    let headline: String
    let source: String
    let timestamp: String?
    let relevantTickers: [String]?
    
    var parsedDate: Date? {
        guard let timestamp = timestamp else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: timestamp)
    }
    
    var relativeTimeString: String {
        guard let date = parsedDate else { return "" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

struct ControlSettings: Codable {
    var tradingMode: String
    var maxPositionSize: Double
    var maxOpenPositions: Int
    var minConfidence: Int
    var stopLossPct: Double
    var takeProfitPct: Double
    var scanIntervalHours: Int
    var enabledSectors: [String]
    var agentPaused: Bool
    
    var isLiveMode: Bool {
        tradingMode.lowercased() == "live"
    }
}

// Response wrapper for API calls
struct APIResponse<T: Codable>: Codable {
    let success: Bool
    let data: T?
    let error: String?
}

// Health check response
struct HealthStatus: Codable {
    let status: String
    let timestamp: String
    let version: String?
}

struct BrokerStatus: Codable {
    let name: String
    let connected: Bool
    let mode: String
    let accountId: String?
    let lastSyncAt: String?
}

struct AlertRecommendation: Codable, Identifiable {
    let id: Int
    let ticker: String
    let action: String
    let confidence: Int
    let reasoning: String
    let price: Double?
    let urgency: String
    let status: String
    let channel: String
    let createdAt: String
}

struct ValidationGate: Codable {
    let generatedAt: String
    let windowDays: Int
    let paperAlphaPositive: Bool
    let maxDrawdownOk: Bool
    let winRateStable: Bool
    let enoughTrades: Bool
    let eligibleForLive: Bool
    let details: [String: JSONValue]?
}

struct WeeklyReport: Codable {
    let generatedAt: String
    let periodDays: Int
    let portfolioReturnPct: Double
    let spyReturnPct: Double
    let alphaPct: Double
    let maxDrawdownPct: Double
    let notes: String
}
