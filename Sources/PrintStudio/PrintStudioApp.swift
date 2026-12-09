import SwiftUI
import AppKit

@main
struct PrintStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var state = AppState.shared

    init() {
        // Read-only connection diagnostic: never submits or cancels a print job.
        if let index = CommandLine.arguments.firstIndex(of: "--check-usb") {
            let args = CommandLine.arguments
            let queue = args.count > index + 1 ? args[index + 1] : P700.defaultQueue
            do {
                guard P700Driver.load(queue: queue)?.isCompatible == true else {
                    throw PipelineError.failed("The queue does not use the Epson P700 driver.")
                }
                try USBPrintGuard.requireConnected(queue: queue)
                print("P700 USB connection verified. No print job was sent.")
                exit(0)
            } catch {
                fputs("USB check blocked printing: \(error.localizedDescription)\n", stderr)
                exit(1)
            }
        }
        // Command line self test, used by check_color_pipeline.py. Never opens a window.
        if CommandLine.arguments.contains("--selftest") {
            exit(SelfTest.run(args: CommandLine.arguments))
        }
    }

    var body: some Scene {
        Window("Print Studio", id: "main") {
            ContentView()
                .environmentObject(state)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Print") { state.newPrint() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Open Image…") { state.openPanel() }
                    .keyboardShortcut("o", modifiers: .command)
            }
            CommandGroup(replacing: .printItem) {
                Button("Print") { state.startPrint(dryRun: false) }
                    .keyboardShortcut("p", modifiers: .command)
            }
        }
        Window("All Prints", id: "all-prints") {
            AllPrintsView()
                .environmentObject(state)
        }
        .defaultSize(width: 780, height: 720)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        AppState.shared.startInbox()
        PrintStats.shared.refreshInk(queue: AppState.shared.queue)
        for arg in CommandLine.arguments.dropFirst() where FileManager.default.fileExists(atPath: arg) {
            AppState.shared.load(url: URL(fileURLWithPath: arg))
            break
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let u = urls.first { AppState.shared.load(url: u) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
