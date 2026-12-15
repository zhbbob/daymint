import SwiftUI

func adaptive(_ day:Int,_ night:Int)->Color {
    Color(nsColor:NSColor(name:nil,dynamicProvider:{ appearance in
        let hex = appearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua ? night:day
        return NSColor(srgbRed:CGFloat(hex>>16 & 255)/255,green:CGFloat(hex>>8 & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1)
    }))
}
let paper = adaptive(0xfaf8ef,0x12251f)
let ink = adaptive(0x1a362e,0xf8eed5)
let moss = adaptive(0x245c4c,0x9fdbc1)
let field = adaptive(0xffffff,0x233b34)
struct Hills: View {
    var f:Double
    var evening = false
    var body:some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let x = w*(0.13+0.74*f), y = h*(0.55-0.31*sin(.pi*f))
            let point = CGPoint(x:x,y:y)
            if evening {
                let sky = Gradient(colors:[paper,Color(red:0.52,green:0.59,blue:0.72),Color(red:0.22,green:0.31,blue:0.48)])
                ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(sky,startPoint:.zero,endPoint:.init(x:0,y:h*0.87)))
                for i in 0..<24 {
                    let u = Double(i*43 % 97)/97 * w
                    let v = (0.19+Double(i*37 % 67)/165)*h
                    let r = i%4 == 0 ? 2.4:1.3
                    ctx.fill(Path(ellipseIn:.init(x:u,y:v,width:r,height:r)),with:.color(.white.opacity(0.84)))
                }
                let moon = CGPoint(x:w*0.78,y:h*0.34)
                ctx.fill(Path(ellipseIn:.init(x:moon.x-15,y:moon.y-15,width:30,height:30)),with:.color(paper))
            } else {
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(.init(colors:[paper,Color(red:1,green:0.88,blue:0.68)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(.init(colors:[.orange.opacity(0.22),.clear]), center:point,startRadius:12,endRadius:84))
            ctx.fill(Path(ellipseIn:.init(x:x-17,y:y-17,width:34,height:34)),with:.color(Color(red:0.97,green:0.49,blue:0.22)))
            }
            let greens = [Color(red:0.71,green:0.76,blue:0.63),Color(red:0.39,green:0.56,blue:0.47),moss]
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
    @State private var next = false
    @ObservedObject var app: Controller
    var body:some View {
        let p = app.plan.value(app.now)
        VStack(spacing:0) {
            HStack(spacing:4) {
                Button { app.studio() } label:{
                    HStack(spacing:4) { Label("日进",systemImage:"sun.horizon.fill").font(.headline); Image(systemName:"chevron.down").font(.system(size:9,weight:.semibold)) }
                }.buttonStyle(.plain).help("外观、发薪与通勤").disabled(app.hidden)
                Spacer()
                Icon(symbol:app.hidden ? "eye.slash":"eye",hint:"隐藏或显示金额"){ app.privacy() }
                Icon(symbol:app.pinned ? "pin.fill":"pin",hint:"切换桌面悬浮窗"){ app.pin() }
                Icon(symbol:"menubar.rectangle",hint:"菜单栏外观与刷新频率"){ app.options() }.disabled(app.hidden)
                Icon(symbol:"calendar",hint:"调整本月休息日和补班"){ app.schedule() }
                Icon(symbol:app.hidden ? "lock":"slider.horizontal.3",hint:app.hidden ? "先关闭隐私模式再编辑设置":"薪资与排班"){ app.edit() }.disabled(app.hidden)
            }.padding(.horizontal,18).padding(.top,14)
            Button(action:app.cycle) {
                VStack(spacing:4) {
                    HStack(spacing:5) {
                        Text(app.mode == .time && (p.state == "已下班" || p.state == "休息日") ? "今日状态":app.mode.rawValue)
                        Image(systemName:"arrow.left.arrow.right").font(.system(size:10))
                    }.font(.system(size:12,weight:.medium)).foregroundStyle(moss)
                    LiveAmount(app:app,p:p)
                        .font(.system(size:44,weight:.medium,design:.rounded)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.45).frame(height:54)
                }.frame(maxWidth:.infinity).contentShape(Rectangle())
            }.buttonStyle(.plain).help("切换今日收入、本月收入和下班倒计时").padding(.horizontal,16).padding(.top,15)
            Text(subtitle(p)).font(.system(size:12)).monospacedDigit().foregroundStyle(moss).padding(.top,6)
            if let theme = app.life.theme {
                ThemePrint(scene:theme).frame(height:76).padding(.top,10)
            } else {
                Divider().padding(.horizontal,21).padding(.top,19)
            }
            stats(p)
            MomentRow(app:app,pay:p).padding(.horizontal,18).padding(.bottom,12)
            Text(app.message(p))
                .font(.system(size:12)).foregroundStyle(moss).lineLimit(1).minimumScaleFactor(0.85)
                .padding(.horizontal,16).padding(.bottom,15)
            footer(p)
        }.frame(width:344).foregroundStyle(ink).background(paper)
    }
    func subtitle(_ p:Pay)->String {
        switch app.mode {
        case .today: return app.hidden || p.state != "计薪中" ? p.state+"  ·  "+p.note : "本月 "+cash(p.monthly)+"  ·  秒薪 "+cash(p.rate,4)
        case .month: return "本月排班 "+String(p.count)+" 天  ·  已完成 "+String(p.month.completed+(p.elapsed == p.total ? 1:0))+" 天"
        case .time: return p.state == "休息日" || p.state == "已下班" ? p.note : p.state+"  ·  "+clock(app.plan.end)+" 下班"
        }
    }
    func stats(_ p:Pay)->some View {
            let month = app.mode == .month
            let progress = month ? p.monthProgress : p.progress
            return VStack(spacing:12) {
                HStack {
                    Text(month ? "本月进度":"今日进度").fontWeight(.medium)
                    Spacer()
                    Text(String(format:"%.1f%%",progress*100)).monospacedDigit()
                }
                GeometryReader { g in
                    Capsule().fill(ink.opacity(0.1)).overlay(alignment:.leading) {
                        Capsule().fill(moss).frame(width:g.size.width*progress)
                    }
                }.frame(height:5)
                HStack {
                    Text(month ? "按排班估算" : p.state == "计薪中" ? p.note : p.state).monospacedDigit()
                    Spacer()
                    if app.hidden { Text("金额已隐藏") }
                    else if month { Text("预计 "+cash(p.projected)) }
                    else {
                        Button { next.toggle() } label:{
                            if next, let secs = p.nextUnit(price:app.format.price) {
                                Text("下一个 "+app.format.unit+"  "+duration(secs))
                            } else if next && (p.state == "计薪中" || p.state == "午休中") {
                                Text("今天还差 "+cash((floor(p.earned/app.format.price)+1)*app.format.price-p.daily))
                            } else {
                                Text(app.format.unit+" "+String(format:"%.2f",p.earned/app.format.price))
                            }
                        }.buttonStyle(.plain).monospacedDigit().help("切换为赚到下一份所需的计薪时间")
                    }
                }.foregroundStyle(moss)
            }.font(.system(size:12)).padding(.horizontal,21).padding(.vertical,14)
    }
    func footer(_ p:Pay)->some View {
        Group {
            Divider()
            HStack {
                Button { app.studio(1) } label:{
                    Text(app.outlook?.breakText ?? "查看排班").lineLimit(1)
                }.buttonStyle(.plain).disabled(app.hidden)
                Spacer()
                Button { app.journal() } label:{ Label("手记",systemImage:"book.closed") }
                    .buttonStyle(.plain).disabled(app.hidden).help("下班日报、年度报告与计时小票")
                Icon(symbol:"power",hint:"退出日进"){ NSApp.terminate(nil) }
            }.font(.caption).foregroundStyle(moss).padding(.horizontal,18).padding(.vertical,7)
        }
    }
}
struct TimeInput:View {
    @Binding var minutes:Int
    var body:some View {
        DatePicker("",selection:Binding(get:{
            Calendar.current.date(byAdding:.minute,value:minutes,to:Calendar.current.startOfDay(for:Date()))!
        },set:{ d in
            let c = Calendar.current
            minutes = c.component(.hour,from:d)*60 + c.component(.minute,from:d)
        }),displayedComponents:.hourAndMinute).labelsHidden().datePickerStyle(.field).environment(\.locale,Locale(identifier:"zh_CN"))
    }
}
struct Setup:View {
    var app:Controller
    @State var draft:Plan
    @FocusState var focus:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Image(systemName:"sun.horizon.fill").foregroundStyle(moss)
                Text(app.ready ? "薪资与排班":"日进").font(.title2.bold())
                Spacer()
                Icon(symbol:"xmark",hint:app.ready ? "取消":"退出"){ if app.ready { app.home() } else { NSApp.terminate(nil) } }
            }
            Text(app.ready ? "保存后，本月收入将按新排班重新计算。" : "填好工资，看看今天已经赚了多少。").foregroundStyle(moss).font(.callout)
            Picker("",selection:$draft.hourly) {
                Text("月薪").tag(false)
                Text("时薪").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            HStack {
                Text("¥").foregroundStyle(moss)
                TextField("输入金额",text:$draft.salary).focused($focus).textFieldStyle(.plain)
                Text(draft.hourly ? "/ 小时":"/ 月").font(.callout)
            }.font(.title2.monospacedDigit()).padding(12).background(field,in:RoundedRectangle(cornerRadius:10)).overlay(RoundedRectangle(cornerRadius:10).stroke(moss.opacity(focus ? 1:0.65)))
            Text("每周工作日").font(.headline)
            HStack(spacing:7) {
                ForEach(0..<7,id:\.self) { i in
                    let day = (i+1)%7+1
                    let on = draft.days.contains(day)
                    Button {
                        if on { draft.days.remove(day) } else { draft.days.insert(day) }
                    } label:{
                        Text(["一","二","三","四","五","六","日"][i]).frame(width:36,height:34).foregroundStyle(on ? paper:ink).background(on ? moss:ink.opacity(0.07),in:Circle())
                    }.buttonStyle(.plain)
                }
            }
            HStack { Text("上下班"); Spacer(); TimeInput(minutes:$draft.start); Text("至"); TimeInput(minutes:$draft.end) }
            HStack {
                Toggle("午休",isOn:$draft.rest).toggleStyle(.checkbox)
                Spacer()
                Group { TimeInput(minutes:$draft.lunch); Text("至"); TimeInput(minutes:$draft.back) }.disabled(!draft.rest)
            }
            Group {
                if let err = draft.error {
                    Text(draft.salary.isEmpty ? "工资仅保存在本机。按每周排班估算，可手动调整节假日。" : err)
                } else {
                    let p = draft.value(Date())
                    Text("本月排班 "+String(p.count)+" 天，预计每天 "+cash(p.daily)+"。\n按排班自动累计，工资仅保存在本机。")
                }
            }.font(.callout).foregroundStyle(moss).frame(height:40,alignment:.leading)
            Button { app.save(draft) } label:{
                Text(app.ready ? "保存":"开始计薪").font(.headline).frame(maxWidth:.infinity).padding(.vertical,12).background(moss,in:RoundedRectangle(cornerRadius:11)).foregroundStyle(paper)
            }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(draft.error != nil).opacity(draft.error == nil ? 1:0.45)
        }.padding(25).frame(width:344).foregroundStyle(ink).background(paper).tint(moss).onAppear { focus = true }
    }
}
struct Mini:View {
    @ObservedObject var app:Controller
    var body:some View {
        let p = app.plan.value(app.now)
        HStack {
            VStack(alignment:.leading,spacing:4) {
                Text(app.mode.rawValue+"  ·  "+p.state).font(.caption).foregroundStyle(moss)
                Text(p.display(app.mode,hidden:app.hidden)).font(.system(size:22,weight:.medium,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            }.allowsHitTesting(false)
            Spacer()
            Icon(symbol:"xmark",hint:"收起"){ app.pin() }
        }.padding(.leading,17).padding(.trailing,8).frame(width:212,height:80).foregroundStyle(ink).background(paper,in:RoundedRectangle(cornerRadius:18))
    }
}
struct Mark:View {
    var body:some View {
        ZStack {
            Hills(f:0.5).frame(width:110,height:96).offset(y:5)
        }.frame(width:104,height:104).background(paper).clipShape(RoundedRectangle(cornerRadius:24,style:.continuous)).shadow(color:.black.opacity(0.18),radius:2,y:2).frame(width:128,height:128)
    }
}
