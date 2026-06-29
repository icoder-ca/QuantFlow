//
//  BackendService.swift
//  QuantFlow
//
//  Singleton service for all backend API communication
//

import Foundation

enum APIError: Error, LocalizedError {
    case invalidURL
    case networkError(Error)
    case invalidResponse
    case decodingError(Error)
    case serverError(String)
    case unauthorized
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse:
            return "Invalid server response"
        case .decodingError(let error):
            return "Data parsing error: \(error.localizedDescription)"
        case .serverError(let message):
            return "Server error: \(message)"
        case .unauthorized:
            return "Unauthorized - check API secret"
        }
    }
}

class BackendService {
    static let shared = BackendService()
    
    private var baseURL: String
    private var apiSecret: String
    
    private init() {
        self.baseURL = AppConfig.baseURL
        self.apiSecret = SecureStore.load(account: "apiSecret") ?? AppConfig.apiSecret
    }
    
    func updateConfiguration(baseURL: String, apiSecret: String) {
        self.baseURL = baseURL
        self.apiSecret = apiSecret
        _ = SecureStore.save(apiSecret, for: "apiSecret")
        _ = SecureStore.save(baseURL, for: "baseURL")
    }
    
    // MARK: - Generic Request Method
    
    private func request<T: Codable>(
        endpoint: String,
        method: String = "GET",
        body: Data? = nil
    ) async throws -> T {
        guard let url = URL(string: baseURL + endpoint) else {
            throw APIError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(apiSecret, forHTTPHeaderField: "X-API-Secret")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if let body = body {
            request.httpBody = body
        }
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard httpResponse.statusCode != 401 else {
            throw APIError.unauthorized
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorResponse = try? JSONDecoder().decode(APIResponse<String>.self, from: data) {
                throw APIError.serverError(errorResponse.error ?? "Unknown error")
            }
            throw APIError.serverError("HTTP \(httpResponse.statusCode)")
        }
        
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        do {
            let wrapped = try decoder.decode(APIResponse<T>.self, from: data)
            if let error = wrapped.error {
                throw APIError.serverError(error)
            }
            guard let decoded = wrapped.data else {
                throw APIError.invalidResponse
            }
            return decoded
        } catch {
            throw APIError.decodingError(error)
        }
    }
    
    // MARK: - API Endpoints
    
    func checkHealth() async throws -> HealthStatus {
        return try await request(endpoint: AppConfig.Endpoints.health)
    }
    
    func fetchSummary() async throws -> PortfolioSummary {
        return try await request(endpoint: AppConfig.Endpoints.summary)
    }
    
    func fetchTrades(status: String? = nil, limit: Int = 200) async throws -> [Trade] {
        var endpoint = "\(AppConfig.Endpoints.trades)?limit=\(limit)"
        if let status = status {
            endpoint += "&status=\(status)"
        }
        return try await request(endpoint: endpoint)
    }
    
    func fetchPositions() async throws -> [Trade] {
        return try await request(endpoint: AppConfig.Endpoints.positions)
    }
    
    func fetchResearch() async throws -> AgentResearch {
        return try await request(endpoint: AppConfig.Endpoints.research)
    }
    
    func fetchWatchlist() async throws -> [WatchlistItem] {
        return try await request(endpoint: AppConfig.Endpoints.watchlist)
    }
    
    func fetchPerformance(period: String) async throws -> [PerformancePoint] {
        let endpoint = "\(AppConfig.Endpoints.performance)?period=\(period)"
        return try await request(endpoint: endpoint)
    }
    
    func updateControl(settings: ControlSettings) async throws -> ControlSettings {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let body = try encoder.encode(settings)
        
        return try await request(
            endpoint: AppConfig.Endpoints.control,
            method: "PATCH",
            body: body
        )
    }

    func fetchControl() async throws -> ControlSettings {
        return try await request(endpoint: AppConfig.Endpoints.control)
    }
    
    func resetPaperTrading() async throws {
        let _: [String: String] = try await request(
            endpoint: AppConfig.Endpoints.reset,
            method: "POST"
        )
    }

    func fetchBrokerStatus() async throws -> BrokerStatus {
        return try await request(endpoint: AppConfig.Endpoints.brokerStatus)
    }

    func fetchAlerts(limit: Int = 100) async throws -> [AlertRecommendation] {
        return try await request(endpoint: "\(AppConfig.Endpoints.alerts)?limit=\(limit)")
    }

    func addWatchlistItem(ticker: String, sector: String) async throws -> WatchlistItem {
        let payload: [String: String] = ["ticker": ticker, "sector": sector]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await request(endpoint: AppConfig.Endpoints.watchlist, method: "POST", body: body)
    }

    func removeWatchlistItem(ticker: String) async throws {
        let _: [String: Bool] = try await request(endpoint: "\(AppConfig.Endpoints.watchlist)/\(ticker)", method: "DELETE")
    }

    func fetchValidationGate() async throws -> ValidationGate {
        return try await request(endpoint: AppConfig.Endpoints.validationReport)
    }

    func fetchWeeklyReport() async throws -> WeeklyReport {
        return try await request(endpoint: AppConfig.Endpoints.weeklyReport)
    }

    func syncBrokerPositions() async throws {
        let _: [String: JSONValue] = try await request(
            endpoint: AppConfig.Endpoints.brokerSync,
            method: "POST"
        )
    }

    func isBackendReachable() async -> Bool {
        do {
            _ = try await checkHealth()
            return true
        } catch {
            return false
        }
    }

    func loadStoredBaseURL() -> String {
        SecureStore.load(account: "baseURL") ?? AppConfig.baseURL
    }

    func loadStoredAPISecret() -> String {
        SecureStore.load(account: "apiSecret") ?? AppConfig.apiSecret
    }
}
