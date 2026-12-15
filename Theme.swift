import SwiftUI

// A still print. No clock, timer, animation or activity dependency.
struct ThemePrint:View {
    let scene:Landscape
    @Environment(\.colorScheme) var scheme
    var body:some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/344,y:size.height/76)
            let dark = scheme == .dark || scene == .moon
            let back = dark ? Color(red:0.10,green:0.18,blue:0.24):paper
            let color = dark ? Color(red:0.56,green:0.74,blue:0.76):moss
            let sun = dark ? Color(red:1,green:0.9,blue:0.69):Color(red:0.96,green:0.53,blue:0.28)
            func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Color){
                ctx.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(c))
            }
            func shape(_ xy:[Double],_ c:Color) {
                var p = Path()
                p.move(to:.init(x:xy[0],y:xy[1]))
                for i in stride(from:2,to:xy.count,by:2) { p.addLine(to:.init(x:xy[i],y:xy[i+1])) }
                p.closeSubpath()
                ctx.fill(p,with:.color(c))
            }
            let sky = Gradient(colors:[paper,back,scene == .sea ? color.opacity(0.35):sun.opacity(0.24)])
            ctx.fill(Path(CGRect(x:0,y:0,width:344,height:76)),with:.linearGradient(sky,startPoint:.zero,endPoint:.init(x:0,y:76)))
            ctx.fill(Path(ellipseIn:.init(x:209,y:12,width:27,height:27)),with:.color(sun))
            if scene == .sea {
                box(0,41,344,35,color.opacity(0.78))
                for i in 0..<8 { box(210+Double(i%3)*5,44+Double(i*4),Double(24-i*2),1,sun.opacity(0.8)) }
                shape([89,46,115,46,110,51,94,51],ink)
                shape([102,25,102,44,89,44],paper)
                shape([104,32,104,44,113,44],sun)
                return
            }
            for i in 0..<3 {
                let n = Double(i)
                var p = Path()
                p.move(to:CGPoint(x:0,y:76))
                for j in stride(from:0,through:344,by:2) {
                    let x = Double(j)
                    let y = 39+13*n+7*sin(x/40+2*n)+4*cos(x/21-n)
                    p.addLine(to:.init(x:x,y:y))
                }
                p.addLine(to:.init(x:344,y:76))
                p.closeSubpath()
                ctx.fill(p,with:.color(color.opacity(0.25+n*0.32)))
            }
            switch scene {
            case .rail:
                box(0,58,344,3,ink)
                for i in 0..<10 { box(Double(i*36),61,3,15,ink) }
                for i in 0..<3 {
                    let x = 101+Double(i*30)
                    box(x,46,29,11,paper); box(x,54,29,2,sun)
                    for j in 0..<5 { box(x+3+Double(j*5),48,3,4,ink) }
                }
            case .forest:
                for i in 0..<26 {
                    let x = Double(i*14), y = Double(22+i*17%34)
                    shape([x,y,x-14,73,x+14,73],color.opacity(0.85))
                    box(x-1,66,2,10,color)
                }
            case .city,.pixel:
                for i in 0..<17 {
                    let x = Double(i*21), y = 58-Double(i*23%(scene == .city ? 43:14))
                    box(x,y,19,76-y,color)
                    if scene == .pixel {
                        for j in 0..<4 { box(x+Double(j*2),y-Double(j*2)-2,19-Double(j*4),2,ink) }
                    }
                    for j in 0..<3 { box(x+3+Double(j*5),y+4,3,4,sun) }
                }
            case .moon:
                for i in 0..<24 { box(Double(i*73%342),Double(10+i*11%27),1.4,1.4,.white) }
            default: break
            }
        }.accessibilityHidden(true)
    }
}
