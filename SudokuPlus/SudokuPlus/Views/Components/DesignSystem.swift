// DesignSystem.swift
// Sudoku Plus
//
// Single source of truth for colors, typography, and spacing.
// All views import this file instead of hardcoding values.

import SwiftUI

// ─────────────────────────────────────────────────────────
// MARK: - Colors
// ─────────────────────────────────────────────────────────

extension Color {
    // Primary palette
    static let spBackground   = Color(hex: "#A9B8AC") // sage green — app background
    static let spDark         = Color(hex: "#484D3F") // dark green — text, cards, nav
    static let spCream        = Color(hex: "#FCFAF4") // off-white — card surfaces
    static let spSand         = Color(hex: "#E6E4D7") // light warm — secondary surfaces
    static let spTan          = Color(hex: "#9F957E") // warm brown — muted text

    // Semantic
    static let spCardBg       = Color.spCream
    static let spCardAlt      = Color.spSand         // completed puzzle rows
    static let spTextPrimary  = Color.spDark
    static let spTextMuted    = Color.spTan
    static let spTextLight    = Color.spCream
    static let spAccent       = Color.spBackground   // streaks, progress rings

    // Game board
    static let spCellGiven    = Color.spSand
    static let spCellEmpty    = Color.spCream
    static let spCellSelected = Color(hex: "#484D3F").opacity(0.40)
    static let spCellPeer     = Color(hex: "#A9B8AC").opacity(0.25)
    static let spCellCorrect  = Color(hex: "#A9B8AC").opacity(0.25)
    static let spCellError    = Color(hex: "#C17B6A").opacity(0.20)
    static let spErrorText    = Color(hex: "#B05A45")

    // Init from hex string
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch h.count {
        case 6: (r,g,b,a) = (int>>16, int>>8 & 0xFF, int & 0xFF, 255)
        case 8: (r,g,b,a) = (int>>24, int>>16 & 0xFF, int>>8 & 0xFF, int & 0xFF)
        default:(r,g,b,a) = (0,0,0,255)
        }
        self.init(.sRGB,
                  red:   Double(r)/255,
                  green: Double(g)/255,
                  blue:  Double(b)/255,
                  opacity: Double(a)/255)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Typography
// ─────────────────────────────────────────────────────────

// Fonts used:
//   Display  → Playfair Display (serif, headlines)
//   Body     → Lora (serif, body text)
// Both are available via Google Fonts / Swift Package or can be
// added as custom fonts in Xcode (File → Add Files → .ttf).
// Fallback is the system serif if not installed yet.

extension Font {
    // Display — Playfair Display
    static func spDisplay(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom("PlayfairDisplay-SemiBold", size: size)
    }
    static func spDisplayRegular(_ size: CGFloat) -> Font {
        .custom("PlayfairDisplay-Regular", size: size)
    }

    // Body — Lora
    static func spBody(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        weight == .medium
            ? .custom("Lora-Medium", size: size)
            : .custom("Lora-Regular", size: size)
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Spacing
// ─────────────────────────────────────────────────────────

enum SP {
    static let xs:  CGFloat = 4
    static let sm:  CGFloat = 8
    static let md:  CGFloat = 12
    static let lg:  CGFloat = 16
    static let xl:  CGFloat = 20
    static let xxl: CGFloat = 28

    static let cornerSm:  CGFloat = 8
    static let cornerMd:  CGFloat = 12
    static let cornerLg:  CGFloat = 16
    static let cornerXl:  CGFloat = 20

    static let cardPadH:  CGFloat = 16
    static let cardPadV:  CGFloat = 14
}

// ─────────────────────────────────────────────────────────
// MARK: - View Modifiers
// ─────────────────────────────────────────────────────────

struct SPCard: ViewModifier {
    var background: Color = .spCardBg
    var cornerRadius: CGFloat = SP.cornerLg
    func body(content: Content) -> some View {
        content
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct SPSectionLabel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.spBody(10, weight: .medium))
            .tracking(2)
            .textCase(.uppercase)
            .foregroundColor(.spTextPrimary.opacity(0.55))
    }
}

extension View {
    func spCard(background: Color = .spCardBg, cornerRadius: CGFloat = SP.cornerLg) -> some View {
        modifier(SPCard(background: background, cornerRadius: cornerRadius))
    }
    func spSectionLabel() -> some View {
        modifier(SPSectionLabel())
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Shared Components
// ─────────────────────────────────────────────────────────

/// Circular progress ring used on pack cards and pack detail hero.
struct ProgressRing: View {
    let progress: Double   // 0.0 – 1.0
    let size: CGFloat
    let lineWidth: CGFloat
    var label: String = ""
    var trackColor: Color  = .spSand
    var ringColor: Color   = .spDark

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.6), value: progress)
            if !label.isEmpty {
                Text(label)
                    .font(.spBody(size * 0.22))
                    .foregroundColor(ringColor)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Difficulty dot + label used in puzzle rows.
struct DifficultyBadge: View {
    let difficulty: Difficulty
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 5, height: 5)
            Text(difficulty.displayName)
                .font(.spBody(11))
                .foregroundColor(.spTextMuted)
        }
    }
    private var dotColor: Color {
        switch difficulty {
        case .easy:    return .spBackground
        case .medium:  return .spTan
        case .hard:    return .spDark
        case .extreme: return .spDark
        }
    }
}

/// Streak flame badge used on daily cards.
struct StreakBadge: View {
    let count: Int
    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            Text("\(count)")
                .font(.spDisplay(22))
                .foregroundColor(.spAccent)
            Text("day\nstreak")
                .font(.spBody(9))
                .foregroundColor(.spAccent.opacity(0.7))
                .multilineTextAlignment(.leading)
                .lineSpacing(1)
        }
    }
}

/// A single row inside a settings card. Shows a divider below unless isLast is true.
struct SettingsRow<Content: View>: View {
    var isLast: Bool = false
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack { content }
                .padding(.horizontal, SP.cardPadH)
                .padding(.vertical, SP.cardPadV)
            if !isLast {
                Divider()
                    .background(Color.spSand)
                    .padding(.leading, SP.cardPadH)
            }
        }
    }
}

/// Format elapsed seconds as MM:SS
func formatTime(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}
