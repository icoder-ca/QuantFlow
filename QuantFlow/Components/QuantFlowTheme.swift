//
//  QuantFlowTheme.swift
//  QuantFlow
//
//  Adaptive light/dark design system with brand gradient backdrop
//

import SwiftUI

enum QuantFlowTheme {
    // Brand gradient sampled from logo: teal → blue → indigo
    static let gradientTeal = Color(hex: "#6BB5C4")
    static let gradientBlue = Color(hex: "#4A85D4")
    static let gradientIndigo = Color(hex: "#4554C4")

    static let gradientStops: [Color] = [gradientTeal, gradientBlue, gradientIndigo]

    static func capsuleFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? .white : Color(white: 0.16)
    }

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? .white : Color(white: 0.14)
    }

    static func backdropBase(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color(red: 0.97, green: 0.98, blue: 1.0) : Color(red: 0.04, green: 0.05, blue: 0.08)
    }

    static func gradientOverlayOpacity(for scheme: ColorScheme) -> Double {
        scheme == .light ? 0.14 : 0.22
    }

    static func cardShadowOpacity(for scheme: ColorScheme) -> Double {
        scheme == .light ? 0.08 : 0
    }

    static func cardBorderOpacity(for scheme: ColorScheme) -> Double {
        scheme == .light ? 0.12 : 0.18
    }
}

struct QuantFlowListRowBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(QuantFlowTheme.cardFill(for: colorScheme))
            .glassEffect(in: .rect(cornerRadius: 14))
    }
}

// MARK: - Backdrop

struct QuantFlowBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            QuantFlowTheme.backdropBase(for: colorScheme)

            LinearGradient(
                colors: QuantFlowTheme.gradientStops,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(QuantFlowTheme.gradientOverlayOpacity(for: colorScheme))

            RadialGradient(
                colors: [
                    QuantFlowTheme.gradientBlue.opacity(colorScheme == .light ? 0.10 : 0.16),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 420
            )

            RadialGradient(
                colors: [
                    QuantFlowTheme.gradientTeal.opacity(colorScheme == .light ? 0.08 : 0.12),
                    .clear
                ],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - View Modifiers

struct QuantFlowBackdropModifier: ViewModifier {
    func body(content: Content) -> some View {
        ZStack {
            QuantFlowBackdrop()
            content
        }
    }
}

struct QuantFlowCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat
    var tinted: Color?

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(cardBackground)
                    .shadow(
                        color: .black.opacity(QuantFlowTheme.cardShadowOpacity(for: colorScheme)),
                        radius: colorScheme == .light ? 16 : 0,
                        y: colorScheme == .light ? 6 : 0
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 0.5)
            }
            .glassEffect(in: .rect(cornerRadius: cornerRadius))
    }

    private var cardBackground: Color {
        if let tinted {
            return tinted.opacity(colorScheme == .light ? 0.12 : 0.18)
        }
        return QuantFlowTheme.cardFill(for: colorScheme)
    }

    private var borderColor: Color {
        if let tinted {
            return tinted.opacity(colorScheme == .light ? 0.28 : 0.35)
        }
        return Color.primary.opacity(QuantFlowTheme.cardBorderOpacity(for: colorScheme))
    }
}

struct QuantFlowCapsuleModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var tinted: Color?

    func body(content: Content) -> some View {
        content
            .background {
                Capsule(style: .continuous)
                    .fill(capsuleBackground)
                    .shadow(
                        color: .black.opacity(colorScheme == .light ? 0.06 : 0),
                        radius: 8,
                        y: 3
                    )
            }
            .glassEffect(in: .capsule)
    }

    private var capsuleBackground: Color {
        if let tinted {
            return tinted.opacity(colorScheme == .light ? 0.14 : 0.22)
        }
        return QuantFlowTheme.capsuleFill(for: colorScheme)
    }
}

struct QuantFlowSectionHeaderModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.title3.weight(.semibold))
            .foregroundStyle(.primary)
    }
}

extension View {
    func quantFlowBackdrop() -> some View {
        modifier(QuantFlowBackdropModifier())
    }

    func quantFlowCard(cornerRadius: CGFloat = AppConfig.Design.cardCornerRadius, tinted: Color? = nil) -> some View {
        modifier(QuantFlowCardModifier(cornerRadius: cornerRadius, tinted: tinted))
    }

    func quantFlowCapsule(tinted: Color? = nil) -> some View {
        modifier(QuantFlowCapsuleModifier(tinted: tinted))
    }

    func quantFlowSectionHeader() -> some View {
        modifier(QuantFlowSectionHeaderModifier())
    }

    func quantFlowNavigationChrome() -> some View {
        toolbarBackground(.hidden, for: .navigationBar)
    }

    /// Native segmented control — no extra card/capsule chrome.
    func quantFlowSegmentedControl() -> some View {
        pickerStyle(.segmented)
    }

    /// Liquid Glass primary action button (iOS 26).
    func quantFlowGlassProminentButton(tint: Color = QuantFlowTheme.gradientBlue) -> some View {
        buttonStyle(.glassProminent)
            .tint(tint)
    }
}

// MARK: - Color Hex

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
