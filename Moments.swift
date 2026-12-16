import SwiftUI

struct MomentRow:View {
    @Environment(\.panelPalette) private var palette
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
                    if app.live && app.moving && !pay.onBreak { ActivityMark(kind:m.kind) }
                    VStack(alignment:.leading,spacing:3) {
                        Text(m.kind.rawValue.daymintLocalized+"  ·  "+duration(secs)+(pay.onBreak ? dm("  暂停"):"")).bold()
                        if !app.hidden {
                            if extra {
                                Text(cash(pay.rate*3600)+" → "+cash(pay.effectiveRate(extra:full))+dm(" / 时  ")+String(format:"−%.1f%%",100*Double(full)/Double(pay.total+full)))
                                    .foregroundStyle(adaptive(0xad3824,0xffaa83))
                            } else {
                                let cost = Double(app.life.people)*app.life.hourly*Double(secs)/3600
                                Text(dm("已赚 ")+cash(Double(secs)*pay.rate)+(m.kind == .meeting && app.life.hourly > 0 ? dm(" · 团队约 ")+cash(cost):dm(" · 已计入今日")))
                            }
                        }
                    }.lineLimit(1).minimumScaleFactor(0.65)
                    Spacer(minLength:0)
                    Button(dm("结束"),action:app.finish).buttonStyle(.plain).padding(.horizontal,12).padding(.vertical,7).background(palette.moss,in:Capsule()).foregroundStyle(palette.paper)
                }
            } else if let result = app.result {
                HStack {
                    if !app.hidden, let entry = app.books[dateKey(app.now)]?.entries.last {
                        Icon(symbol:"receipt",hint:dm("查看小票")){ app.receipt(entry) }
                    }
                    Text(result).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.65)
                    Spacer()
                    Icon(symbol:"xmark",hint:dm("关闭小结")){ app.result = nil }
                }
            } else if pay.state == "已下班" {
                HStack {
                    Text(dm("今天的收入已封顶"))
                    Spacer()
                    Button(dm("开始无偿加班计时")){ app.begin(.extra) }.buttonStyle(.plain).bold()
                }
            } else if pay.state == "休息日" {
                HStack {
                    Text(dm("今天休息，慢慢来"))
                    Spacer()
                    Button(dm("今天补班")){ app.workToday() }.buttonStyle(.plain).bold()
                }
            } else {
                HStack(spacing:9) {
                    ForEach([Activity.meeting,.breakTime,.relax],id:\.self) { kind in
                        Button { app.begin(kind) } label:{
                            Label(kind.rawValue.daymintLocalized,systemImage:kind.icon).frame(maxWidth:.infinity).frame(height:31)
                                .background(palette.moss.opacity(0.085),in:Capsule())
                        }.buttonStyle(.plain).help(pay.state == "计薪中" ? activityHint(kind) : dm("计薪时段才可开始"))
                        .disabled(pay.state != "计薪中")
                    }
                }
            }
        }.frame(height:39).font(.system(size:12).monospacedDigit()).foregroundStyle(palette.moss)
    }

    private func activityHint(_ kind:Activity) -> String {
        switch kind {
        case .meeting: return dm("记录会议时间")
        case .breakTime: return dm("记录刷手机、看网页等片刻闲暇")
        case .relax: return dm("记录闭眼、发呆等短暂休息")
        case .extra: return dm("记录无偿加班时间")
        }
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
                    .animation(reduce || !app.effects.rolling ? nil:.easeOut(duration:0.085),value:amount)
            }
        } else {
            let text = p.display(app.mode,hidden:app.hidden)
            Text(text)
                .contentTransition(.numericText(countsDown:app.mode == .time))
                .animation(!reduce && app.effects.rolling && app.live && !app.hidden ? .easeOut(duration:0.23) : nil,value:text)
        }
    }
}
