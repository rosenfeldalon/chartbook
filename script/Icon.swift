import AppKit
let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1024,pixelsHigh:1024,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
func color(_ n:Int)->NSColor { NSColor(srgbRed:CGFloat(n>>16)/255,green:CGFloat(n>>8&255)/255,blue:CGFloat(n&255)/255,alpha:1) }
func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ r:Int)->NSBezierPath {
 NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:CGFloat(r),yRadius:CGFloat(r))
}
func shadow(_ blur:CGFloat,_ offset:CGFloat) {
 let s=NSShadow(); s.shadowColor = NSColor.black.withAlphaComponent(0.32); s.shadowBlurRadius=blur; s.shadowOffset=NSSize(width:0,height:offset); s.set()
}
let base=box(100,100,824,824,188)
shadow(22,-12)
color(0x08333e).setFill();base.fill()
shadow(0,0)
NSGradient(starting:color(0x22bcae),ending:color(0x003749))!.draw(in:base,angle:-70)
NSGraphicsContext.saveGraphicsState()
let t=NSAffineTransform(); t.translateX(by:512,yBy:512);t.rotate(byDegrees:8); t.concat()
shadow(20,-14)
color(0xfff7df).setFill();box(-232,-290,464,580,44).fill()
shadow(0,0)
color(0xffac39).setFill();box(98,191,66,99,0).fill()
color(0xc3c9bb).setFill()
for i in 0..<5 { box(-195,-118+i*49,390,10,5).fill() }
color(0x063546).setFill()
box(-75,-143,36,275,16).fill();box(119,-105,36,275,16).fill()
let beam=NSBezierPath();beam.move(to:NSPoint(x:-75,y:67));beam.line(to:NSPoint(x:155,y:109));beam.line(to:NSPoint(x:155,y:177));beam.line(to:NSPoint(x:-75,y:135));beam.close();beam.fill()
for i in 0...1 { NSBezierPath(ovalIn:NSRect(x:-173+i*194,y:-198+i*38,width:134,height:105)).fill() }
NSGraphicsContext.restoreGraphicsState()
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"work/icon.png"))
