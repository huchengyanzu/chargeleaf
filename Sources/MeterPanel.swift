import SwiftUI

struct MeterPanel: View {
    let flow: PowerFlow
    let green: Color
    @Environment(\.colorScheme) private var scheme

    var accent: Color {
        switch flow.phase {
        case .charging: return scheme == .dark ? Color.yellow : Color(red:0.51, green:0.36, blue:0.00)
        case .drawing: return scheme == .dark ? Color(red:1, green:0.45, blue:0.46) : Color(red:0.75, green:0.10, blue:0.15)
        case .direct: return green
        default: return .secondary
        }
    }
    func metric(_ label:String, _ watts:String, emphasis:Bool = false) -> some View {
        VStack(spacing: 3) {
            Text(label).font(.system(size:11.5)).foregroundStyle(.secondary)
            Text(watts)
                .font(.system(size:14,weight:.semibold,design:.rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.78)
                .foregroundStyle(emphasis ? accent : .primary)
        }
        .frame(maxWidth:.infinity)
        .accessibilityElement(children:.combine)
    }
    var body: some View {
        VStack(spacing: 11) {
            HStack(spacing:6) {
                Circle().fill(Color(nsColor: flow.phase.signal))
                    .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth:0.5))
                    .frame(width:9,height:9)
                Text(flow.title).font(.system(size:13,weight:.semibold)).foregroundStyle(accent)
                Spacer(minLength:3)
                if flow.meter.live == 7 {
                    Image(systemName:"waveform.path.ecg").font(.system(size:12,weight:.medium))
                }
                Text(flow.sampling).font(.system(size:11))
            }
            .foregroundStyle(.secondary).padding(.horizontal, 12)
            HStack(spacing:0) {
                metric("适配器输入", PowerFlow.watts(flow.meter.input))
                Divider().frame(height: 26)
                metric("电脑功耗", PowerFlow.watts(flow.meter.load))
                Divider().frame(height: 26)
                metric("电池功率", flow.batteryText, emphasis:true)
            }
        }
        .padding(.vertical,12)
        .background(Color(nsColor: flow.phase.signal).opacity(flow.phase == .charging ? 0.14 : (scheme == .dark ? 0.105 : 0.075)),in:RoundedRectangle(cornerRadius:13,style:.continuous))
        .help("电池功率为正表示充电，为负表示放电。接通电源且电池功率在 ±0.10 W 内时，结合输入和功耗估计供电状态。系统采样可能滞后。")
    }
}
