import UIKit
import PlinxUI
import SwiftUI

/// Applies the Plinx look globally via UIKit appearance proxies.
///
/// Called once from `PlinxApp.body` via `.onAppear` and again whenever the
/// user-selected accent color changes. The resolved accent (from `@AppStorage`)
/// drives UIKit-level rendering (tab bar tints, navigation bar buttons).
enum AppearanceSetup {
    static func apply(accentColor accent: UIColor) {

        #if !os(tvOS)
        // Navigation bar — transparent, white text
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor(Color.textPrimary)]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor(Color.textPrimary)]
        navAppearance.buttonAppearance.normal.titleTextAttributes = [
            .foregroundColor: accent
        ]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
        UINavigationBar.appearance().tintColor = accent

        // Tab bar — transparent, selected item in user-chosen accent
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithTransparentBackground()
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().tintColor = accent
        UITabBar.appearance().unselectedItemTintColor = UIColor(Color.textTertiary)
        #endif

        // Global tint — only set at window level so SwiftUI .tint() can still override
        // child views. Setting this also forces UIKit-hosted views (tab bar) to update.
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = scene.windows.first {
            window.tintColor = accent
        }
    }
}
