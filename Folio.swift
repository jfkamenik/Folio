import AppKit
@preconcurrency import WebKit

@main
final class FolioApp: NSObject, NSApplicationDelegate, WKScriptMessageHandlerWithReply, WKNavigationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private var web: WKWebView!
    private let summaries = SummaryBridge()
    private let worker = DispatchQueue(label: "org.folio.worker", qos: .userInitiated)
    private var catchupProcess: Process?
    private var cancelling = false
    private var status: NSStatusItem!
    private var lastChange: Date?
    private var monitor: Timer?
    private let resources = Bundle.main.resourceURL!
    static let delegate = FolioApp()

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        app.run()
    }

    private func item(_ title: String, _ selector: Selector, _ key: String = "") -> NSMenuItem {
        NSMenuItem(title: title, action: selector, keyEquivalent: key)
    }

    private static let python = ["/opt/homebrew/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3"]
        .first(where: { FileManager.default.isExecutableFile(atPath: $0) }) ?? "/usr/bin/python3"
    private let job = NSHomeDirectory() + "/Library/LaunchAgents/org.folio.arxiv-reader.morning.plist"
    private var scheduleItem: NSMenuItem!

    private func updateScheduleItem() {
        let enabled = FileManager.default.fileExists(atPath: job)
        scheduleItem.title = enabled ? "Disable Daily Refresh" : "Enable Daily Refresh at 07:15"
    }

    @objc private func toggleRefresh() {
        let enabling = !FileManager.default.fileExists(atPath: job)
        let expected = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Applications/Folio.app")
        let alert = NSAlert()
        if enabling && Bundle.main.bundleURL.resolvingSymlinksInPath().path != expected.resolvingSymlinksInPath().path {
            alert.messageText = "Move Folio to your Applications folder"
            alert.informativeText = "To run the morning refresh, quit Folio, move it to ~/Applications/Folio.app in your home folder and reopen it there."
            alert.runModal()
            return
        }
        let proc = Process(), log = Pipe()
        proc.executableURL = URL(fileURLWithPath: Self.python)
        proc.arguments = ["-I", "-B", resources.appendingPathComponent("schedule.py").path, enabling ? "install" : "remove"]
        proc.standardError = log
        proc.standardOutput = log
        do {
            try proc.run()
            let data = log.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            alert.messageText = proc.terminationStatus == 0 ? "Daily refresh updated" : "Could not update daily refresh"
            alert.informativeText = String(decoding: data, as: UTF8.self)
        } catch {
            alert.messageText = error.localizedDescription
        }
        updateScheduleItem()
        alert.runModal()
    }

    private func menus() {
        let main = NSMenu()
        func menu(_ title: String) -> NSMenu {
            let root = NSMenuItem()
            let menu = NSMenu(title: title)
            main.addItem(root)
            root.submenu = menu
            return menu
        }
        let app = menu("Folio")
        app.addItem(item("About Folio", #selector(NSApp.orderFrontStandardAboutPanel(_:))))
        app.addItem(.separator())
        app.addItem(item("Preferences…", #selector(preferences), ","))
        app.addItem(item("AI Summaries…", #selector(summarySettings)))
        app.addItem(.separator())
        scheduleItem = item("Daily Refresh", #selector(toggleRefresh))
        updateScheduleItem()
        app.addItem(scheduleItem)
        app.addItem(.separator())
        app.addItem(item("Hide Folio", #selector(NSApp.hide(_:)), "h"))
        app.addItem(item("Quit Folio", #selector(NSApp.terminate(_:)), "q"))
        let file = menu("File")
        file.addItem(item("Show Daily Feed", #selector(showFeed), "1"))
        file.addItem(item("Show Saved Papers", #selector(saved), "2"))
        file.addItem(item("Catch Up…", #selector(catchUp), "3"))
        file.addItem(item("Refresh arXiv", #selector(refresh), "r"))
        file.addItem(.separator())
        file.addItem(item("Close Window", #selector(NSWindow.performClose(_:)), "w"))
        let edit = menu("Edit")
        for (title,action,key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),
            ("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(item(title,Selector(action),key))
        }
        edit.addItem(.separator())
        edit.addItem(item("Find Papers", #selector(search), "f"))
        let win = menu("Window")
        win.addItem(item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"))
        win.addItem(item("Zoom", #selector(NSWindow.performZoom(_:))))
        NSApp.windowsMenu = win
        NSApp.mainMenu = main

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"book.pages", accessibilityDescription:"Folio") ??
                               NSImage(systemSymbolName:"book", accessibilityDescription:"Folio")
        status.button?.toolTip = "Folio · arXiv reader"
        let quick = NSMenu()
        quick.addItem(item("Open Folio", #selector(openWindow)))
        quick.addItem(item("Daily Feed", #selector(showFeed)))
        quick.addItem(item("Catch Up…", #selector(catchUp)))
        quick.addItem(item("Saved Papers", #selector(saved)))
        quick.addItem(item("Refresh arXiv", #selector(refresh)))
        quick.addItem(.separator())
        quick.addItem(item("Quit Folio", #selector(NSApp.terminate(_:))))
        status.menu = quick
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menus()
        let visible = NSScreen.main?.visibleFrame.size ?? NSSize(width:1300,height:890)
        let size = NSSize(width:min(1170,visible.width-40),height:min(854,visible.height-44))
        window = NSWindow(contentRect:NSRect(origin:.zero,size:size),
                          styleMask:[.titled,.closable,.resizable,.miniaturizable],
                          backing:.buffered,defer:false)
        window.title = "Folio"
        // Keep the native drag region outside the web view's hit-testing area.
        window.isMovable = true
        window.backgroundColor = NSColor(calibratedWhite:0.97,alpha:1)
        window.appearance = NSAppearance(named:.aqua)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width:820,height:550)
        window.center()
        window.delegate = self
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.addScriptMessageHandler(self,contentWorld:.page,name:"folio")
        web = WKWebView(frame:NSRect(origin:.zero,size:size),configuration:config)
        web.navigationDelegate = self
        web.allowsMagnification = false
        web.setValue(false,forKey:"drawsBackground")
        window.contentView = web
        #if QA
        if let width=Int(ProcessInfo.processInfo.environment["FOLIO_WIDTH"] ?? "") {
            window.setContentSize(NSSize(width:width,height:710))
        }
        #else
        window.setFrameAutosaveName("FolioWindow")
        #endif
        let ui = resources.appendingPathComponent("ui")
        web.loadFileURL(ui.appendingPathComponent("index.html"),allowingReadAccessTo:ui)
        openWindow()
        monitor = Timer.scheduledTimer(withTimeInterval:60,repeats:true) { [weak self] _ in self?.checkForChanges() }
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(checkForChanges),name:NSWorkspace.didWakeNotification,object:nil)
    }

    @objc func openWindow() {
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
        checkForChanges()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { openWindow() }
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        if let running = catchupProcess, running.isRunning { running.interrupt() }
    }
    func windowDidBecomeKey(_ notification: Notification) { checkForChanges() }
    @objc private func checkForChanges() {
        let path = (ProcessInfo.processInfo.environment["FOLIO_HOME"] ??
                    NSHomeDirectory()+"/Library/Application Support/Folio") + "/library.sqlite"
        let mod = (try? FileManager.default.attributesOfItem(atPath:path))?[.modificationDate] as? Date
        if mod != lastChange, lastChange != nil {
            web?.evaluateJavaScript("window.checkEdition?.()")
        }
        lastChange = mod
    }
    private func send(_ action:String) {
        openWindow()
        web.evaluateJavaScript("window.shortcut?.('\(action)')")
    }
    @objc func preferences() { send("preferences") }
    @objc func summarySettings() { send("summarySettings") }
    @objc func showFeed() { send("daily") }
    @objc func catchUp() { send("catchup") }
    @objc func saved() { send("saved") }
    @objc func refresh() { send("refresh") }
    @objc func search() { send("search") }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url=action.request.url else { decisionHandler(.cancel); return }
        if url.isFileURL, url.lastPathComponent=="index.html", action.navigationType == .other {
            decisionHandler(.allow)
            return
        }
        if action.navigationType == .linkActivated, url.scheme=="https",
           ["arxiv.org","scholar.google.com","ollama.com","inspirehep.net"].contains(url.host ?? "") {
            NSWorkspace.shared.open(url)
        }
        decisionHandler(.cancel)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.isFileURL==true,
              let request = message.body as? [String:Any],
              let data = try? JSONSerialization.data(withJSONObject:request) else {
            replyHandler(nil,"Invalid request.")
            return
        }
        if summaries.handle(request, window: window, reply: replyHandler) { return }
        if request["op"] as? String=="copy", let text=request["text"] as? String {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text,forType:.string)
            replyHandler("{}",nil)
            return
        }
        if request["op"] as? String == "cancelCatchup" {
            cancelling = true
            if let running = catchupProcess, running.isRunning { running.interrupt() }
            replyHandler("{}", nil)
            return
        }
        let isCatchup = request["op"] as? String == "catchup"
        if isCatchup { cancelling = false }
        let script = resources.appendingPathComponent("engine.py")
        worker.async {
            do {
                let process = Process(), input = Pipe(), output = Pipe()
                process.executableURL = URL(fileURLWithPath:Self.python)
                process.arguments = ["-I","-B",script.path]
                process.standardInput = input
                process.standardOutput = output
                process.currentDirectoryURL = self.resources
                try process.run()
                try input.fileHandleForWriting.write(contentsOf:data)
                try input.fileHandleForWriting.close()
                if isCatchup {
                    DispatchQueue.main.async {
                        self.catchupProcess = process
                        if self.cancelling && process.isRunning { process.interrupt() }
                    }
                }
                let result = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                let text = String(data:result, encoding:.utf8)
                DispatchQueue.main.async {
                    if isCatchup { self.catchupProcess = nil }
                    if isCatchup && self.cancelling { replyHandler("{\"result\":{\"cancelled\":true}}", nil) }
                    else if process.terminationStatus==0, let text=text, !text.isEmpty { replyHandler(text,nil) }
                    else { replyHandler(nil,"The Folio worker stopped. Check the Python installation and reopen Folio.") }
                }
            } catch {
                DispatchQueue.main.async { replyHandler(nil,error.localizedDescription) }
            }
        }
    }

    #if QA
    func windowDidMove(_ notification: Notification) {
        print("Window moved to", window.frame.origin)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        precondition(window.isMovable && window.styleMask.contains(.titled))
        precondition(!window.styleMask.contains(.fullSizeContentView))
        precondition(window.frame.height > webView.frame.height)
        print("Window opened at", window.frame.origin)
        guard let folder=ProcessInfo.processInfo.environment["FOLIO_QA"] else { return }
        let url=URL(fileURLWithPath:folder)
        let tests=(try? String(contentsOf:url.appendingPathComponent("steps.txt"),encoding:.utf8)) ?? ""
        let steps=tests.components(separatedBy:"\n").filter{!$0.isEmpty}
        func step(_ i:Int) {
            if i>=steps.count { NSApp.terminate(nil); return }
            webView.callAsyncJavaScript(steps[i],arguments:[:],in:nil,in:.page) { result in
                print("step",i,result)
                DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {
                    webView.takeSnapshot(with:nil) { image,error in
                        if let data=image?.tiffRepresentation,
                           let png=NSBitmapImageRep(data:data)?.representation(using:.png,properties:[:]) {
                            try? png.write(to:url.appendingPathComponent("shot\(i).png"))
                        }
                        step(i+1)
                    }
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.8){step(0)}
    }
    #endif
}
