import Foundation

struct ActionFailure: LocalizedError {
    let text: String
    init(_ text: String) { self.text = text }
    var errorDescription: String? { text }
}

func reason(_ n: Int) -> String {
    switch n {
    case 1: return "当前机型或固件不匹配，已切换到只读模式。"
    case 2: return "暂时无法读取电池或充电控制器，请稍后重试。"
    case 3: return "检测到其他充电设置，请先在原工具中解除限制。"
    case 4: return "系统拒绝写入上限，请检查下方读回的实际值。"
    case 5: return "固件读回值不一致，请检查实际上限并重试。"
    case 6: return "请接入电源后再点「立即充满」。"
    case 7: return "充电状态已变化，请重新选择。"
    case 8: return "未能确认已恢复。请查看当前上限并重新选择。"
    case 9: return "控制连接已断开，请核对上限后重新选择。"
    default: return "操作未完成，请重试。"
    }
}

// This object is used on the serial I/O queue only.
final class Connection {
    private var fd: Int32 = -1
    var connected: Bool { fd >= 0 }
    deinit { disconnect() }
    func disconnect() {
        if connected { close(fd); fd = -1 }
    }
    func start() throws {
        guard !connected else { return }
        var bytes = [CChar](repeating: 0, count: 100)
        let socket = leaf_listen(&bytes, 100)
        guard socket >= 0 else { throw ActionFailure("无法创建本地连接，请稍后重试。") }
        defer { leaf_cleanup(socket, bytes) }
        let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/ChargeLeafControl")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", authorizationSource, launchScript, helper.path, helperDigest,
                             String(cString: bytes), String(getpid()), String(getuid())]
        let err = Pipe()
        process.standardError = err
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            let message = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            if message.contains("-128") { throw ActionFailure("已取消授权，设置保持不变。") }
            throw ActionFailure("未能启动充电控制，请确认管理员授权和应用完整性。")
        }
        fd = leaf_accept(socket)
        if !connected { throw ActionFailure("控制程序未连接，请确认当前账户已登录并重试。") }
    }

    func send(_ command: Int) throws -> LeafReply {
        if !connected { try start() }
        let reply = leaf_request(fd, Int32(command))
        if reply.error == 9 || (command == 103 && reply.error == 0) { disconnect() }
        return reply
    }
}
