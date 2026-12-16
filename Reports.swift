import SwiftUI
import UniformTypeIdentifiers

struct Line:View {
    @Environment(\.panelPalette) private var palette
    let label:String, value:String
    init(_ label:String,_ value:String) { self.label = label; self.value = value }
    var body:some View {
        HStack {
            Text(label).foregroundStyle(palette.moss)
            Spacer()
            Text(value).monospacedDigit().fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.65)
        }.font(.callout)
    }
}
struct Receipt:View {
    @Environment(\.panelPalette) private var palette
    let entry:Entry
    let safe:Bool
    var complete = true
    var body:some View {
        let e = entry
        VStack(spacing:13) {
            HStack {
                Label(dm("日进"),systemImage:"sun.horizon.fill").font(.headline)
                Spacer()
                Text(dateKey(e.start)).monospacedDigit()
            }.foregroundStyle(palette.moss)
            rule
            Text(e.kind.rawValue.daymintLocalized+dm(" · 计时小票")).font(.headline)
            Text(safe || e.kind == .extra ? duration(complete ? e.seconds : 0) : cash(complete ? e.amount : 0))
                .contentTransition(.numericText())
                .font(.system(size:34,weight:.medium,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            if !safe && e.kind != .extra { Line(dm("折合"),e.unit+String(format:" %.2f",e.amount/e.price)) }
            Line(dm("起止时间"),hm(e.start)+" – "+hm(e.end))
            Line(e.kind == .extra ? dm("加班时长"):dm("计薪时长"),duration(e.seconds))
            if !safe && e.kind == .meeting && e.hourly > 0 {
                Line(dm("团队估算 · {} 人", e.people),cash(e.team))
            }
            rule
            Text(e.kind == .meeting ? dm("会散了，结论可以明天再看。") : e.kind == .extra ? dm("电脑也想早点回家。"):dm("歇一会儿，也算今天的收获。")).font(.callout).foregroundStyle(palette.moss)
            HStack(spacing:2) {
                ForEach(0..<49,id:\.self){ i in Rectangle().fill(palette.ink.opacity(0.72)).frame(width:CGFloat(1+(i*i+e.seconds)%4),height:17) }
            }.opacity(complete ? 1:0).accessibilityHidden(true)
        }.padding(20).frame(width:296).foregroundStyle(palette.ink).background(palette.paper)
    }
    var rule:some View { Path { p in p.move(to:.zero); p.addLine(to:.init(x:256,y:0)) }.stroke(palette.moss.opacity(0.45),style:.init(lineWidth:1,dash:[4,4])).frame(height:1) }
}
@MainActor func receiptPNG(_ e:Entry,safe:Bool)->Data? {
    let renderer = ImageRenderer(content:Receipt(entry:e,safe:safe).fixedSize().environment(\.colorScheme,.light))
    renderer.scale = 3
    guard let cg = renderer.cgImage else { return nil }
    return NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
}
struct ReceiptPage:View {
    @Environment(\.panelPalette) private var palette
    let app:Controller, entry:Entry
    var printing = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var revealed = false
    @State private var complete = false
    @State var safe = true
    @State var status = ""
    var body:some View {
        let animate = printing && !reduce
        VStack(spacing:13) {
            SectionTitle(name:dm("本次小结"),back:app.back)
            if entry.kind != .extra {
                Text(dm("个人收益 ")+cash(!animate || complete ? entry.amount:0)+dm(" · 已计入今日")).contentTransition(.numericText()).font(.callout).foregroundStyle(palette.moss)
            }
            Receipt(entry:entry,safe:safe,complete:!animate || complete)
                .mask(alignment:.top) {
                    Rectangle().scaleEffect(x:1,y:!animate || revealed ? 1 : 0,anchor:.top)
                }
                .clipShape(RoundedRectangle(cornerRadius:13)).shadow(color:.black.opacity(0.10),radius:6,y:3)
            HStack {
                Toggle(dm("隐藏小票金额"),isOn:$safe)
                Spacer()
                Button(dm("复制")){ export(false) }
                Button(dm("存为 PNG")){ export(true) }
            }
            Text(status.isEmpty ? dm("仅导出上方票面，隐藏金额时同时移除换算和团队成本。"):status).font(.caption).foregroundStyle(palette.moss).fixedSize(horizontal:false,vertical:true)
        }.padding(20).frame(width:344).background(palette.paper).foregroundStyle(palette.ink).tint(palette.moss)
        .task {
            guard animate && !complete else { return }
            withAnimation(.easeOut(duration:0.4)) { revealed = true }
            try? await Task.sleep(for:.milliseconds(405))
            guard !Task.isCancelled && !complete else { return }
            withAnimation(.easeOut(duration:0.46)) { complete = true }
        }
        .simultaneousGesture(TapGesture().onEnded {
            revealed = true
            complete = true
        })
    }
    func export(_ save:Bool) {
        guard !app.hidden, let data = receiptPNG(entry,safe:safe) else { status = dm("生成失败"); return }
        if !save {
            NSPasteboard.general.clearContents()
            status = NSPasteboard.general.setData(data,forType:.png) ? dm("小票已复制"):dm("复制失败")
            return
        }
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.png]
        dialog.nameFieldStringValue = dm("日进-")+dateKey(entry.start)+"-"+hm(entry.start).replacingOccurrences(of:":",with:"")+".png"
        app.pop.behavior = .applicationDefined
        defer { app.pop.behavior = .transient }
        if dialog.runModal() == .OK, let url = dialog.url {
            do { try data.write(to:url,options:.atomic); status = dm("已保存 ")+url.lastPathComponent }
            catch { status = error.localizedDescription }
        }
    }
}
struct Reports:View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app:Controller
    @State var tab:Int
    @State var day:String
    var keys:[String] { app.books.keys.sorted() }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            SectionTitle(name:dm("日进手记"),back:app.back)
            Picker("",selection:$tab) {
                Text(dm("日结")).tag(0)
                Text(dm("年度")).tag(1)
                Text(dm("小票")).tag(2)
            }.pickerStyle(.segmented).labelsHidden()
            if tab == 1 {
                annual
            } else {
                Picker(dm("日期"),selection:$day) { ForEach(keys.reversed(),id:\.self){ Text($0) } }
                if let b = app.books[day] {
                    if tab == 0 { daily(b) }
                    else { tickets(b.entries) }
                }
            }
            Spacer(minLength:0)
            Divider()
            Text(dm("只汇总本机有记录的日期。收入按排班估算，活动仅含已结束计时，未记录不代表未发生。")).font(.caption).foregroundStyle(palette.moss).fixedSize(horizontal:false,vertical:true)
        }.padding(21).frame(width:344,height:510).background(palette.paper).foregroundStyle(palette.ink).tint(palette.moss)
    }
    func tickets(_ entries:[Entry])->some View {
        ScrollView {
            VStack(spacing:12) {
                if entries.isEmpty {
                    Image(systemName:"receipt").font(.largeTitle).padding(.top,70)
                    Text(dm("当天还没有小票"))
                    Text(dm("结束一次计时后，就能在这里找到它。")).font(.caption)
                }
                ForEach(entries.reversed()) { e in
                    Button { app.receipt(e) } label:{
                        HStack {
                            Image(systemName:e.kind.icon).frame(width:23)
                            Text(e.kind.rawValue.daymintLocalized)
                            Spacer()
                            Text(hm(e.start)+" · "+duration(e.seconds)).monospacedDigit()
                            Image(systemName:"chevron.right")
                        }.padding(12).background(palette.moss.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
                    }.buttonStyle(.plain)
                }
            }.frame(maxWidth:.infinity)
        }
    }
    func daily(_ b:DayBook)->some View {
        let current = day == dateKey(app.now)
        let p = app.plan.value(app.now)
        let earnings = current ? p.earned:b.daily
        return Group {
            Text(cash(earnings)).font(.system(size:34,weight:.medium,design:.rounded)).lineLimit(1).minimumScaleFactor(0.5)
            Line(current ? dm("截至现在 · 计薪"):dm("排班时长"),duration(current ? p.elapsed:b.scheduled))
            Divider()
            ForEach(Activity.allCases,id:\.self){ kind in Line(kind.rawValue.daymintLocalized,duration(b.seconds(kind))) }
            Line(dm("带薪休息收益"),cash(b.paidRest))
            Line(dm("会议收益"),cash(b.paidMeetings))
            if current && b.scheduled > 0 {
                Line(dm("预计净时薪"),cash(app.life.netHourly(p,extra:b.seconds(.extra))))
            }
        }
    }
    var annual:some View {
        let year = String(day.prefix(4))
        let list = keys.filter{$0.hasPrefix(year)}.compactMap { app.books[$0] }
        let items = list.flatMap(\.entries)
        let meetings = items.filter{$0.kind == .meeting}
        let today = dateKey(app.now)
        let years = Array(Set(keys.map { String($0.prefix(4)) })).sorted()
        let amount = list.reduce(0.0){ $0+($1.id == today ? app.plan.value(app.now).earned:$1.daily) }
        return Group {
            Picker(dm("年份"),selection:Binding(get:{year},set:{ y in day = keys.last(where:{$0.hasPrefix(y)}) ?? day })) { ForEach(years,id:\.self){ Text($0) } }
            Text(cash(amount)).font(.system(size:33,weight:.medium,design:.rounded)).lineLimit(1).minimumScaleFactor(0.5)
            Line(dm("有记录的排班日"),dm("{} 天", list.filter{$0.scheduled>0}.count))
            Divider()
            Line(dm("会议 · {} 场", meetings.count),duration(meetings.reduce(0){$0+$1.seconds}))
            Line(dm("会议收益"),cash(list.reduce(0){$0+$1.paidMeetings}))
            Line(dm("摸鱼与放空"),duration(list.reduce(0){$0+$1.seconds(.breakTime)+$1.seconds(.relax)}))
            Line(dm("带薪休息收益"),cash(list.reduce(0){$0+$1.paidRest}))
            Line(dm("无偿加班"),duration(list.reduce(0){$0+$1.seconds(.extra)}))
            if let longest = items.filter({$0.kind == .breakTime}).max(by:{$0.seconds<$1.seconds}) {
                Line(dm("最长摸鱼 · ")+dateKey(longest.start),duration(longest.seconds))
            }
        }
    }
}
