//
//  AboutView.swift
//  LLM Calculator
//
//  Apple Design Architect — About screen with MeshGradient + Deep Glass
//  KeyframeAnimator icon, gradient text, tactile link buttons
//
//  Created by m.b.kaufman on 17/02/2026.
//

import SwiftUI

#if os(iOS)
struct AboutView: View {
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
                            Text("Designed & Built by M.B.")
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
        .navigationTitle("About")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            withAnimation(AppTheme.Animation.standard.delay(0.1)) {
                appeared = true
            }
        }
    }
    
    // MARK: - App Icon

    private var floatingIcon: some View {
        Image("AppIconImage")
            .resizable()
            .scaledToFit()
            .frame(width: 80, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(appeared ? 1 : 0)
    }
}
#endif

#if os(iOS)
#Preview {
    NavigationStack {
        AboutView()
    }
}
#endif
