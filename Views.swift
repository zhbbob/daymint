import SwiftUI

func adaptive(_ day:Int,_ night:Int)->Color {
    Color(nsColor:NSColor(name:nil,dynamicProvider:{ appearance in
        let hex = appearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua ? night:day
        return NSColor(srgbRed:CGFloat(hex>>16 & 255)/255,green:CGFloat(hex>>8 & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1)
    }))
}
struct Hills: View {
    @Environment(\.panelPalette) private var palette
    var f:Double
    var evening = false
    var body:some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let x = w*(0.13+0.74*f), y = h*(0.55-0.31*sin(.pi*f))
            let point = CGPoint(x:x,y:y)
            if evening {
                let sky = Gradient(colors:[palette.paper,Color(red:0.52,green:0.59,blue:0.72),Color(red:0.22,green:0.31,blue:0.48)])
                ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(sky,startPoint:.zero,endPoint:.init(x:0,y:h*0.87)))
                for i in 0..<24 {
                    let u = Double(i*43 % 97)/97 * w
                    let v = (0.19+Double(i*37 % 67)/165)*h
                    let r = i%4 == 0 ? 2.4:1.3
                    ctx.fill(Path(ellipseIn:.init(x:u,y:v,width:r,height:r)),with:.color(.white.opacity(0.84)))
                }
                let moon = CGPoint(x:w*0.78,y:h*0.34)
                ctx.fill(Path(ellipseIn:.init(x:moon.x-15,y:moon.y-15,width:30,height:30)),with:.color(palette.paper))
            } else {
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(.init(colors:[palette.paper,Color(red:1,green:0.88,blue:0.68)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(.init(colors:[.orange.opacity(0.22),.clear]), center:point,startRadius:12,endRadius:84))
            ctx.fill(Path(ellipseIn:.init(x:x-17,y:y-17,width:34,height:34)),with:.color(Color(red:0.97,green:0.49,blue:0.22)))
            }
            let greens = [Color(red:0.71,green:0.76,blue:0.63),Color(red:0.39,green:0.56,blue:0.47),palette.moss]
            let blues = [Color(red:0.38,green:0.49,blue:0.6),Color(red:0.23,green:0.35,blue:0.46),Color(red:0.13,green:0.23,blue:0.32)]
            for i in 0..<3 {
                var p = Path()
                p.move(to:.init(x:0,y:h))
                for j in 0...Int(w) {
                    let a = Double(j)/w
                    let b = Double(i)
                    let v = 0.56 + b*0.165 + 0.116*sin(6*a+3*b-1) + 0.046*sin(13*a+4*b) + 0.009*cos(53*a+2*b)
                    p.addLine(to:.init(x:Double(j),y:h*min(v,0.98)))
                }
                p.addLine(to:.init(x:w,y:h))
                p.closeSubpath()
                ctx.fill(p,with:.color(evening ? blues[i]:greens[i]))
            }
        }.accessibilityHidden(true)
    }
}
struct Icon:View {
    var symbol:String, hint:String, action:()->Void
    var body:some View {
        Button(action:action){ Image(systemName:symbol).font(.system(size:14,weight:.medium)).frame(width:28,height:28).contentShape(Rectangle()) }
        .buttonStyle(.plain).help(hint).accessibilityLabel(hint)
    }
}
struct Home: View {
    @Environment(\.panelPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var quote:String?
    @ObservedObject var app: Controller
    var body:some View {
        let p = app.plan.value(app.now)
        let animated = app.live && app.moving && !reduce
        let heading = app.mode == .time && (p.state == "已下班" || p.state == "休息日") ? dm("今日状态"):app.mode.rawValue.daymintLocalized
        VStack(spacing:0) {
            HStack(spacing:4) {
                Label(dm("日进"),systemImage:"sun.horizon.fill").font(.headline)
                Spacer()
                Icon(symbol:app.effects.sounds ? "speaker.wave.2" : "speaker.slash",
                     hint:app.effects.sounds ? dm("静音日进") : dm("恢复日进音效")) {
                    app.effects.sounds.toggle()
                }
                Icon(symbol:app.hidden ? "eye.slash":"eye",hint:dm("隐藏或显示金额")){ app.privacy() }
                Icon(symbol:"gearshape",hint:dm("设置")){ app.settings() }.disabled(app.hidden)
            }.padding(.horizontal,18).padding(.top,14)
            Button(action:app.cycle) {
                VStack(spacing:4) {
                    AmountHeading(title:heading,feedback:app.reward?.text,animated:animated)
                    LiveAmount(app:app,p:p)
                        .font(.system(size:44,weight:.medium,design:.rounded)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.45).frame(height:54)
                }.frame(maxWidth:.infinity).contentShape(Rectangle())
            }.buttonStyle(.plain).help(dm("切换今日收入、本月收入和下班倒计时")).padding(.horizontal,16).padding(.top,24)
            Text(subtitle(p)).font(.system(size:12)).monospacedDigit().foregroundStyle(palette.moss).padding(.top,6)
            Divider().padding(.horizontal,21).padding(.top,19)
            stats(p)
            MomentRow(app:app,pay:p).padding(.horizontal,18).padding(.bottom,12)
            let urgent = app.remaining <= 10 && app.remaining > 0 && p.state == "计薪中" && app.life.celebrate && app.effects.animated
            let line = app.flash == nil && !urgent ? quote ?? app.message(p) : app.message(p)
            Button {
                quote = p.randomLine(voice:app.life.voice,activity:app.moment?.kind,excluding:line)
                app.flash = nil
            } label:{
                Text(line).id(quote)
                    .transition(.identity)
            }
                .clipped()
                .buttonStyle(.plain).help(dm("点击换一句")).accessibilityHint(dm("点击换一句"))
                .onChange(of:p.state) { quote = nil }
                .onChange(of:app.moment?.kind) { quote = nil }
                .onChange(of:app.life.voice) { quote = nil }
                .onChange(of:app.language) { quote = nil }
                .font(.system(size:12)).foregroundStyle(palette.moss).lineLimit(1).minimumScaleFactor(0.85)
                .padding(.horizontal,16).padding(.bottom,23)
            footer
        }.frame(width:344).foregroundStyle(palette.ink).background(palette.paper)
    }
    func subtitle(_ p:Pay)->String {
        switch app.mode {
        case .today: return app.hidden || p.state != "计薪中" ? p.state.daymintLocalized+"  ·  "+p.note : dm("本月 ")+cash(p.monthly)+dm("  ·  秒薪 ")+cash(p.rate,4)
        case .month: return dm("本月排班 ")+String(p.count)+dm(" 天  ·  已完成 ")+String(p.month.completed+(p.elapsed == p.total ? 1:0))+dm(" 天")
        case .time: return p.state == "休息日" || p.state == "已下班" ? p.note : p.state.daymintLocalized+"  ·  "+clock(app.plan.end)+dm(" 下班")
        }
    }
    func stats(_ p:Pay)->some View {
            let month = app.mode == .month
            let progress = month ? p.monthProgress : p.progress
            return VStack(spacing:12) {
                HStack {
                    Text(month ? dm("本月进度"):dm("今日进度")).fontWeight(.medium)
                    Spacer()
                    Text(String(format:"%.1f%%",progress*100)).monospacedDigit()
                }
                GeometryReader { g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(palette.ink.opacity(0.1)).frame(height:5)
                        Capsule().fill(palette.moss).frame(width:g.size.width*progress,height:5)
                            .overlay {
                                if app.live && app.moving && !reduce, let reward = app.reward {
                                    ProgressShine().id(reward.id)
                                }
                            }.clipShape(Capsule())
                        if !month && app.effects.icons && !app.hidden {
                            let icon = app.statusIcon(p)
                            Group {
                                if icon.first?.isASCII == true { Image(systemName:icon) }
                                else { Text(icon) }
                            }.font(.system(size:10)).frame(width:17,height:17)
                            .foregroundStyle(palette.moss).background(palette.paper,in:Circle())
                            .overlay(Circle().stroke(palette.moss.opacity(0.3)))
                            .scaleEffect(app.live && app.moving && app.remaining > 0 && app.remaining <= 10 && app.remaining.isMultiple(of:2) ? 1.22:1)
                            .animation(app.moving ? .easeInOut(duration:0.5) : nil,value:app.remaining)
                            .offset(x:max(0,min(g.size.width-17,g.size.width*progress-8.5)))
                        }
                    }.frame(width:g.size.width,height:5,alignment:.leading)
                }.frame(height:5)
                HStack {
                    Text(month ? dm("预计 ")+cash(p.projected) : p.state == "计薪中" ? p.note : p.state.daymintLocalized).monospacedDigit()
                    Spacer()
                    if app.hidden { Text(dm("金额已隐藏")) }
                    else if month { Button(dm("硬通货  ›"),action:app.goods).buttonStyle(.plain) }
                    else {
                        Button(action:app.goods) {
                            HStack(spacing:4) {
                                Text(app.format.unit+" "+app.format.selected.quantity(p.earned))
                                Image(systemName:"chevron.right").font(.caption2)
                            }
                        }.buttonStyle(.plain).monospacedDigit().help(dm("查看今日和本月的硬通货换算"))
                    }
                }.foregroundStyle(palette.moss)
            }.font(.system(size:12)).padding(.horizontal,21).padding(.vertical,20)
    }
    var footer:some View {
        Group {
            Divider()
            HStack {
                if let outlook = app.outlook {
                    let payday = outlook.untilPay == nil ? "" : " · " + outlook.paydayText
                    Text(outlook.breakText + payday).lineLimit(1)
                } else {
                    Text(dm("排班"))
                }
                Spacer()
                Button { app.journal() } label:{ Label(dm("手记"),systemImage:"book.closed") }
                    .buttonStyle(.plain).disabled(app.hidden).help(dm("下班日报、年度报告与计时小票"))

            }.font(.caption).foregroundStyle(palette.moss).padding(.horizontal,18).padding(.vertical,7)
        }
    }
}
struct TimeInput:View {
    @Environment(\.panelPalette) private var palette
    @Binding var minutes:Int
    var body:some View {
        DatePicker("",selection:Binding(get:{
            Calendar.current.date(byAdding:.minute,value:minutes,to:Calendar.current.startOfDay(for:Date()))!
        },set:{ d in
            let c = Calendar.current
            minutes = c.component(.hour,from:d)*60 + c.component(.minute,from:d)
        }),displayedComponents:.hourAndMinute).labelsHidden().datePickerStyle(.field).environment(\.locale,DaymintLanguage.current.locale)
    }
}
struct Setup:View {
    @Environment(\.panelPalette) private var palette
    var app:Controller
    @State var draft:Plan
    func dinnerBinding<T>(_ key: WritableKeyPath<Plan.Dinner,T>) -> Binding<T> {
        Binding(get:{ (draft.dinner ?? Plan.Dinner())[keyPath:key] },set:{ value in
            var dinner = draft.dinner ?? Plan.Dinner()
            dinner[keyPath:key] = value
            draft.dinner = dinner
        })
    }
    @FocusState var focus:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            if app.ready {
                SectionTitle(name:dm("薪资与工时"), back:app.back)
            } else {
                HStack { Text(dm("日进")).font(.title2.bold()); Spacer(); Icon(symbol:"xmark",hint:dm("关闭面板")){ app.pop.performClose(nil) } }
            }
            if !app.ready { LanguagePicker(app:app) }
            Text(app.ready ? dm("保存后，本月收入将按新排班重新计算。") : dm("填好工资，看看今天已经赚了多少。")).foregroundStyle(palette.moss).font(.callout)
            Picker("",selection:$draft.hourly) {
                Text(dm("月薪")).tag(false)
                Text(dm("时薪")).tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            HStack {
                Text("¥").foregroundStyle(palette.moss)
                TextField(dm("输入金额"),text:$draft.salary).focused($focus).textFieldStyle(.plain)
                Text(draft.hourly ? dm("/ 小时"):dm("/ 月")).font(.callout)
            }.font(.title2.monospacedDigit()).padding(12).background(palette.paper,in:RoundedRectangle(cornerRadius:10)).overlay(RoundedRectangle(cornerRadius:10).stroke(palette.moss.opacity(focus ? 1:0.65)))
            Text(dm("每周工作日")).font(.headline)
            HStack(spacing:7) {
                ForEach(0..<7,id:\.self) { i in
                    let day = (i+1)%7+1
                    let on = draft.days.contains(day)
                    Button {
                        if on { draft.days.remove(day) } else { draft.days.insert(day) }
                    } label:{
                        Text([dm("一"),dm("二"),dm("三"),dm("四"),dm("五"),dm("六"),dm("日")][i]).frame(width:36,height:34).foregroundStyle(on ? palette.paper:palette.ink).background(on ? palette.moss:palette.ink.opacity(0.07),in:Circle())
                    }.buttonStyle(.plain)
                }
            }
            HStack { Text(dm("上下班")); Spacer(); TimeInput(minutes:$draft.start); Text(dm("至")); TimeInput(minutes:$draft.end) }
            HStack {
                Toggle(dm("午休"),isOn:$draft.rest).toggleStyle(.checkbox)
                Spacer()
                Group { TimeInput(minutes:$draft.lunch); Text(dm("至")); TimeInput(minutes:$draft.back) }.disabled(!draft.rest)
            }
            HStack {
                Toggle(dm("晚餐休息"),isOn:dinnerBinding(\.enabled)).toggleStyle(.checkbox)
                Spacer()
                Group { TimeInput(minutes:dinnerBinding(\.start)); Text(dm("至")); TimeInput(minutes:dinnerBinding(\.end)) }.disabled(draft.dinner?.enabled != true)
            }
            Group {
                if let err = draft.error {
                    Text(draft.salary.isEmpty ? dm("工资仅保存在本机。按每周排班估算，可手动调整节假日。") : err)
                } else {
                    let p = draft.value(Date())
                    Text(dm("本月排班 ")+String(p.count)+dm(" 天，预计每天 ")+cash(p.daily)+dm("。\n按排班自动累计，工资仅保存在本机。"))
                }
            }.font(.callout).foregroundStyle(palette.moss).frame(height:40,alignment:.leading)
            Button { app.save(draft) } label:{
                Text(app.ready ? dm("保存"):dm("开始计薪")).font(.headline).frame(maxWidth:.infinity).padding(.vertical,12).background(palette.moss,in:RoundedRectangle(cornerRadius:11)).foregroundStyle(palette.paper)
            }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(draft.error != nil).opacity(draft.error == nil ? 1:0.45)
        }.padding(25).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss).onAppear { focus = true }
    }
}
struct Mini:View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app:Controller
    var body:some View {
        let p = app.plan.value(app.now)
        HStack {
            VStack(alignment:.leading,spacing:4) {
                Text(app.mode.rawValue.daymintLocalized+"  ·  "+p.state.daymintLocalized).font(.caption).foregroundStyle(palette.moss)
                Text(p.display(app.mode,hidden:app.hidden)).font(.system(size:22,weight:.medium,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            }.allowsHitTesting(false)
            Spacer()
            Icon(symbol:"xmark",hint:dm("收起")){ app.pin() }
        }.padding(.leading,17).padding(.trailing,8).frame(width:212,height:80).foregroundStyle(palette.ink).background(palette.paper,in:RoundedRectangle(cornerRadius:18))
    }
}
struct Mark:View {
    @Environment(\.panelPalette) private var palette
    var body:some View {
        ZStack {
            Hills(f:0.5).frame(width:110,height:96).offset(y:5)
        }.frame(width:104,height:104).background(palette.paper).clipShape(RoundedRectangle(cornerRadius:24,style:.continuous)).shadow(color:.black.opacity(0.18),radius:2,y:2).frame(width:128,height:128)
    }
}
