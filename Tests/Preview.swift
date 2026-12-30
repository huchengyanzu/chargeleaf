import SwiftUI
import AppKit
func renderExamples() {
    try! drawSignals()
    for example in 0...9 {
        let n = example%5
        let m = BatteryModel()
        m.status = LeafStatus(percent: [80,92,100,81,64][n], plugged: n == 4 ? 0 : 1,
                              charging: n==1 ? 1 : 0, full: n==2 ? 1 : 0,
                              limit: [80,100,100,0,95][n], lower: n==0 ? 75 : 0, error: n==3 ? 1 : 0)
        m.meter = [
            LeafMeter(input: 6.51, load: 6.50, battery: 0, live: 7),
            LeafMeter(input: 22.37, load: 7.14, battery: 15.2, live: 7),
            LeafMeter(input: 0.42, load: 6.51, battery: -6.09, live: 7),
            PowerFlow.empty,
            LeafMeter(input: 0, load: 4.81, battery: -4.77, live: 0)
        ][n]
        if n == 2 { m.status.limit = 80 }
        if n==1 { m.temporary = 85 }
        let dark = example>=5
        let root = Panel(model:m).background(dark ? Color(white:0.15) : Color(white:0.98))
            .environment(\.colorScheme, dark ? .dark : .light)
        let v = NSHostingView(rootView:root)
        v.appearance = NSAppearance(named:dark ? .darkAqua : .aqua)
        v.setFrameSize(v.fittingSize)
        v.layoutSubtreeIfNeeded()
        let rep = v.bitmapImageRepForCachingDisplay(in:v.bounds)!
        v.cacheDisplay(in:v.bounds, to:rep)
        try! rep.representation(using:.png, properties:[:])!.write(to:URL(fileURLWithPath:"build/panel-\(example).png"))
    }
}

func drawSignals() throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:600,pixelsHigh:144,bitsPerSample:8,
        samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current!.cgContext.scaleBy(x:2,y:2)
    for row in 0...1 {
        NSColor(white: row==1 ? 0.96 : 0.15,alpha:1).setFill()
        NSRect(x:0,y:row*36,width:300,height:36).fill()
        for col in 0...5 {
            let state = [PowerFlow.Phase.drawing,.charging,.direct][col%3]
            let icon = MenuSignal(phase:state,temporary:col>2,warning:false).icon()!
            precondition(!icon.isTemplate)
            icon.draw(in: NSRect(x:15+col*50,y:row*36+9,width:20,height:18))
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using:.png, properties:[:])!.write(to:URL(fileURLWithPath:"build/signals.png"))
}
