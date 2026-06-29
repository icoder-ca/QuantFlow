//
//  SparklineChart.swift
//  QuantFlow
//
//  Small sparkline chart for displaying trends
//

import SwiftUI
import Charts

struct SparklineChart: View {
    let data: [Double]
    let color: Color
    
    var body: some View {
        Chart {
            ForEach(Array(data.enumerated()), id: \.offset) { index, value in
                LineMark(
                    x: .value("Index", index),
                    y: .value("Value", value)
                )
                .foregroundStyle(color.gradient)
                .interpolationMethod(.catmullRom)
                
                AreaMark(
                    x: .value("Index", index),
                    y: .value("Value", value)
                )
                .foregroundStyle(
                    LinearGradient(
                        gradient: Gradient(colors: [color.opacity(0.3), color.opacity(0.0)]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .interpolationMethod(.catmullRom)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .frame(height: 60)
    }
}

#Preview {
    VStack(spacing: 20) {
        SparklineChart(
            data: [100, 102, 98, 105, 103, 110, 108, 115, 112, 118],
            color: .green
        )
        
        SparklineChart(
            data: [100, 98, 95, 92, 90, 88, 85, 87, 84, 82],
            color: .red
        )
    }
    .padding()
    .quantFlowBackdrop()
}
