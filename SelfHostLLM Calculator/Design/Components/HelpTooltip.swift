//
//  HelpTooltip.swift
//  LLM Calculator
//
//  Apple Design Architect — Educational tooltips with Deep Glass
//  Entrance animations, glow info button, gradient accents
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

// MARK: - Tech Term Definitions

enum TechTerm: String, Identifiable {
    case quantization
    case contextWindow
    case kvCache
    case unifiedMemory
    case parameters
    case concurrentRequests
    case tokens
    case inference
    case optimal
    case marginal
    case impossible
    case availableRAM

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quantization:       return "Quantization"
        case .contextWindow:      return "Context Window"
        case .kvCache:            return "KV-Cache"
        case .unifiedMemory:      return "Unified Memory"
        case .parameters:         return "Parameters"
        case .concurrentRequests: return "Concurrent Requests"
        case .tokens:             return "Tokens"
        case .inference:          return "Inference"
        case .optimal:            return "Optimal"
        case .marginal:           return "Tight Fit"
        case .impossible:         return "Won't Fit"
        case .availableRAM:       return "Available RAM"
        }
    }

    var explanation: String {
        switch self {
        case .quantization:
            return "Quantization is how much the model has been compressed. Lower numbers like Q4 mean more compression — smaller file, less RAM needed, but slightly lower quality. Higher numbers like Q8 or F16 mean less compression — bigger file, better quality, but needs more RAM. Think of it like image quality: JPEG vs RAW."
        case .contextWindow:
            return "The maximum amount of text the model can 'see' at once during a conversation. A 16K context window means it can process roughly 16,000 words of conversation history. Larger context windows use more memory."
        case .kvCache:
            return "Memory the model needs to hold your conversation in context. The longer the conversation or context window, the more memory this uses. Think of it as the model's short-term memory — bigger context means it can remember more, but costs more RAM."
        case .unifiedMemory:
            return "Apple Silicon shares memory between CPU and GPU, so your total RAM is available for AI tasks."
        case .parameters:
            return "The \"brain cells\" of the AI. More parameters generally means smarter but hungrier for memory."
        case .concurrentRequests:
            return "How many conversations can run at the same time — useful if you're running a local AI server."
        case .tokens:
            return "The AI's unit of text — roughly ¾ of a word. \"Hello world\" is about 2 tokens."
        case .inference:
            return "When the AI generates a response. This is what uses your device's memory and processing power."
        case .optimal:
            return "This model fits comfortably on your device with plenty of RAM to spare. It should run smoothly without affecting other apps."
        case .marginal:
            return "This model can run on your device, but it's using most of your available RAM. Performance may slow down, and you may need to close other apps."
        case .impossible:
            return "This model needs more RAM than your device has available. It won't run on this device. Try a smaller quantization or a different model."
        case .availableRAM:
            return "Total RAM is the memory built into your device. Available RAM is what's left after the operating system takes what it needs. Models run in available RAM, not total."
        }
    }

    var icon: String {
        switch self {
        case .quantization:       return "square.compress.vertical"
        case .contextWindow:      return "text.book.closed"
        case .kvCache:            return "memorychip"
        case .unifiedMemory:      return "cpu"
        case .parameters:         return "brain"
        case .concurrentRequests: return "person.3.fill"
        case .tokens:             return "textformat.abc"
        case .inference:          return "sparkles"
        case .optimal:            return "checkmark.circle.fill"
        case .marginal:           return "exclamationmark.triangle.fill"
        case .impossible:         return "xmark.octagon.fill"
        case .availableRAM:       return "memorychip.fill"
        }
    }

    var example: String? {
        switch self {
        case .quantization:
            return "FP16 = CD quality, INT4 = MP3 quality"
        case .contextWindow:
            return "8K ≈ 6,000 words, 32K ≈ 24,000 words"
        case .kvCache:
            return "A 32K context needs ~2GB per chat"
        case .tokens:
            return "This tooltip is about 50 tokens"
        default:
            return nil
        }
    }
}

// MARK: - Help Tooltip Button (Glow on press)

struct HelpTooltipButton: View {
    let term: TechTerm
    @State private var showingTooltip = false
    @State private var isHovered = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    var body: some View {
        Button {
            showingTooltip = true
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 14))
                .foregroundStyle(isHovered ? .blue : .secondary)
                .background(
                    Circle()
                        .fill(.blue.opacity(isHovered ? 0.15 : 0))
                        .frame(width: 24, height: 24)
                )
                .shadow(color: isHovered ? .blue.opacity(0.3) : .clear, radius: 6)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(AppTheme.Animation.micro) {
                isHovered = hovering
            }
        }
        #if os(macOS)
        .popover(isPresented: $showingTooltip, arrowEdge: .bottom) {
            TooltipPopoverContent(term: term)
        }
        #else
        .if(horizontalSizeClass == .regular) { view in
            view.popover(isPresented: $showingTooltip, arrowEdge: .bottom) {
                TooltipPopoverContent(term: term)
            }
        }
        .if(horizontalSizeClass == .compact) { view in
            view.sheet(isPresented: $showingTooltip) {
                TooltipSheetContent(term: term)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        #endif
    }
}

// MARK: - Conditional View Modifier

