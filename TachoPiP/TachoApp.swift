import SwiftUI

@main
struct TachoApp: App {
    @StateObject private var tacho = Tacho()

    var body: some Scene {
        WindowGroup {
            ContentView(tacho: tacho, pip: tacho.pip)
                .preferredColorScheme(.dark)
        }
    }
}
