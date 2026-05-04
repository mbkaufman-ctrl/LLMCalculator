//
//  ReviewManager.swift
//  LLM Calculator
//
//  Smart App Store review prompting — asks after the user
//  has seen real value (5+ compatibility views, 2+ launches),
//  once per app version.
//
//  Gated behind the APPSTORE compile flag. OSS/DMG builds compile
//  no-op stubs so the call sites stay clean.
//

#if APPSTORE
import StoreKit
#endif

enum ReviewManager {

    /// Call once per app launch (in the App init).
    static func recordAppLaunch() {
        #if APPSTORE
        let count = defaults.integer(forKey: Key.appLaunchCount) + 1
        defaults.set(count, forKey: Key.appLaunchCount)
        #endif
    }

    /// Call each time the model detail/compatibility sheet appears.
    @MainActor
    static func recordCompatibilityView() {
        #if APPSTORE
        let count = defaults.integer(forKey: Key.compatibilityViewCount) + 1
        defaults.set(count, forKey: Key.compatibilityViewCount)
        checkAndPrompt()
        #endif
    }

    #if APPSTORE

    // MARK: - App Store internals

    private static let defaults = UserDefaults.standard

    private enum Key {
        static let compatibilityViewCount = "compatibilityViewCount"
        static let appLaunchCount = "appLaunchCount"
        static let lastReviewPromptVersion = "lastReviewPromptVersion"
    }

    private static var currentAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    }

    @MainActor
    private static func checkAndPrompt() {
        let viewCount = defaults.integer(forKey: Key.compatibilityViewCount)
        let launchCount = defaults.integer(forKey: Key.appLaunchCount)
        let lastVersion = defaults.string(forKey: Key.lastReviewPromptVersion)

        guard viewCount >= 5,
              launchCount >= 2,
              lastVersion != currentAppVersion else { return }

        requestReview()
        defaults.set(currentAppVersion, forKey: Key.lastReviewPromptVersion)
    }

    @MainActor
    private static func requestReview() {
        #if os(macOS)
        SKStoreReviewController.requestReview()
        #else
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
        else { return }
        SKStoreReviewController.requestReview(in: scene)
        #endif
    }

    #endif
}
