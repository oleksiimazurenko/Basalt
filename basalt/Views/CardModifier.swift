import SwiftUI
import AppKit

struct CardStyle: ViewModifier {
    let isAnalyzed: Bool
    @State private var isHovered = false

    private var fillColor: Color {
        isHovered ? Color.white.opacity(0.06) : Color.white.opacity(0.03)
    }

    private var borderColor: Color {
        isHovered ? Color.white.opacity(0.15) : Color.white.opacity(0.08)
    }

    func body(content: Content) -> some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
            .overlay(alignment: .topTrailing) {
                if isAnalyzed {
                    Text("AI \u{2713}")
                        .font(.system(size: 9, weight: .medium))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.15))
                        .foregroundStyle(.purple)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .padding(8)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.15)) { isHovered = hovering }
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
    }
}

extension View {
    func cardStyle(isAnalyzed: Bool) -> some View {
        modifier(CardStyle(isAnalyzed: isAnalyzed))
    }

    func bentoBlock() -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            )
    }
}
