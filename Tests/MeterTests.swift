import Foundation

@main enum TestFlow {
    static func main() {
        func sample(_ battery: Double, input: Double = 6.5, load: Double = 6.5,
                    ac: Int32 = 1, charging: Int32 = 0, mask: UInt32 = 7) -> PowerFlow {
            PowerFlow(meter: LeafMeter(input:input, load:load, battery:battery, live:mask),
                      plugged:ac,charging:charging)
        }
        precondition(sample(0).phase == .direct && sample(0).batteryText == "0.00 W")
        precondition(sample(-0.03).phase == .direct && sample(-0.03).batteryText == "−0.03 W")
        precondition(sample(-0.03).title.contains("近乎"))
        precondition(sample(-0.10).phase == .direct)
        precondition(sample(-0.11).phase == .drawing)
        precondition(sample(-6.091, input:0.417, load:6.508).batteryText == "−6.09 W")
        precondition(sample(-6.091, input:0.417, load:6.508).phase == .drawing)
        precondition(sample(15.2, input:22.37, charging:1).phase == .charging)
        precondition(sample(15.2).batteryText == "+15.20 W")
        precondition(sample(.nan).phase == .unknown && sample(.nan).batteryText == "—")
        precondition(sample(0, input:.nan).phase != .direct)
        precondition(sample(0, input:0.41).phase != .direct)
        precondition(sample(0, charging:1).phase != .direct)
        precondition(sample(0, mask:0).phase != .direct)
        precondition(sample(0, ac:0).phase != .direct)
        precondition(sample(-5, ac:0).phase == .drawing)
        precondition(sample(5, ac:0).phase == .unknown)
        let live = leaf_meter()
        print("PASS • live meter read-only smoke test •", live.input, live.load, live.battery, live.live)
        print("PASS • AC inference, signed power, mixed power, stale, missing and inconsistent data")
    }
}
