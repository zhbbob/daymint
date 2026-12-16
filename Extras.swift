import SwiftUI

struct SectionTitle:View {
    let name:String
    let back:()->Void
    var body:some View {
        HStack {
            Icon(symbol:"chevron.left",hint:dm("返回上一页"),action:back)
            Text(name).font(.title2.bold())
            Spacer()
        }
    }
}
struct Primary:View {
    @Environment(\.panelPalette) private var palette
    let title:String
    var enabled = true
    let action:()->Void
    var body:some View {
        Button(action:action) {
            Text(title).font(.headline).frame(maxWidth:.infinity).padding(.vertical,12)
                .background(palette.moss,in:RoundedRectangle(cornerRadius:11)).foregroundStyle(palette.paper)
        }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(!enabled).opacity(enabled ? 1:0.45)
    }
}
struct Schedule:View {
    @Environment(\.panelPalette) private var palette
    let app:Controller
    @State var draft:Plan
    let date:Date
    let cols = Array(repeating:GridItem(.fixed(38),spacing:5),count:7)
    var body:some View {
        let p = draft.value(date)
        let m = p.month
        VStack(alignment:.leading,spacing:15) {
            SectionTitle(name:dm("{} 月排班", m.number),back:app.back)
            HStack {
                Text(dm("{} 个工作日", m.count)).bold()
                Spacer()
                if !app.hidden { Text(dm("预计 ")+cash(p.projected)).monospacedDigit() }
            }.foregroundStyle(palette.moss)
            LazyVGrid(columns:cols,spacing:6) {
                ForEach([dm("一"),dm("二"),dm("三"),dm("四"),dm("五"),dm("六"),dm("日")],id:\.self) { Text($0).font(.caption).foregroundStyle(palette.moss) }
                ForEach(0..<m.offset,id:\.self) { _ in Color.clear.frame(height:35) }
                ForEach(m.shifts,id:\.day) { shift in
                    Button { draft.change(shift.day,in:m) } label:{
                        Text("\(shift.day)").font(.system(size:13,weight:.medium,design:.rounded))
                            .frame(width:35,height:35)
                            .foregroundStyle(shift.work ? palette.paper:palette.ink)
                            .background(shift.work ? palette.moss:palette.ink.opacity(0.055),in:Circle())
                            .overlay(Circle().stroke(shift.day == m.today ? Color.orange:.clear,lineWidth:1.5))
                            .overlay(alignment:.bottom) {
                                if shift.override != nil { Circle().fill(Color.orange).frame(width:4,height:4).padding(.bottom,4) }
                            }
                    }.buttonStyle(.plain).accessibilityLabel(dm("{} 日，", shift.day)+(shift.work ? dm("上班"):dm("休息")))
                }
            }
            HStack {
                Text(dm("实心上班 · 浅色休息 · 橙圈今天"))
                Spacer()
                Button(dm("恢复本月")) { draft.overrides = draft.overrides?.filter { !$0.key.hasPrefix(m.key) } }.buttonStyle(.plain).foregroundStyle(palette.moss).bold()
            }.font(.caption)
            Text(draft.hourly ? dm("点日期切换上班或休息。保存后按新的工作日数重算本月收入。") : dm("点日期切换上班或休息。月薪按调整后的工作日均分，本月累计会随之变化。"))
                .font(.callout).foregroundStyle(palette.moss).fixedSize(horizontal:false,vertical:true)
            Primary(title:dm("保存排班")) { app.save(draft) }
        }.padding(22).frame(width:344).foregroundStyle(palette.ink).background(palette.paper)
    }
}
