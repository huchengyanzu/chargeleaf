import Foundation

struct PowerFlow {
    enum Phase {
        case direct, charging, drawing, quiet, unknown
    }

    let meter: LeafMeter
    let plugged: Int32
    let charging: Int32
    static let empty = LeafMeter(input: .nan, load: .nan, battery: .nan, live: 0)

    // A connected cable alone is insufficient. Use near-zero pack power,
    // nonzero adapter input and a plausible live load before reporting AC.
    var phase: Phase {
        guard meter.battery.isFinite, plugged >= 0 else { return .unknown }
        if meter.battery < -0.10 { return .drawing }
        if meter.battery > 0.10 { return plugged == 1 ? .charging : .unknown }
        if plugged == 1 && charging == 0 && meter.live == 7 &&
            meter.input > 0.10 && meter.load > 0 &&
            abs(meter.input - meter.load) <= max(0.50, 0.2 * meter.load) {
            return .direct
        }
        return .quiet
    }
    var title: String {
        switch phase {
        case .direct: return abs(meter.battery) < 0.005 ? "交流电直供 · 电池静置" : "交流电供电 · 电池近乎静置"
        case .charging: return "电池充电中"
        case .drawing: return "电池放电中"
        case .quiet: return "电池功率接近零"
        case .unknown: return "供电状态待确认"
        }
    }
    var sampling: String {
        if meter.live == 7 { return "实时" }
        if !meter.battery.isFinite && !meter.input.isFinite && !meter.load.isFinite { return "暂无读数" }
        return meter.live == 0 ? "系统采样" : "部分为系统采样"
    }
    static func watts(_ v: Double, signed: Bool = false) -> String {
        guard v.isFinite else { return "—" }
        let prefix = signed && abs(v) >= 0.005 ? (v < 0 ? "−" : "+") : ""
        return prefix + String(format: "%.2f W", locale: Locale(identifier: "en_US_POSIX"), abs(v))
    }
    var batteryText: String { Self.watts(meter.battery, signed: true) }
    var summary: String {
        "\(title)  \(batteryText) · \(sampling)\n适配器 \(Self.watts(meter.input))   电脑 \(Self.watts(meter.load))"
    }
}
