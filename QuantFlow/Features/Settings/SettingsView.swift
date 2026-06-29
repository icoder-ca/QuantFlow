//
//  SettingsView.swift
//  QuantFlow
//
//  Settings and control panel for the trading agent
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var session: TradingSession
    @State private var settings = ControlSettings(
        tradingMode: "paper",
        maxPositionSize: 10000,
        maxOpenPositions: 5,
        minConfidence: 70,
        stopLossPct: 10,
        takeProfitPct: 20,
        scanIntervalHours: 4,
        enabledSectors: [],
        agentPaused: false
    )
    
    @State private var baseURL = BackendService.shared.loadStoredBaseURL()
    @State private var apiSecret = BackendService.shared.loadStoredAPISecret()
    
    @State private var showingLiveModeAlert = false
    @State private var showingResetAlert = false
    @State private var showingClearHistoryAlert = false
    @State private var isSaving = false
    @State private var testingConnection = false
    @State private var syncingBroker = false
    
    let allSectors = [
        "Technology", "Healthcare", "Finance", "Energy",
        "Consumer", "Industrial", "Communications", "Utilities",
        "Materials", "Real Estate"
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                // Controls Section
                controlsSection()
                
                // Agent Status Section
                agentStatusSection()

                paperReadinessSection()

                opsSection()
                
                // Account Section
                accountSection()
                
                // Danger Zone Section
                dangerZoneSection()
            }
            .scrollContentBackground(.hidden)
            .quantFlowBackdrop()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .quantFlowNavigationChrome()
            .listRowBackground(QuantFlowListRowBackground())
            .task {
                await session.fetchControl()
                await loadSettings()
                await session.fetchBrokerStatus()
                await session.fetchValidationGate()
                await session.checkConnection()
            }
            .alert("Enable Live Trading?", isPresented: $showingLiveModeAlert) {
                Button("Cancel", role: .cancel) {
                    settings.tradingMode = "paper"
                }
                Button("Enable", role: .destructive) {
                    settings.tradingMode = "live"
                    Task {
                        await saveSettings()
                    }
                }
            } message: {
                Text("Live trading places real-money orders. You should run paper trading for a few weeks first. Current readiness: \(session.validationGate?.eligibleForLive == true ? "Eligible" : "Still in paper validation").")
            }
            .alert("Reset Paper Trading?", isPresented: $showingResetAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Reset", role: .destructive) {
                    Task {
                        await session.resetPaperTrading()
                    }
                }
            } message: {
                Text("This will reset your paper trading account and clear all positions and history. This action cannot be undone.")
            }
            .alert("Clear Trade History?", isPresented: $showingClearHistoryAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Clear", role: .destructive) {
                    // Implement clear history
                }
            } message: {
                Text("This will clear all trade history from the database. This action cannot be undone.")
            }
        }
    }
    
    // MARK: - Controls Section
    
    @ViewBuilder
    private func controlsSection() -> some View {
        Section {
            // Trading Mode
            Toggle(isOn: Binding(
                get: { settings.tradingMode.lowercased() == "live" },
                set: { newValue in
                    if newValue {
                        showingLiveModeAlert = true
                    } else {
                        settings.tradingMode = "paper"
                        Task { await saveSettings() }
                    }
                }
            )) {
                HStack {
                    Image(systemName: settings.isLiveMode ? "exclamationmark.triangle.fill" : "testtube.2")
                        .foregroundColor(settings.isLiveMode ? .red : .blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Live Trading")
                            .font(.subheadline)
                        Text(settings.isLiveMode ? "REAL MONEY" : "Paper trading")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .tint(.red)
            
            // Max Position Size
            Stepper(value: $settings.maxPositionSize, in: 1000...100000, step: 1000) {
                HStack {
                    Text("Max Position Size")
                    Spacer()
                    Text(formatCurrency(settings.maxPositionSize))
                        .foregroundColor(.secondary)
                }
            }
            .onChange(of: settings.maxPositionSize) { _, _ in
                Task { await saveSettings() }
            }
            
            // Max Open Positions
            Stepper(value: $settings.maxOpenPositions, in: 1...20) {
                HStack {
                    Text("Max Open Positions")
                    Spacer()
                    Text("\(settings.maxOpenPositions)")
                        .foregroundColor(.secondary)
                }
            }
            .onChange(of: settings.maxOpenPositions) { _, _ in
                Task { await saveSettings() }
            }
            
            // Min Confidence
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Min Confidence")
                    Spacer()
                    Text("\(settings.minConfidence)%")
                        .foregroundColor(.secondary)
                }
                Slider(value: Binding(
                    get: { Double(settings.minConfidence) },
                    set: { settings.minConfidence = Int($0) }
                ), in: 50...95, step: 5)
                .tint(.blue)
            }
            .onChange(of: settings.minConfidence) { _, _ in
                Task { await saveSettings() }
            }
            
            // Stop Loss %
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Stop Loss")
                    Spacer()
                    Text("\(String(format: "%.0f", settings.stopLossPct))%")
                        .foregroundColor(Color(hex: AppConfig.Design.lossRed))
                }
                Slider(value: $settings.stopLossPct, in: 5...25, step: 1)
                    .tint(.red)
            }
            .onChange(of: settings.stopLossPct) { _, _ in
                Task { await saveSettings() }
            }
            
            // Take Profit %
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Take Profit")
                    Spacer()
                    Text("\(String(format: "%.0f", settings.takeProfitPct))%")
                        .foregroundColor(Color(hex: AppConfig.Design.profitGreen))
                }
                Slider(value: $settings.takeProfitPct, in: 10...50, step: 5)
                    .tint(.green)
            }
            .onChange(of: settings.takeProfitPct) { _, _ in
                Task { await saveSettings() }
            }
            
            // Scan Interval
            Stepper(value: $settings.scanIntervalHours, in: 1...24) {
                HStack {
                    Text("Scan Interval")
                    Spacer()
                    Text("\(settings.scanIntervalHours)h")
                        .foregroundColor(.secondary)
                }
            }
            .onChange(of: settings.scanIntervalHours) { _, _ in
                Task { await saveSettings() }
            }
            
            // Enabled Sectors
            NavigationLink {
                sectorSelectionView()
            } label: {
                HStack {
                    Text("Enabled Sectors")
                    Spacer()
                    Text("\(settings.enabledSectors.count) selected")
                        .foregroundColor(.secondary)
                }
            }
            
        } header: {
            Text("Controls")
        }
    }
    
    // MARK: - Agent Status Section
    
    @ViewBuilder
    private func agentStatusSection() -> some View {
        Section {
            if let summary = session.summary {
                // Agent Status
                HStack {
                    Circle()
                        .fill(summary.agentStatus.lowercased() == "running" ? Color.green : Color.red)
                        .frame(width: 12, height: 12)
                    Text("Agent Status")
                    Spacer()
                    Text(summary.agentStatus.capitalized)
                        .foregroundColor(.secondary)
                }
                
                // Last Scan
                if let lastScan = summary.lastScanAt {
                    HStack {
                        Text("Last Scan")
                        Spacer()
                        Text(formatDate(lastScan))
                            .foregroundColor(.secondary)
                    }
                }
                
                // Next Scan
                if let nextScan = summary.nextScanAt {
                    HStack {
                        Text("Next Scan")
                        Spacer()
                        Text(formatDate(nextScan))
                            .foregroundColor(.secondary)
                    }
                }

                if let gate = session.validationGate {
                    HStack {
                        Text("Live Gate")
                        Spacer()
                        Text(gate.eligibleForLive ? "Eligible" : "Paper Only")
                            .foregroundColor(gate.eligibleForLive ? .green : .orange)
                    }
                }
                
                // Current Model
                HStack {
                    Text("Model")
                    Spacer()
                    Text("Claude Opus")
                        .foregroundColor(.secondary)
                }
                
                // Pause/Resume Button
                Button {
                    settings.agentPaused.toggle()
                    Task { await saveSettings() }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: settings.agentPaused ? "play.fill" : "pause.fill")
                        Text(settings.agentPaused ? "Resume Agent" : "Pause Agent")
                        Spacer()
                    }
                }
                .quantFlowGlassProminentButton(tint: settings.agentPaused ? .green : .orange)
            }
        } header: {
            Text("Agent Status")
        }
    }

    @ViewBuilder
    private func paperReadinessSection() -> some View {
        Section {
            if let gate = session.validationGate {
                ValidationProgressCard(gate: gate)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
            } else {
                Text("Validation data unavailable")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Paper Readiness")
        } footer: {
            Text("Live mode is your choice, but paper metrics should stabilize before enabling real money.")
        }
    }

    @ViewBuilder
    private func opsSection() -> some View {
        Section {
            Button {
                Task {
                    testingConnection = true
                    await session.checkConnection()
                    testingConnection = false
                }
            } label: {
                HStack {
                    Label("Test Connection", systemImage: "wave.3.right.circle")
                    Spacer()
                    if testingConnection {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text(session.isBackendConnected ? "Connected" : "Offline")
                            .foregroundStyle(session.isBackendConnected ? .green : .orange)
                    }
                }
            }

            Button {
                Task {
                    syncingBroker = true
                    await session.syncBrokerPositions()
                    syncingBroker = false
                }
            } label: {
                HStack {
                    Label("Sync Broker Positions", systemImage: "arrow.triangle.2.circlepath")
                    Spacer()
                    if syncingBroker {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
            }
        } header: {
            Text("Operations")
        }
    }
    
    // MARK: - Account Section
    
    @ViewBuilder
    private func accountSection() -> some View {
        Section {
            // Broker Connection
            HStack {
                Image(systemName: "link")
                    .foregroundColor(session.brokerStatus?.connected == true ? .green : .orange)
                Text(session.brokerStatus?.name ?? "Interactive Brokers")
                Spacer()
                Text(session.brokerStatus?.connected == true ? "Connected" : "Disconnected")
                    .foregroundColor(session.brokerStatus?.connected == true ? .green : .orange)
            }

            if let brokerStatus = session.brokerStatus {
                HStack {
                    Text("Broker Mode")
                    Spacer()
                    Text(brokerStatus.mode.uppercased())
                        .foregroundColor(.secondary)
                }
            }

            if let summary = session.summary {
                HStack {
                    Text("Buying Power")
                    Spacer()
                    Text(formatCurrency(summary.buyingPower))
                        .foregroundColor(.secondary)
                }
            }
            
            // Backend URL
            HStack {
                Text("Backend URL")
                Spacer()
                TextField("URL", text: $baseURL)
                    .multilineTextAlignment(.trailing)
                    .foregroundColor(.secondary)
            }
            .onChange(of: baseURL) { _, newValue in
                BackendService.shared.updateConfiguration(baseURL: newValue, apiSecret: apiSecret)
            }
            
            // API Secret
            HStack {
                Text("API Secret")
                Spacer()
                SecureField("Secret", text: $apiSecret)
                    .multilineTextAlignment(.trailing)
                    .foregroundColor(.secondary)
            }
            .onChange(of: apiSecret) { _, newValue in
                BackendService.shared.updateConfiguration(baseURL: baseURL, apiSecret: newValue)
            }
            
        } header: {
            Text("Account")
        }
    }
    
    // MARK: - Danger Zone Section
    
    @ViewBuilder
    private func dangerZoneSection() -> some View {
        Section {
            Button(role: .destructive) {
                showingResetAlert = true
            } label: {
                HStack {
                    Image(systemName: "arrow.counterclockwise")
                    Text("Reset Paper Trading")
                }
            }
            
            Button(role: .destructive) {
                showingClearHistoryAlert = true
            } label: {
                HStack {
                    Image(systemName: "trash")
                    Text("Clear Trade History")
                }
            }
        } header: {
            Text("Danger Zone")
        } footer: {
            Text("These actions cannot be undone. Use with caution.")
        }
    }
    
    // MARK: - Sector Selection View
    
    @ViewBuilder
    private func sectorSelectionView() -> some View {
        List {
            ForEach(allSectors, id: \.self) { sector in
                Button {
                    if settings.enabledSectors.contains(sector) {
                        settings.enabledSectors.removeAll { $0 == sector }
                    } else {
                        settings.enabledSectors.append(sector)
                    }
                    Task { await saveSettings() }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    HStack {
                        Text(sector)
                            .foregroundColor(.primary)
                        Spacer()
                        if settings.enabledSectors.contains(sector) {
                            Image(systemName: "checkmark")
                                .foregroundColor(.blue)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .quantFlowBackdrop()
        .navigationTitle("Select Sectors")
        .navigationBarTitleDisplayMode(.inline)
        .quantFlowNavigationChrome()
        .listRowBackground(QuantFlowListRowBackground())
    }
    
    // MARK: - Helper Functions
    
    private func loadSettings() async {
        if session.settings == nil {
            await session.fetchControl()
        }
        if let loadedSettings = session.settings {
            settings = loadedSettings
        }
    }
    
    private func saveSettings() async {
        isSaving = true
        await session.updateSettings(settings)
        isSaving = false
    }
    
    private func formatCurrency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "$0"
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
    SettingsView()
        .environmentObject(TradingSession.shared)
}
