import SwiftUI

@main
struct TachoSpyApp: App {
    @State private var recorder = RecordingController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(recorder: recorder)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .background {
                recorder.setForeground(false)
            } else if phase == .active {
                recorder.setForeground(true)
            }
        }
    }
}
