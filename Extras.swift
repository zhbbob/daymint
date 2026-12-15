import SwiftUI

struct SectionTitle:View {
    let name:String
    let close:()->Void
    var body:some View {
        HStack {
            Text(name).font(.title2.bold())
            Spacer()
            Icon(symbol:"xmark",hint:"取消",action:close)
        }
    }
}
struct Primary:View {
    let title:String
    var enabled = true
    let action:()->Void
    var body:some View {
        Button(action:action) {
            Text(title).font(.headline).frame(maxWidth:.infinity).padding(.vertical,12)
                .background(moss,in:RoundedRectangle(cornerRadius:11)).foregroundStyle(paper)
        }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(!enabled).opacity(enabled ? 1:0.45)
    }
}
struct Schedule:View {
    let app:Controller
    @State var draft:Plan
    let date:Date
    let cols = Array(repeating:GridItem(.fixed(38),spacing:5),count:7)
    var body:some View {
        let p = draft.value(date)
        let m = p.month
        VStack(alignment:.leading,spacing:15) {
            SectionTitle(name:"\(m.number) 月排班",close:app.home)
            HStack {
                Text("\(m.count) 个工作日").bold()
                Spacer()
                if !app.hidden { Text("预计 "+cash(p.projected)).monospacedDigit() }
            }.foregroundStyle(moss)
            LazyVGrid(columns:cols,spacing:6) {
                ForEach(["一","二","三","四","五","六","日"],id:\.self) { Text($0).font(.caption).foregroundStyle(moss) }
                ForEach(0..<m.offset,id:\.self) { _ in Color.clear.frame(height:35) }
                ForEach(m.shifts,id:\.day) { shift in
                    Button { draft.change(shift.day,in:m) } label:{
                        Text("\(shift.day)").font(.system(size:13,weight:.medium,design:.rounded))
                            .frame(width:35,height:35)
                            .foregroundStyle(shift.work ? paper:ink)
                            .background(shift.work ? moss:ink.opacity(0.055),in:Circle())
                            .overlay(Circle().stroke(shift.day == m.today ? Color.orange:.clear,lineWidth:1.5))
                            .overlay(alignment:.bottom) {
                                if shift.override != nil { Circle().fill(Color.orange).frame(width:4,height:4).padding(.bottom,4) }
                            }
                    }.buttonStyle(.plain).accessibilityLabel("\(shift.day) 日，"+(shift.work ? "上班":"休息"))
                }
            }
            HStack {
                Text("绿色上班 · 浅色休息 · 橙圈今天")
                Spacer()
                Button("恢复本月") { draft.overrides = draft.overrides?.filter { !$0.key.hasPrefix(m.key) } }.buttonStyle(.plain).foregroundStyle(moss).bold()
            }.font(.caption)
            Text(draft.hourly ? "点日期切换上班或休息。保存后按新的工作日数重算本月收入。" : "点日期切换上班或休息。月薪按调整后的工作日均分，本月累计会随之变化。")
                .font(.callout).foregroundStyle(moss).fixedSize(horizontal:false,vertical:true)
            Primary(title:"保存排班") { app.save(draft) }
        }.padding(22).frame(width:344).foregroundStyle(ink).background(paper)
    }
}
