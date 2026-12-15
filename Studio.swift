import Sparkle
import SwiftUI

struct Studio:View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app:Controller
    @State var page:Int
    @State var draft:Lifestyle
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            SectionTitle(name:["面板外观","日常","时薪与会议"][page],back:app.back)
            if page == 0 { scenery }
            if page == 1 { routine }
            if page == 2 { money }
        }.padding(21).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
        .onChange(of:draft) { _,d in app.updateLife(d) }
    }
    var scenery:some View {
        Group {
            Picker("面板配色",selection:Binding(get:{ draft.palette ?? .graphite },set:{ draft.palette = $0 })) {
                ForEach(PanelPalette.allCases,id:\.self){ Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            Picker("明暗",selection:$draft.light) { ForEach(Light.allCases,id:\.self){Text($0.rawValue)} }
        }
    }
    var routine:some View {
        Group {
            Picker("语气",selection:$draft.voice) { ForEach(Voice.allCases,id:\.self){Text($0.rawValue)} }.pickerStyle(.segmented)
            Divider()
            Picker("每月发薪",selection:$draft.payday) {
                Text("不显示").tag(0)
                ForEach(1...31,id:\.self){ Text("\($0) 日") }
            }
            if draft.payday > 0 {
                Picker("遇到周末",selection:$draft.adjust) { ForEach(ShiftPay.allCases,id:\.self){Text($0.rawValue)} }
                Text("短月取最后一天，只按周末调整。").font(.caption).foregroundStyle(palette.moss)
            }
            if let o = app.outlook {
                Text(o.breakText+"  ·  "+o.paydayText).font(.callout.bold()).foregroundStyle(palette.moss)
                if let n = o.untilPay, n > 0 { Text("发薪日前还有 \(o.shiftsToPay) 个班次，含今天未完成的班次。").font(.caption) }
            }
        }
    }
    var money:some View {
        let p = app.plan.value(app.now)
        let running = app.moment.flatMap { $0.kind == .extra ? $0.seconds(app.plan,until:app.now):0 } ?? 0
        let overtime = (app.books[dateKey(app.now)]?.seconds(.extra) ?? 0)+running
        return Group {
            number("往返通勤（分钟）",value:$draft.commute)
            number("每日必要开销（元）",value:$draft.costs)
            if p.state != "休息日" {
                VStack(alignment:.leading,spacing:8) {
                    Text("预计净时薪  "+cash(draft.netHourly(p,extra:overtime))+" / 时").font(.headline)
                    Text("日薪 "+cash(p.daily)+"，已记录加班 "+duration(overtime))
                    Text(p.earned >= draft.costs ? "今天已回本":"距回本还差 "+cash(draft.costs-p.earned))
                }.font(.caption).foregroundStyle(palette.moss)
            }
            Text("日薪扣除开销后，除以排班、通勤和已计加班总时长。").font(.caption)
            Divider()
            Stepper("参会人数（含自己）  \(draft.people)",value:$draft.people,in:1...999)
            number("人均时薪（元）",value:$draft.hourly)
            Text("人均时薪填 0 可关闭会议成本估算。结束时保存本场参数，修改不影响过往记录。").font(.caption).foregroundStyle(palette.moss)
        }
    }
    func number(_ label:String,value:Binding<Double>)->some View {
        HStack { Text(label); Spacer(); TextField("0",value:Binding(get:{value.wrappedValue},set:{ value.wrappedValue = min(9999999,max(0,$0)) }),format:.number.precision(.fractionLength(0...2))).frame(width:92).multilineTextAlignment(.trailing) }
    }
    func number(_ label:String,value:Binding<Int>)->some View {
        HStack { Text(label); Spacer(); TextField("0",value:Binding(get:{value.wrappedValue},set:{ value.wrappedValue = min(1440,max(0,$0)) }),format:.number).frame(width:92).multilineTextAlignment(.trailing) }
    }
}

struct SettingsHome: View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app: Controller
    var body: some View {
        VStack(alignment:.leading,spacing:4) {
            SectionTitle(name:"设置",back:app.back)
            row("薪资与工时","clock",app.edit)
            row("本月排班","calendar",app.schedule)
            Divider()
            row("菜单栏与硬通货","menubar.rectangle",app.options)
            row("面板外观","paintpalette"){ app.studio(0) }
            row("动效与声音","waveform"){ app.present(EffectsPage(app:app)) }
            row("日常与发薪","bell"){ app.studio(1) }
            row("时薪与会议","person.2"){ app.studio(2) }
            Divider()
            Toggle("桌面悬浮窗",isOn:Binding(get:{app.pinned},set:{_ in app.pin()}))
            row("关于日进与更新","info.circle"){ app.present(About(app:app)) }
            Button { NSApp.terminate(nil) } label:{ Label("退出日进",systemImage:"power") }
                .buttonStyle(.plain).padding(.vertical,6)
        }.padding(20).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
    }
    func row(_ label:String,_ icon:String,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            HStack { Label(label,systemImage:icon); Spacer(); Image(systemName:"chevron.right").font(.caption) }
                .padding(.vertical,6).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct About: View {
    @Environment(\.panelPalette) private var palette
    let app: Controller
    @State private var automatic = false
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            SectionTitle(name:"关于日进",back:app.back)
            HStack {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:48,height:48)
                VStack(alignment:.leading) {
                    Text("日进").font(.headline)
                    Text("版本 " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "1.2")).font(.caption)
                }
                Spacer()
                Link("产品官网 ↗",destination:URL(string:"https://daymint.huib.in/")!)
            }
            Divider()
            if app.homebrewManaged {
                Text("通过 Homebrew 安装").font(.callout)
                Text("brew upgrade daymint").font(.system(.caption,design:.monospaced)).textSelection(.enabled)
            } else {
                Button { app.pop.performClose(nil); app.updates.checkForUpdates(nil) } label:{
                    Label("检查更新…",systemImage:"arrow.clockwise")
                }
                Toggle("自动检查并下载更新",isOn:Binding(get:{automatic},set:{ enabled in
                    automatic = enabled
                    app.updates.updater.automaticallyChecksForUpdates = enabled
                    app.updates.updater.automaticallyDownloadsUpdates = enabled
                }))
            }
        }.padding(20).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
        .onAppear {
            guard !app.homebrewManaged else { return }
            automatic = app.updates.updater.automaticallyChecksForUpdates && app.updates.updater.automaticallyDownloadsUpdates
        }
    }
}
