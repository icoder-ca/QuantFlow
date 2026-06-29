//
//  WatchlistManagerSheet.swift
//  QuantFlow
//
//  Shared sheet for managing manual research watchlist.
//

import SwiftUI

struct WatchlistManagerSheet: View {
    @EnvironmentObject var session: TradingSession
    @Environment(\.dismiss) private var dismiss

    @State private var manualTicker = ""
    @State private var manualSector = "Technology"

    private let allSectors = [
        "Technology", "Healthcare", "Finance", "Energy",
        "Consumer", "Industrial", "Communications", "Utilities",
        "Materials", "Real Estate"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Add Ticker") {
                    TextField("Ticker (e.g. NVDA)", text: $manualTicker)
                        .textInputAutocapitalization(.characters)
                    Picker("Sector", selection: $manualSector) {
                        ForEach(allSectors, id: \.self) { sector in
                            Text(sector).tag(sector)
                        }
                    }
                    Button("Add to Watchlist") {
                        let normalized = manualTicker.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        guard !normalized.isEmpty else { return }
                        Task {
                            await session.addWatchlistItem(ticker: normalized, sector: manualSector)
                            manualTicker = ""
                        }
                    }
                }

                Section("Current Watchlist") {
                    if session.manualWatchlist.isEmpty {
                        Text("No manual watchlist items yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(session.manualWatchlist) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.ticker).font(.headline)
                                    Text(item.sector).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    Task { await session.removeWatchlistItem(ticker: item.ticker) }
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .quantFlowBackdrop()
            .navigationTitle("Manage Watchlist")
            .navigationBarTitleDisplayMode(.inline)
            .quantFlowNavigationChrome()
            .listRowBackground(QuantFlowListRowBackground())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(.clear)
    }
}
