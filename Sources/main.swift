import SwiftUI
import AppKit
import IOKit.ps

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = BatteryModel()
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private var timer: Timer?
    private var source: CFRunLoopSource?
    private var quitting = false
    private var lastSignal: MenuSignal?
    private var displaySleeping = false

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.setActivationPolicy(.accessory)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        item.button?.imagePosition = .imageLeading
        let hosted = NSHostingController(rootView: Panel(model: model))
        hosted.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosted
        popover.behavior = .transient
        popover.delegate = self
        model.changed = { [weak self] in self?.update() }
        update()
        model.setup()
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ pointer in
            guard let pointer else { return }
            let app = Unmanaged<AppDelegate>.fromOpaque(pointer).takeUnretainedValue()
            app.model.perform()
        }, pointer)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(screenOff),
            name: NSWorkspace.screensDidSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(screenOn),
            name: NSWorkspace.screensDidWakeNotification, object: nil)
        scheduleRefresh()
        if UserDefaults.standard.string(forKey: "PanelVersion") != "1.2" {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.35) { [weak self] in self?.show() }
        }
    }

    private func scheduleRefresh() {
        let interval: TimeInterval = displaySleeping ? (model.temporary > 0 ? 4 : 60) : (popover.isShown ? 1 : 2)
        guard timer?.timeInterval != interval else { return }
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats:true) { [weak self] _ in
            self?.model.perform()
        }
        timer.tolerance = interval * 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
    func update() {
        let signal = MenuSignal(phase: model.flow.phase, temporary: model.temporary > 0,
                                warning: !model.warning.isEmpty)
        if signal != lastSignal {
            item.button?.image = signal.icon()
            item.button?.title = signal.temporary ? " 100%" : ""
            lastSignal = signal
        }
        item.button?.setAccessibilityLabel(model.warning.isEmpty ? "小满充电，\(model.flow.title)" : model.warning)
        let description = model.temporary > 0 ? "本次充至 100%，拔电后恢复 \(model.temporary)%" :
            (model.regular > 0 ? "日常上限 \(model.regular)%" : "正在读取")
        item.button?.toolTip = model.warning.isEmpty ?
            "小满充电 · \(description)\n\(model.flow.summary)\n按住 Option 点按可切换临时充满" : model.warning
        if timer != nil { scheduleRefresh() }
    }
    @objc func woke() { model.perform() }
    @objc func screenOff() { displaySleeping = true; scheduleRefresh() }
    @objc func screenOn() { displaySleeping = false; scheduleRefresh(); model.perform() }
    @objc func toggle() {
        if NSApp.currentEvent?.modifierFlags.contains(.option) == true && model.canBoost {
            if !model.session { show() }
            model.boost()
        } else if popover.isShown { popover.performClose(nil) }
        else { show() }
    }
    func show() {
        guard let button = item.button else { return }
        model.updateLogin()
        model.perform()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        scheduleRefresh()
    }
    func popoverDidShow(_ n: Notification) {
        scheduleRefresh()
        UserDefaults.standard.set("1.2", forKey: "PanelVersion")
    }
    func popoverDidClose(_ n: Notification) { scheduleRefresh() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if quitting || model.busy { return .terminateCancel }
        if !model.session { return .terminateNow }
        quitting = true
        model.perform(103) { [weak self] ok in
            self?.quitting = false
            if !ok { self?.show() }
            sender.reply(toApplicationShouldTerminate: ok)
        }
        return .terminateLater
    }
}

#if PREVIEW
let _ = NSApplication.shared
renderExamples()
#else
if CommandLine.arguments.contains("--status") {
    let s = leaf_read()
    print("read=\(s.error) battery=\(s.percent) ac=\(s.plugged) charging=\(s.charging) limit=\(s.limit) resume=\(s.lower)")
    let flow = PowerFlow(meter: leaf_meter(), plugged: s.plugged, charging: s.charging)
    print(flow.summary)
    exit(s.error)
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
#endif
