//
//  QuantFlowApp.swift
//  QuantFlow
//
//  Created by Awab on 2026-05-21.
//

import SwiftUI

@main
struct QuantFlowApp: App {
    @StateObject private var session = TradingSession.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
        }
    }
}
