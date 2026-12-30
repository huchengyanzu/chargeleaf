import SwiftUI
import AppKit

struct BatteryGlyph: View {
    let fraction: Double
    let limit: Int
    let charging: Bool
    let ink: Color

    var body: some View {
        HStack(spacing: 3) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.primary.opacity(0.06))
                LinearGradient(colors: [ink, fraction <= 0.2 ? .orange : Color(red: 0.32, green: 0.86, blue: 0.60)],
                               startPoint: .bottomLeading, endPoint: .topTrailing)
                    .frame(width: 99 * max(0, min(1, fraction)))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                HStack(spacing: 0) {
                    ForEach(1..<10, id: \.self) { _ in
                        Spacer()
                        Rectangle().fill(.white.opacity(0.26)).frame(width: 1, height: 6)
                    }
                    Spacer()
                }.frame(width: 99, height: 38, alignment: .bottom).padding(.bottom, 5)
                if limit > 0 && limit < 100 {
                    Capsule().fill(.primary.opacity(0.52)).frame(width: 2, height: 42)
                        .offset(x: 99 * CGFloat(limit) / 100 - 1)
                }
                if charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(fraction > 0.60 ? .white : .primary)
                        .shadow(color: .black.opacity(0.13), radius: 2, y: 1)
                        .frame(width: 99)
                }
            }
            .frame(width: 99, height: 43)
            .padding(4)
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.primary.opacity(0.23), lineWidth: 2))
            Capsule().fill(.primary.opacity(0.25)).frame(width: 4, height: 17)
        }.accessibilityHidden(true)
    }
}

struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.73 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct Panel: View {
    @ObservedObject var model: BatteryModel
    @Environment(\.colorScheme) var scheme
    @State private var hovering = 0
    @State private var overBoost = false
    var ink: Color {
        scheme == .dark ? Color(red: 0.30,green: 0.88,blue: 0.67) : Color(red: 0.01, green: 0.43, blue: 0.32)
    }
    var surface: Color { Color.primary.opacity(scheme == .dark ? 0.085 : 0.055) }
    var selected: Color { Color(red: 0.015, green: 0.46, blue: 0.34) }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "leaf.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(ink)
                Text("小满充电").font(.system(size: 14, weight: .semibold))
                Spacer()
                if model.busy { ProgressView().controlSize(.small).padding(.trailing, 4) }
                Menu {
                    Text("小满充电  1.2.0")
                    Button(model.login ? "✓  登录时打开" : "登录时打开") { model.toggleLogin() }
                    Button("系统电池设置…") {
                        if let u = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
                            NSWorkspace.shared.open(u)
                        }
                    }
                    Button("使用说明…") {
                        if let u = Bundle.main.url(forResource: "使用说明", withExtension: "txt") {
                            NSWorkspace.shared.open(u)
                        }
                    }
                    Divider()
                    if model.session {
                        Button("结束本次授权") { model.perform(103) }.disabled(model.busy)
                    }
                    Button("退出小满充电") { NSApp.terminate(nil) }.keyboardShortcut("q")
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 17)).foregroundStyle(.secondary)
                        .frame(width: 24,height: 22)
                }
                .menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize().help("更多选项")
            }
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(model.status.percent >= 0 ? "\(model.status.percent)" : "–")
                            .font(.system(size: 47, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("%").font(.system(size: 24, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 4) {
                        Image(systemName: model.status.plugged == 1 ? "powerplug.fill" : "battery.50percent")
                        Text(model.powerName)
                    }.font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                }
                Spacer()
                BatteryGlyph(fraction: Double(model.status.percent) / 100,
                             limit: Int(model.status.limit), charging: model.flow.phase == .charging || (model.flow.phase == .unknown && model.status.charging == 1),
                             ink: model.status.percent <= 20 ? .orange : Color(red: 0.01,green: 0.59,blue: 0.43))
            }
            .padding(.top, 7).padding(.bottom, 14)
            MeterPanel(flow: model.flow, green: ink)
            HStack {
                Text("日常充电上限").font(.system(size: 13, weight: .semibold))
                Spacer()
                if model.status.error != 0 {
                    Text("只读").foregroundStyle(.secondary)
                } else if model.temporary > 0 {
                    Label("临时充满中", systemImage: "bolt.fill").foregroundStyle(ink)
                } else if model.regular == 100 {
                    Text("跟随系统").foregroundStyle(.secondary)
                } else if model.regular > 0 {
                    Label("上限 \(model.regular)%", systemImage: "checkmark.circle.fill").foregroundStyle(ink)
                }
            }.font(.system(size: 12, weight: .medium)).padding(.top, 16)
            HStack(spacing: 4) {
                ForEach(levels, id: \.self) { n in
                    let on = model.regular == n
                    Button(action: { model.select(n) }) {
                        Text("\(n)%").font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(on ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity).frame(height: 35)
                            .background(on ? selected : (hovering == n ? surface : Color.clear),
                                        in: RoundedRectangle(cornerRadius: 9,style: .continuous))
                    }
                    .buttonStyle(Press()).disabled(!model.canWrite)
                    .onHover { hovering = $0 ? n : 0 }
                    .accessibilityLabel("日常充电上限 \(n)%")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }.padding(3).background(surface,in: RoundedRectangle(cornerRadius: 12,style: .continuous)).padding(.top,10)
            HStack(spacing: 3) {
                Text(model.note).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if model.shouldRestore && model.status.error == 0 {
                    Button("恢复") { model.select(model.saved) }.buttonStyle(.link).disabled(!model.canWrite)
                }
            }
            .font(.system(size: 12)).frame(minHeight: 18).padding(.top,8)
            if !model.warning.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(model.warning).fixedSize(horizontal:false, vertical:true)
                    Spacer(minLength: 0)
                    Button { model.problem = ""; model.perform() } label: {
                        Image(systemName: "arrow.clockwise")
                    }.buttonStyle(.plain).help("重新读取")
                }
                .font(.system(size: 12)).padding(9).background(.orange.opacity(0.1),in: RoundedRectangle(cornerRadius: 9)).padding(.top, 9)
            }
            Button(action: model.boost) {
                HStack(spacing: 6) {
                    Image(systemName: model.temporary > 0 ? "arrow.uturn.backward" : "bolt.fill")
                    Text(model.temporary > 0 ? "恢复 \(model.temporary)% 上限" : "立即充满")
                }.font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(model.canBoost ? ink : .secondary)
                    .frame(maxWidth: .infinity).frame(height: 39)
                    .background(model.canBoost ? ink.opacity(overBoost ? 0.2 : 0.12) : surface,
                                in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }.buttonStyle(Press()).disabled(!model.canBoost).onHover { overBoost = $0 }
            .help("按住 Option 点按菜单栏的叶子，也能一键切换临时充满")
            .padding(.top,17)
            Text(model.footnote).font(.system(size: 11.5)).foregroundStyle(.secondary)
                .padding(.top,8)
        }
        .padding(.horizontal,19).padding(.top,15).padding(.bottom,16)
        .frame(width: 342).fixedSize(horizontal: false, vertical: true)
        .background(LinearGradient(colors: [ink.opacity(0.075), .clear, .clear],
                                   startPoint:.topTrailing, endPoint:.bottomLeading))
    }
}