extension View {
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

// MARK: - iOS Sheet Content (Deep Glass)

struct TooltipSheetContent: View {
    let term: TechTerm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Spacing.lg) {
                    HStack {
                        Spacer()
                        Image(systemName: term.icon)
                            .font(.system(size: 48))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.Colors.primaryGradient)
                        Spacer()
                    }
                    .padding(.top, AppTheme.Spacing.lg)

                    Text(term.title)
                        .font(AppTheme.Typography.title)
                        .frame(maxWidth: .infinity, alignment: .center)

                    Text(term.explanation)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal)

                    if let example = term.example {
                        VStack(spacing: AppTheme.Spacing.sm) {
                            Divider().padding(.horizontal, AppTheme.Spacing.xl)

                            HStack(spacing: AppTheme.Spacing.sm) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.title3)
                                    .foregroundStyle(.yellow)

                                Text(example)
                                    .font(AppTheme.Typography.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .deepGlass(cornerRadius: AppTheme.CornerRadius.medium, shadow: AppTheme.Shadow.subtle)
                            .padding(.horizontal)
                        }
                    }

                    Spacer(minLength: AppTheme.Spacing.xxl)
                }
            }
            .navigationTitle("Learn More")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Tooltip Popover Content (Deep Glass)

struct TooltipPopoverContent: View {
    let term: TechTerm

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.sm) {
            HStack(spacing: AppTheme.Spacing.xs) {
                Image(systemName: term.icon)
                    .font(.system(size: 18))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.Colors.primaryGradient)

                Text(term.title)
                    .font(AppTheme.Typography.headline)
            }

            Text(term.explanation)
                .font(AppTheme.Typography.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let example = term.example {
                HStack(spacing: AppTheme.Spacing.xs) {
                    Image(systemName: "lightbulb.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)

                    Text(example)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, AppTheme.Spacing.xxs)
            }
        }
        .padding()
        .frame(maxWidth: 280)
    }
}

// MARK: - Inline Help Label

struct LabelWithHelp: View {
    let text: String
    let term: TechTerm
    var font: Font = AppTheme.Typography.subheadline
    var color: Color = .secondary
    
    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .font(font)
                .foregroundStyle(color)
            
            HelpTooltipButton(term: term)
        }
    }
}

// MARK: - Section Header with Help

struct SectionHeaderWithHelp: View {
    let title: String
    let icon: String
    let term: TechTerm
    
    var body: some View {
        HStack {
            Label(title, systemImage: icon)
            
            Spacer()
            
            HelpTooltipButton(term: term)
        }
    }
}

// MARK: - Full-Width Educational Card (Deep Glass)

struct EducationalCard: View {
    let term: TechTerm
    var isExpanded: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.sm) {
            HStack {
                Image(systemName: term.icon)
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.Colors.primaryGradient)
                    .frame(width: 32)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(term.title)
                        .font(AppTheme.Typography.headline)
                    
                    Text(term.explanation)
                        .font(AppTheme.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            if isExpanded, let example = term.example {
                Divider().opacity(0.5)
                
                HStack(spacing: AppTheme.Spacing.xs) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(.yellow)
                    
                    Text("Example: \(example)")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .deepGlass(cornerRadius: AppTheme.CornerRadius.medium, shadow: AppTheme.Shadow.subtle)
    }
}

// MARK: - Metric Card with Tooltip (Deep Glass)

struct MetricCardWithHelp: View {
    let value: String
    let label: String
    let icon: String
    let iconColor: Color
    var helpTerm: TechTerm?

    var body: some View {
        VStack(spacing: AppTheme.Spacing.sm) {
            Image(systemName: icon)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(iconColor)

            Text(value)
                .font(AppTheme.Typography.title2)
                .fontWeight(.bold)

            HStack(spacing: 4) {
                Text(label)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if let term = helpTerm {
                    HelpTooltipButton(term: term)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .deepGlass(cornerRadius: AppTheme.CornerRadius.medium, shadow: AppTheme.Shadow.subtle)
    }
}

// MARK: - Previews

#Preview("Help Button") {
    HStack(spacing: 20) {
        HelpTooltipButton(term: .quantization)
        HelpTooltipButton(term: .contextWindow)
        HelpTooltipButton(term: .kvCache)
    }
    .padding()
}

#Preview("Label with Help") {
    VStack(alignment: .leading, spacing: 16) {
        LabelWithHelp(text: "Quantization", term: .quantization)
        LabelWithHelp(text: "Context Window", term: .contextWindow)
        LabelWithHelp(text: "KV-Cache", term: .kvCache)
    }
    .padding()
}

#Preview("Tooltip Content") {
    VStack(spacing: 20) {
        TooltipPopoverContent(term: .quantization)
        TooltipPopoverContent(term: .contextWindow)
    }
}

#Preview("Educational Cards") {
    ScrollView {
        VStack(spacing: 12) {
            EducationalCard(term: .quantization, isExpanded: true)
            EducationalCard(term: .contextWindow, isExpanded: true)
            EducationalCard(term: .kvCache, isExpanded: false)
        }
        .padding()
    }
}

#Preview("Metric Card with Help") {
    HStack {
        MetricCardWithHelp(
            value: "2.5 GB",
            label: "KV-Cache per Request",
            icon: "memorychip",
            iconColor: .orange,
            helpTerm: .kvCache
        )
        MetricCardWithHelp(
            value: "4",
            label: "Concurrent Requests",
            icon: "person.3.fill",
            iconColor: .blue,
            helpTerm: .concurrentRequests
        )
    }
    .padding()
}
