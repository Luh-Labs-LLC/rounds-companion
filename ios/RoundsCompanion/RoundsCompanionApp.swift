import FirebaseAppCheck
import FirebaseCore
import SwiftData
import SwiftUI

@main
struct RoundsCompanionApp: App {
    init() {
        // App Check must be set up before FirebaseApp.configure().
        #if DEBUG
        // Debug builds print a debug token to the console; register it in the
        // Firebase console (App Check > Apps > Manage debug tokens). Never commit it.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        // Release builds (including TestFlight) attest with App Attest.
        AppCheck.setAppCheckProviderFactory(AppAttestProviderFactory())
        #endif
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // The StatLab look: true black, lavender accent (AccentColor asset).
                .preferredColorScheme(.dark)
                .tint(Color.accentColor)
        }
        .modelContainer(RoundsStore.container)
    }
}

/// One SwiftData container for the whole app, shared by the screens and the
/// Siri intent, so a shot logged with Siri shows up at once on an open round.
@MainActor
enum RoundsStore {
    static let container: ModelContainer = {
        do {
            return try ModelContainer(for: Round.self, LoggedShot.self, Course.self)
        } catch {
            fatalError("Could not open the rounds store: \(error)")
        }
    }()
}
