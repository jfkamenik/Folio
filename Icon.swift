import AppKit

let base = URL(fileURLWithPath:CommandLine.arguments[1])
func draw(_ pixels:Int, _ file:String) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,
        samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let ctx=NSGraphicsContext(bitmapImageRep:image)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=ctx
    ctx.cgContext.scaleBy(x:CGFloat(pixels)/1024,y:CGFloat(pixels)/1024)
    let square=NSBezierPath(roundedRect:NSRect(x:96,y:96,width:832,height:832),xRadius:192,yRadius:192)
    NSGraphicsContext.saveGraphicsState()
    let shadow=NSShadow()
    shadow.shadowColor=NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius=24
    shadow.shadowOffset=NSSize(width:0,height:-CGFloat(pixels)*0.015)
    shadow.set()
    NSColor.black.setFill()
    square.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting:NSColor(srgbRed:0.22,green:0.19,blue:0.56,alpha:1),
               ending:NSColor(srgbRed:0.48,green:0.45,blue:0.95,alpha:1))!.draw(in:square,angle:85)
    func polygon(_ points:[(CGFloat,CGFloat)],_ color:NSColor){
        let path=NSBezierPath()
        for (i,p) in points.enumerated(){
            let pt=NSPoint(x:p.0,y:1024-p.1)
            if i==0 {path.move(to:pt)} else {path.line(to:pt)}
        }
        path.close()
        color.setFill()
        path.fill()
    }
    let violet=NSColor(srgbRed:0.65,green:0.64,blue:1,alpha:1)
    polygon([(198,346),(512,472),(826,346),(826,672),(512,806),(198,672)],violet)
    polygon([(254,256),(512,365),(770,256),(770,581),(512,690),(254,581)],NSColor(srgbRed:0.86,green:0.86,blue:1,alpha:1))
    polygon([(512,365),(770,256),(770,581),(512,690)],NSColor.white)
    polygon([(371,198),(512,256),(512,581),(371,523)],violet)
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using:.png,properties:[:])!.write(to:base.appendingPathComponent(file))
}
for size in [16,32,128,256,512] {
    try draw(size,"icon_\(size)x\(size).png")
    try draw(size*2,"icon_\(size)x\(size)@2x.png")
}
