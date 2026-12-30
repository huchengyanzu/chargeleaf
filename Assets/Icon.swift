import AppKit

let folder = URL(fileURLWithPath: "build/ChargeLeaf.iconset", isDirectory:true)
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
func green(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed:r/255,green:g/255,blue:b/255,alpha:1)
}
func paint() {
    let pad = NSBezierPath(roundedRect: CGRect(x: 99, y:100, width:826,height:826), xRadius:194,yRadius:194)
    NSGraphicsContext.saveGraphicsState()
    let shadow=NSShadow()
    shadow.shadowColor=NSColor.black.withAlphaComponent(0.28)
    shadow.shadowOffset=CGSize(width:0,height:-12)
    shadow.shadowBlurRadius=22
    shadow.set()
    green(3,111,89).setFill()
    pad.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors:[green(0,101,83),green(6,151,105),green(92,218,147)])!.draw(in:pad,angle:63)
    NSColor.white.withAlphaComponent(0.25).setStroke()
    pad.lineWidth=3;pad.stroke()
    NSGraphicsContext.saveGraphicsState()
    pad.addClip()
    NSColor.white.withAlphaComponent(0.055).setFill()
    NSBezierPath(ovalIn:CGRect(x:-405,y:420,width:1665,height:1060)).fill()
    NSGraphicsContext.restoreGraphicsState()
    let body = NSBezierPath(roundedRect:CGRect(x:217,y:329,width:540,height:368),xRadius:98,yRadius:98)
    NSColor.white.setStroke()
    body.lineWidth = 41
    body.stroke()
    NSColor.white.setFill()
    NSBezierPath(roundedRect:CGRect(x:811,y:453,width:37,height:120),xRadius:18,yRadius:18).fill()
    let leaf = NSBezierPath()
    leaf.move(to:CGPoint(x:349,y:435))
    leaf.curve(to:CGPoint(x:641,y:633),controlPoint1:CGPoint(x:317,y:618),controlPoint2:CGPoint(x:533,y:563))
    leaf.curve(to:CGPoint(x:388,y:412),controlPoint1:CGPoint(x:661,y:462),controlPoint2:CGPoint(x:556,y:356))
    leaf.curve(to:CGPoint(x:558,y:538),controlPoint1:CGPoint(x:409,y:464),controlPoint2:CGPoint(x:506,y:486))
    leaf.curve(to:CGPoint(x:349,y:435),controlPoint1:CGPoint(x:512,y:503),controlPoint2:CGPoint(x:421,y:520))
    leaf.close()
    leaf.fill()
    let stem = NSBezierPath()
    stem.move(to:CGPoint(x:314,y:390))
    stem.curve(to:CGPoint(x:355,y:440),controlPoint1:CGPoint(x:325,y:410),controlPoint2:CGPoint(x:340,y:428))
    stem.lineWidth=24;stem.lineCapStyle = .round;stem.stroke()
}
for n in [16,32,128,256,512] {
    for scale in 1...2 {
        let pixels = n*scale
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:pixels, pixelsHigh:pixels,
              bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
              bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)!
        let f = CGFloat(pixels)/1024
        NSGraphicsContext.current!.cgContext.scaleBy(x:f,y:f)
        paint()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(n)x\(n)" + (scale==2 ? "@2x" : "") + ".png"
        try rep.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name))
    }
}
