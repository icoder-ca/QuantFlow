//
//  ContentView.swift
//  QuantFlow
//
//  Created by Awab on 2026-05-21.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var session: TradingSession
    @State private var selectedTab = 0

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                Tab("Dashboard", systemImage: "rectangle.3.group.fill", value: 0) {
                    DashboardView()
                }

                Tab("Trades", systemImage: "dollarsign.bank.building", value: 1) {
                    TradesListView()
                }

                Tab("Research", systemImage: "rectangle.and.pencil.and.ellipsis", value: 2) {
                    ResearchView()
                }

                Tab("Performance", systemImage: "gauge.open.with.lines.needle.67percent.and.arrowtriangle", value: 3) {
                    PerformanceView()
                }

                Tab("Settings", systemImage: "gearshape.fill", value: 4) {
                    SettingsView()
                }
            }
            BackendConnectionBanner(
                isConnected: session.isBackendConnected,
                lastRefreshDate: session.lastRefreshDate
            )
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(QuantFlowTheme.gradientBlue)
        .task {
            await session.checkConnection()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(TradingSession.shared)
}
