import SwiftUI
import AppKit

struct AIAnalysisBlock: Identifiable {
    let id: String
    let titleKey: String
    let icon: String
    let color: Color
    let prompt: String
}

struct AIReportView: View {
    let entityKey: String
    let blocks: [AIAnalysisBlock]
    var manualStart = false
    @Environment(AppState.self) private var appState
    @State private var viewingLanguage: AILanguage?

    private var activeLang: AILanguage {
        viewingLanguage ?? appState.aiLanguage
    }

    private var analyzedLanguages: [AILanguage] {
        appState.analyzedLanguages(for: entityKey)
    }

    private var allLoaded: Bool {
        blocks.allSatisfy { block in
            appState.blockResult(entityKey, block.id, activeLang) != nil
                && !appState.isBlockLoading(entityKey, block.id, activeLang)
        }
    }

    @State private var regenHovered = false

    private var isAnyLoading: Bool {
        blocks.contains { appState.isBlockLoading(entityKey, $0.id, activeLang) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.purple)
                Text(L10n.t(L10n.aiAnalysis, appState.aiLanguage))
                    .font(.headline)

                if analyzedLanguages.count > 1 {
                    languageFlags
                }

                Spacer()

                regenerateButton
            }

            HStack(spacing: 12) {
                ForEach(blocks) { block in
                    BlockCardView(
                        block: block,
                        entityKey: entityKey,
                        activeLang: activeLang
                    )
                }
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            if !manualStart {
                appState.scheduleAnalysis(entityKey: entityKey, blocks: blocks)
            }
        }
        .onChange(of: appState.aiLanguage) {
            appState.scheduleAnalysis(entityKey: entityKey, blocks: blocks)
        }
    }

    private var languageFlags: some View {
        HStack(spacing: 2) {
            ForEach(analyzedLanguages) { lang in
                Text(lang.flag)
                    .font(.system(size: 11))
                    .opacity(activeLang == lang ? 1 : 0.4)
                    .onTapGesture { viewingLanguage = lang }
            }
        }
    }

    private var regenerateButton: some View {
        Button {
            let lang = appState.aiLanguage
            let prefix = entityKey + ":" + lang.code + ":"
            for key in appState.aiCache.keys where key.hasPrefix(prefix) {
                appState.aiCache.removeValue(forKey: key)
            }
            appState.scheduleAnalysis(entityKey: entityKey, blocks: blocks)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10))
                Text(L10n.t(L10n.regenerate, appState.aiLanguage))
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(regenHovered ? .white : .purple)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(regenHovered ? Color.purple.opacity(0.6) : Color.purple.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .disabled(isAnyLoading)
        .opacity(isAnyLoading ? 0.5 : 1)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) { regenHovered = hovering }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }
}

// MARK: - Block Card

private struct BlockCardView: View {
    let block: AIAnalysisBlock
    let entityKey: String
    let activeLang: AILanguage
    @Environment(AppState.self) private var appState
    @State private var visibleChars = 0
    @State private var expanded = false
    @State private var previousResult: String?

    private var result: String? {
        appState.blockResult(entityKey, block.id, activeLang)
    }

    private var isLoading: Bool {
        appState.isBlockLoading(entityKey, block.id, activeLang)
    }

