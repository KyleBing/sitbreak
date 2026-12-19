import SwiftUI

enum Theme {
    static let bg = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let card = Color(red: 0.14, green: 0.16, blue: 0.19)
    static let cardRaised = Color(red: 0.18, green: 0.20, blue: 0.24)
    static let amber = Color(red: 0.96, green: 0.64, blue: 0.22)
    static let amberDeep = Color(red: 0.78, green: 0.42, blue: 0.08)
    static let go = Color(red: 0.18, green: 0.72, blue: 0.46)
    static let goDeep = Color(red: 0.08, green: 0.48, blue: 0.30)
    static let later = Color(red: 0.28, green: 0.48, blue: 0.86)
    static let mute = Color(red: 0.42, green: 0.36, blue: 0.62)
    static let text = Color.white
    static let secondary = Color.white.opacity(0.68)
    static let line = Color.white.opacity(0.08)

    static func phaseColor(_ phase: SessionPhase, muted: Bool) -> Color {
        if muted { return mute }
        switch phase {
        case .waiting: return secondary
        case .sitting: return amber
        case .reminding: return Color(red: 0.95, green: 0.38, blue: 0.28)
        case .resting: return go
        case .snoozed: return later
        }
    }
}
