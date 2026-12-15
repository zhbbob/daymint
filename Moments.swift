import SwiftUI

struct BarOptions:View {
    @ObservedObject var app:Controller
    @State var draft:Format
    @State var price:String
    var body:some View {
        let cost = Double(price) ?? 0
        let valid = (0.01...9999999).contains(cost) && draft.unit.count == 1 && !draft.unit.contains(where: { $0.isWhitespace })
        let sample = app.plan.value(app.now)
        VStack(alignment:.leading,spacing:15) {
            SectionTitle(name:"菜单栏显示",close:app.home)
            VStack(spacing:3) {
                ForEach(BarStyle.allCases,id:\.self) { style in
                    let active = app.format.style == style
                    let format = Format(style:style,unit:valid ? draft.unit:"☕",price:valid ? cost:30)
                    Button { var f = app.format; f.style = style; app.applyFormat(f) } label:{
                        HStack {
                            Image(systemName:active ? "checkmark.circle.fill":"circle").foregroundStyle(moss)
                            Text(style.rawValue)
                            Spacer()
                            Text(format.label(sample,app.mode,hidden:false)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                        }.padding(10).background(active ? moss.opacity(0.09):.clear,in:RoundedRectangle(cornerRadius:10)).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Text("硬通货")
                TextField("☕",text:$draft.unit).frame(width:36).multilineTextAlignment(.center)
                Spacer()
                Text("单价 ¥")
                TextField("30",text:$price).frame(width:74)
            }.textFieldStyle(.roundedBorder)
            Toggle("流畅刷新",isOn:$draft.fast).toggleStyle(.checkbox)
                .help("展开今日面板时每 0.1 秒刷新，收起后每秒刷新")
                .onChange(of:draft.fast) { _, fast in
                    var f = app.format
                    f.fast = fast
                    app.applyFormat(f)
                }
            Text(valid ? "左击展开，右击切换模式。更改自动保存。" : "请输入一个符号和有效单价。无效输入不会保存。")
                .font(.caption).foregroundStyle(moss).fixedSize(horizontal:false,vertical:true)
                .onChange(of:price) { _,_ in saveUnit(valid,cost) }
                .onChange(of:draft.unit) { _,_ in saveUnit(valid,cost) }
        }.padding(22).frame(width:344).foregroundStyle(ink).background(paper).tint(moss)
    }
    func saveUnit(_ valid:Bool,_ cost:Double) {
        guard valid else { return }
        var f = app.format
        f.unit = draft.unit
        f.price = cost
        app.applyFormat(f)
    }
}

struct MomentRow:View {
    @ObservedObject var app:Controller
    let pay:Pay
    var body:some View {
        Group {
            if let m = app.moment {
                let secs = m.seconds(app.plan,until:app.now)
                let extra = m.kind == .extra
                let previous = app.books[dateKey(app.now)]?.seconds(.extra) ?? 0
                let full = previous+secs
                HStack(spacing:8) {
                    VStack(alignment:.leading,spacing:3) {
                        Text(m.kind.rawValue+"  ·  "+duration(secs)+(pay.state == "午休中" ? "  暂停":"")).bold()
                        if !app.hidden {
                            if extra {
                                Text(cash(pay.rate*3600)+" → "+cash(pay.effectiveRate(extra:full))+" / 时  "+String(format:"−%.1f%%",100*Double(full)/Double(pay.total+full)))
                                    .foregroundStyle(adaptive(0xad3824,0xffaa83))
                            } else {
                                let cost = Double(app.life.people)*app.life.hourly*Double(secs)/3600
                                Text("已赚 "+cash(Double(secs)*pay.rate)+(m.kind == .meeting && app.life.hourly > 0 ? " · 团队约 "+cash(cost):" · 已计入今日"))
                            }
                        }
                    }.lineLimit(1).minimumScaleFactor(0.65)
                    Spacer(minLength:0)
                    if m.kind == .meeting && !app.hidden {
                        Icon(symbol:"person.2",hint:"会议人数和时薪"){ app.studio(2) }
                    }
                    Button("结束",action:app.finish).buttonStyle(.plain).padding(.horizontal,12).padding(.vertical,7).background(moss,in:Capsule()).foregroundStyle(paper)
                }
            } else if let result = app.result {
                HStack {
                    if !app.hidden, let entry = app.books[dateKey(app.now)]?.entries.last {
                        Icon(symbol:"receipt",hint:"查看小票"){ app.receipt(entry) }
                    }
                    Text(result).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.65)
                    Spacer()
                    Icon(symbol:"xmark",hint:"关闭小结"){ app.result = nil }
                }
            } else if pay.state == "已下班" {
                HStack {
                    Text("今天的收入已封顶")
                    Spacer()
                    Button("开始无偿加班计时"){ app.begin(.extra) }.buttonStyle(.plain).bold()
                }
            } else if pay.state == "休息日" {
                HStack {
                    Text("今天休息，慢慢来")
                    Spacer()
                    Button("今天补班"){ app.workToday() }.buttonStyle(.plain).bold()
                }
            } else {
                HStack(spacing:9) {
                    ForEach([Activity.meeting,.breakTime,.relax],id:\.self) { kind in
                        Button { app.begin(kind) } label:{
                            Label(kind.rawValue,systemImage:kind.icon).frame(maxWidth:.infinity).frame(height:31)
                                .background(moss.opacity(0.085),in:Capsule())
                        }.buttonStyle(.plain).help(pay.state == "计薪中" ? "开始带薪计时":"计薪时段才可开始")
                        .disabled(pay.state != "计薪中")
                    }
                }
            }
        }.frame(height:39).font(.system(size:12).monospacedDigit()).foregroundStyle(moss)
    }
}

struct LiveAmount:View {
    @ObservedObject var app:Controller
    let p:Pay
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        if app.live && app.format.fast && app.mode == .today && !app.hidden && p.state == "计薪中" {
            TimelineView(.periodic(from:app.now,by:0.1)) { context in
                let amount = p.smoothAmount(at:context.date,snapshot:app.now)
                Text(cash(amount,3)).contentTransition(.numericText(value:amount))
                    .animation(reduce ? nil:.easeOut(duration:0.085),value:amount)
            }
        } else {
            Text(p.display(app.mode,hidden:app.hidden))
        }
    }
}
