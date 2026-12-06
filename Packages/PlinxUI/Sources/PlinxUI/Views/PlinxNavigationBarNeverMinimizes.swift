import SwiftUI

/// Keeps a screen's system navigation bar, with its title and buttons, in place while the screen scrolls.
///
/// From iOS 27 the system may minimize the navigation bar as content scrolls, and it does on short windows such as a
/// closed iPhone Duo. A sheet's Cancel, Done and Download buttons then disappear until the list is scrolled back.
/// Plinx keeps every bar it shows, so a screen looks and works the same on every device.
///
/// Apply it to each page's own content inside its navigation stack: the stack's root page and every page pushed onto
/// it, since a call on the root does not carry to a pushed page. `TaskModalNavigationView` applies it to the root page
/// of each modal built on it, and `plinxSettingsListPage` to each Settings page built with `PlinxSettingsPage`. A
/// sheet or page built otherwise, such as `ServerDetailView` or `CustomServerAddressView`, calls it itself. Set
/// further out, on the app's root view, on the view that presents a sheet or around the stack, it does not reach the
/// bar.
///
/// It does nothing before iOS 27, or on tvOS and macOS, so shared code can call it on every platform.
public extension View {
    func plinxNavigationBarNeverMinimizes() -> some View {
        modifier(PlinxNavigationBarNeverMinimizesModifier())
    }
}

private struct PlinxNavigationBarNeverMinimizesModifier: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 27, *) {
            content.toolbarMinimizationBehavior(.never, for: .navigationBar)
        } else {
            content
        }
        #else
        content
        #endif
    }
}
