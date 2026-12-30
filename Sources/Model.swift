import AppKit
import SwiftUI
import ServiceManagement

let levels = [80, 85, 90, 95, 100]

final class BatteryModel: ObservableObject {
    @Published var status = LeafStatus(percent: -1, plugged: -1, charging: 0, full: 0,
                                        limit: 0, lower: 0, error: 0)
    @Published var meter = PowerFlow.empty
    var flow: PowerFlow { PowerFlow(meter: meter, plugged: status.plugged, charging: status.charging) }
    @Published var temporary = 0
    @Published var busy = false
    @Published var session = false
    @Published var problem = ""
    @Published var saved = 0
    @Published var login = false
    var changed: (() -> Void)?
    private let channel = Connection()
    private let worker = DispatchQueue(label: "local.chargeleaf.control")
    private var checking = false
    private let preference = "DailyLimit"
    var regular: Int { temporary > 0 ? temporary : Int(status.limit) }
    var canWrite: Bool { status.error == 0 && levels.contains(regular) && !busy }
    var canBoost: Bool { canWrite && (temporary > 0 || (regular < 100 && status.plugged == 1)) }
    var shouldRestore: Bool { regular == 100 && saved > 0 && saved < 100 && temporary == 0 }
    var warning: String {
        if status.error != 0 { return reason(Int(status.error)) }
        return problem
    }

    var powerName: String {
        if status.plugged < 0 { return "正在读取" }
        if status.plugged == 0 { return "使用电池" }
        if status.limit > 0 && status.limit < 100 && status.percent > status.limit {
            return "已接电源 · 高于上限"
        }
        if status.limit > 0 && status.limit < 100 && status.percent == status.limit {
            return "已接电源 · 已达上限"
        }
        if status.full == 1 && flow.phase != .drawing { return "已接电源 · 已充满" }
        return "已接通电源"
    }
    var note: String {
        if temporary > 0 {
            if status.plugged == 0 { return "已拔下电源，正在恢复 \(temporary)% 上限。" }
            return "本次可充至 100%，拔下电源后恢复 \(temporary)% 上限。"
        }
        if status.error != 0 { return "仅显示此 Mac 的电池状态。" }
        if shouldRestore { return "上次设置的 \(saved)% 上限当前未生效。" }
        if regular == 100 { return "当前不限制充电，实际进度由 macOS 决定。" }
        if regular > 0 { return "充至 \(regular)% 暂停，降至约 \(regular - 5)% 恢复充电。" }
        return "正在读取电池状态…"
    }
    var footnote: String {
        if busy { return session ? "正在核对固件设置…" : "请在系统弹窗中授权…" }
        if status.error != 0 { return "无法控制此设备的充电上限" }
        if temporary > 0 { return "退出小满也会结束本次充满" }
        if regular == 100 { return "选择较低的日常上限后可临时充满" }
        if status.plugged == 0 { return "接通电源后即可临时充满" }
        return "仅本次充到 100%，拔电后恢复原上限"
    }
    func setup() {
        let n = UserDefaults.standard.integer(forKey: preference)
        if levels.contains(n) { saved = n }
        updateLogin()
        perform()
    }
    func updateLogin() { login = SMAppService.mainApp.status == .enabled }
    func toggleLogin() {
        do {
            if login { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { problem = "无法更改登录项，请在系统设置中检查。" }
        updateLogin()
    }
    func select(_ n: Int) {
        guard canWrite, levels.contains(n) else { return }
        if n == regular && temporary == 0 {
            problem = ""
            if n == 100 && shouldRestore { remember(100) }
            return
        }
        perform(n)
    }
    func boost() {
        guard canBoost else {
            if !busy && status.error == 0 { problem = regular == 100 ? "当前已允许充到 100%。" : reason(6) }
            return
        }
        perform(temporary > 0 ? 102 : 101)
    }
    private func remember(_ n: Int) {
        saved = n
        UserDefaults.standard.set(n, forKey: preference)
    }

    // Refreshes never ask for a password and never create a privileged session.
    func perform(_ command: Int = 0, completion: ((Bool) -> Void)? = nil) {
        guard !busy && (command != 0 || !checking) else { return }
        let previous = regular
        if command == 0 { checking = true }
        else {
            busy = true
            problem = ""
            changed?()
        }
        let link = channel
        worker.async {
            var errorText = ""
            var tmp = 0
            if link.connected || (command != 0 && command != 103) {
                do {
                    let reply = try link.send(command)
                    if reply.error != 0 { errorText = reason(Int(reply.error)) }
                    tmp = Int(reply.temporary)
                } catch { errorText = error.localizedDescription }
            }
            let reading = leaf_read()
            let meter = leaf_meter()
            let active = link.connected
            let override = tmp
            let error = errorText
            DispatchQueue.main.async {
                if command == 0 { self.checking = false }
                else { self.busy = false }
                self.meter = meter
                self.status = reading
                self.session = active
                self.temporary = override
                if !error.isEmpty { self.problem = error }
                if command != 0 && error.isEmpty && reading.error == 0 {
                    let expected = command == 101 ? 100 : (command == 102 ? previous : command)
                    if command != 103 && Int(reading.limit) != expected {
                        self.problem = reason(5)
                    } else if levels.contains(command) {
                        self.remember(command)
                    } else if command == 101 || command == 102 {
                        self.remember(previous)
                    }
                }
                if command == 0 && override == 0 && self.problem == reason(8) &&
                    reading.error == 0 && self.saved == Int(reading.limit) { self.problem = "" }
                self.changed?()
                completion?(error.isEmpty && override == 0)
            }
        }
    }
}
