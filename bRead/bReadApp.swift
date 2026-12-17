import SwiftData
import SwiftUI

@main
struct bReadApp: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Book.self, ReadingSession.self, SessionNote.self])
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Every tab opens with a large serif title. Set on the native title, because a custom one
    /// in the toolbar breaks the search field underneath it. SwiftUI has no modifier for this font.
    /// Doing this any earlier, in `bReadApp.init`, makes the app lose its accent color.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let style = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
        if let serif = style.withDesign(.serif)?.withSymbolicTraits(.traitBold) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont(descriptor: serif, size: 0)]
        }
        return true
    }
}
