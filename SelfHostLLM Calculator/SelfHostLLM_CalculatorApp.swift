//
//  SelfHostLLM_CalculatorApp.swift
//  LLM Calculator
//
//  Apple Design Architect — App entry point with polished Settings
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

@main
struct SelfHostLLM_CalculatorApp: App {

    init() {
        ReviewManager.recordAppLaunch()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(macOS)
        .windowStyle(.automatic)
        .defaultSize(width: 1100, height: 700)
        .commands {
            CommandGroup(replacing: .help) {
                Link("GitHub Repository", destination: URL(string: "https://github.com/AlohaCodeMBK/LLMCalculator")!)
            }
        }
        #endif
        
        #if os(macOS)
        Settings {
            SettingsView()
        }
        #endif
    }
}

// MARK: - Settings View (macOS — Polished)

#if os(macOS)
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }
            
            MacAboutView()
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 520, height: 560)
    }
}

struct GeneralSettingsView: View {
    @AppStorage("defaultQuantization") private var defaultQuantization = "INT4"
    @AppStorage("defaultContextWindow") private var defaultContextWindow = 8192
    
    var body: some View {
        Form {
            Section {
                Picker("Default Quantization", selection: $defaultQuantization) {
                    ForEach(Quantization.allCases) { quant in
                        Text(quant.displayName).tag(quant.rawValue)
                    }
                }
                
                Picker("Default Context Window", selection: $defaultContextWindow) {
                    ForEach(CalculatorEngine.ContextPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset.tokenCount)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct MacAboutView: View {
    @State private var appeared = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.Spacing.xl) {
                // MARK: - Header
                VStack(spacing: AppTheme.Spacing.md) {
                    floatingIcon
                    
                    Text("LLM Calculator")
                        .font(AppTheme.Typography.largeTitle)
                        .fontWidth(.expanded)
                        .foregroundStyle(.blue)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 10)

                    Text("v1.0")
                        .font(AppTheme.Typography.footnote)
                        .foregroundStyle(.secondary)
                        .opacity(appeared ? 1 : 0)
                }
                .padding(.top, AppTheme.Spacing.xl)

                // MARK: - What It Does
                GlassCard {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.md) {
                        Text("What It Does")
                            .font(AppTheme.Typography.title3)
                            .fontWeight(.semibold)
                            .foregroundStyle(.blue)

                        Text("Scans Hugging Face for GGUF models and shows which ones fit in your device's memory. Factors in quantization level, context window, and KV-cache overhead.")
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(.primary)

                        Text("No account required. No data leaves your device.")
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 15)
                
                // MARK: - Credits
                GlassCard {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.md) {
                        Text("Inspiration & Credits")
                            .font(AppTheme.Typography.headline)
                            .foregroundStyle(.blue)
                        
                        HStack(spacing: 8) {
                            Text("Designed & Built by MB.")
                                .font(AppTheme.Typography.subheadline)
                            
                            Link(destination: URL(string: "https://x.com/m_b_kaufman")!) {
                                HStack(spacing: 4) {
                                    Image(systemName: "link")
                                        .font(.caption2)
                                    Text("𝕏")
                                        .font(.system(size: 14, weight: .bold))
                                }
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .deepGlass(cornerRadius: AppTheme.CornerRadius.small, shadow: AppTheme.Shadow.subtle)
                            }
                        }
                        
                        Divider().opacity(0.5)
                        
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundStyle(.yellow)
                                .font(.title3)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Special Thanks to Alex Ziskind")
                                    .fontWeight(.medium)
                                Text("His deep dives into Apple Silicon & Local AI inspired this entire project. You taught me so much. Thank you.")
                                    .font(AppTheme.Typography.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        Link(destination: URL(string: "https://www.youtube.com/@AZisk")!) {
                            HStack {
                                Image(systemName: "play.rectangle.fill")
                                    .foregroundStyle(.red)
                                Text("Watch @AZisk on YouTube")
                                    .fontWeight(.medium)
                                Spacer()
                                Image(systemName: "arrow.up.forward")
                                    .font(.caption)
                            }
                            .font(AppTheme.Typography.subheadline)
                            .foregroundStyle(.primary)
                            .padding()
                            .deepGlass(cornerRadius: AppTheme.CornerRadius.medium, shadow: AppTheme.Shadow.subtle)
                        }
                    }
                }
                .padding(.horizontal)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 20)
                
                // MARK: - Footer
                Text("Made with  by M.B.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.bottom, AppTheme.Spacing.xl)
                    .opacity(appeared ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(AppTheme.Animation.standard.delay(0.1)) {
                appeared = true
            }
        }
    }

    // MARK: - App Icon

    private var floatingIcon: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .scaledToFit()
            .frame(width: 80, height: 80)
            .opacity(appeared ? 1 : 0)
    }
}
#endif