    private var hasContent: Bool {
        if let r = result, !r.hasPrefix("Error:") { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header with icon + title
            HStack(spacing: 6) {
                Image(systemName: block.icon)
                    .font(.system(size: 12))
                    .foregroundStyle(block.color)
                Text(L10n.t(block.titleKey, activeLang))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(block.color)
            }
            .opacity(expanded ? 1 : 0)

            if expanded {
                content
            }
        }
        .padding(expanded ? 14 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(minHeight: expanded ? nil : 12)
        .background(
            Group {
                if expanded {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.white.opacity(0.03))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(block.color.opacity(0.2), lineWidth: 1)
                        )
                } else {
                    PulsingDot(color: block.color)
                }
            }
        )
        .onChange(of: result) { _, newVal in
            guard let text = newVal, !text.hasPrefix("Error:") else {
                if newVal != nil {
                    // Error or nil — just expand without typewriter
                    withAnimation(.spring(duration: 0.4)) { expanded = true }
                }
                return
            }
            if previousResult != text {
                previousResult = text
                visibleChars = 0
                withAnimation(.spring(duration: 0.4)) { expanded = true }
                startTypewriter(text)
            }
        }
        .onAppear {
            if hasContent {
                // Already cached — show instantly
                expanded = true
                visibleChars = result?.count ?? 0
            } else if result != nil {
                // Error state
                withAnimation(.spring(duration: 0.4)) { expanded = true }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            loadingDots
        } else if let text = result {
            if text.hasPrefix("Error:") {
                errorView(text)
            } else {
                let visible = String(text.prefix(visibleChars))
                Text(visible)
                    .font(.system(size: 13))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var loadingDots: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { i in
                BouncingDot(color: block.color, delay: Double(i) * 0.15)
            }
        }
        .frame(height: 16)
    }

    private var isConnectionError: Bool {
        guard let text = result, text.hasPrefix("Error:") else { return false }
        let lower = text.lowercased()
        return lower.contains("invalid endpoint")
            || lower.contains("could not connect")
            || lower.contains("network is unreachable")
            || lower.contains("timed out")
            || lower.contains("cannot find host")
            || lower.contains("api 0:")
            || lower.contains("urlsession")
    }

    private func localizedError(_ text: String, lang: AILanguage) -> String {
        let lower = text.lowercased()
        if lower.contains("rate limit") {
            return L10n.t(L10n.errorRateLimited, lang)
        }
        if lower.contains("unauthorized") || lower.contains("api 401") {
            return L10n.t(L10n.errorUnauthorized, lang)
        }
        if lower.contains("unexpected response") {
            return L10n.t(L10n.errorUnexpectedResponse, lang)
        }
        // Generic API error — extract status code if present
        if lower.hasPrefix("error: api ") {
            let code = text.dropFirst("Error: API ".count).prefix(while: { $0.isNumber })
            if !code.isEmpty {
                return "\(L10n.t(L10n.errorApiGeneric, lang)) \(code)"
            }
        }
        return text
    }

    private func errorView(_ text: String) -> some View {
        let lang = activeLang
        let showConnectionMessage = isConnectionError
        let displayText = showConnectionMessage ? L10n.t(L10n.apiNotConnected, lang) : localizedError(text, lang: lang)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: showConnectionMessage ? "wifi.slash" : "exclamationmark.triangle")
                    .font(.caption2)
                    .foregroundStyle(showConnectionMessage ? .orange : .yellow)
                Text(displayText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if showConnectionMessage {
                Text(L10n.t(L10n.apiNotConnectedDesc, lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            Button {
                appState.retryBlock(
                    entityKey: entityKey,
                    blockId: block.id,
                    prompt: block.prompt
                )
            } label: {
                Label(L10n.t(L10n.apiRetry, lang), systemImage: "arrow.clockwise")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func startTypewriter(_ text: String) {
        let total = text.count
        guard total > 0 else { return }
        // Characters per tick — faster for long texts
        let chunkSize = max(1, total / 60)
        let interval: TimeInterval = 0.02

        Task { @MainActor in
            // Small delay for expand animation to start
            try? await Task.sleep(for: .milliseconds(200))
            while visibleChars < total {
                visibleChars = min(visibleChars + chunkSize, total)
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }
}

// MARK: - Pulsing dot (loading placeholder before expand)

private struct PulsingDot: View {
    let color: Color
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 10, height: 10)
            .scaleEffect(pulse ? 1.3 : 0.8)
            .opacity(pulse ? 1 : 0.4)
            .animation(
                .easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                value: pulse
            )
            .frame(maxWidth: .infinity)
            .onAppear { pulse = true }
    }
}

// MARK: - Bouncing dots (loading inside expanded card)

private struct BouncingDot: View {
    let color: Color
    let delay: TimeInterval
    @State private var bounce = false

    var body: some View {
        Circle()
            .fill(color.opacity(0.6))
            .frame(width: 6, height: 6)
            .offset(y: bounce ? -4 : 2)
            .animation(
                .easeInOut(duration: 0.5)
                    .repeatForever(autoreverses: true)
                    .delay(delay),
                value: bounce
            )
            .onAppear { bounce = true }
    }
}
