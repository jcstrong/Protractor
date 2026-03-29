import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {

    var window: ProtractorWindow!
    var protractorView: ProtractorView!

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("AppDelegate: applicationDidFinishLaunching called")

        // 创建无边框透明窗口
        let screenFrame = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        print("Screen frame: \(screenFrame)")

        let windowSize: CGFloat = 700
        let windowFrame = NSRect(
            x: (screenFrame.width - windowSize) / 2,
            y: (screenFrame.height - windowSize) / 2,
            width: windowSize,
            height: windowSize
        )
        print("Window frame: \(windowFrame)")

        window = ProtractorWindow(
            contentRect: windowFrame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.hasShadow = false
        window.isMovableByWindowBackground = false  // 完全由视图控制移动
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // 创建量角器视图
        protractorView = ProtractorView(frame: windowFrame)
        window.contentView = protractorView

        window.makeKeyAndOrderFront(nil)
        print("Window created and ordered front")

        NSApp.activate(ignoringOtherApps: true)
        print("App activated")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}