import SwiftUI

struct BarOptions:View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app:Controller

    private func seconds(_ lower:Bool) -> Binding<Int> {
        Binding(get:{
            let range = app.format.interval
            return lower ? range.lowerBound : range.upperBound
        },set:{ value in
            var draft = app.format
            draft.minSeconds = lower ? value : min(draft.interval.lowerBound,value)
            draft.maxSeconds = lower ? max(draft.interval.upperBound,value) : value
            app.applyFormat(draft)
        })
    }

    private func description(_ style:BarStyle)->String {
        switch style {
        case .normal: return dm("跟随面板 · 每秒更新")
        case .batch: return dm("按间隔更新金额")
        case .speed: return "↑ 248.6 KB/s"
        case .energy: return "⚡︎ 64.2%"
        }
    }

    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            SectionTitle(name:dm("菜单栏与硬通货"),back:app.back)
            VStack(spacing:2) {
                ForEach(BarStyle.allCases,id:\.self) { style in
                    let selected = app.format.style == style
                    if style == .speed { Divider().padding(.vertical,3) }
                    Button {
                        var draft = app.format
                        draft.style = style
                        app.applyFormat(draft)
                    } label:{
                        HStack(spacing:6) {
                            Image(systemName:selected ? "checkmark.circle.fill":"circle")
                            Text(style.title).fontWeight(.medium)
                            Spacer(minLength:0)
                            Text(description(style)).font(.caption).foregroundStyle(palette.moss)
                        }.padding(.horizontal,8).frame(height:31)
                        .background(selected ? palette.moss.opacity(0.09):.clear,in:RoundedRectangle(cornerRadius:8))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected:[])
                }
            }
            if app.format.style == .batch {
                let interval = app.format.interval
                HStack {
                    Stepper(dm("最短 {} 秒", interval.lowerBound),value:seconds(true),in:3...120)
                    Spacer()
                    Stepper(dm("最长 {} 秒", interval.upperBound),value:seconds(false),in:3...120)
                }
                Text(interval.lowerBound == interval.upperBound ? dm("按固定间隔入账") : dm("每次随机选择间隔，按实际计薪时间结算"))
                    .font(.caption).foregroundStyle(palette.moss)
            }
            Toggle(dm("菜单栏显示金色增量"),isOn:Binding(get:{app.format.showsGain != false},set:app.setShowsGain))
                .disabled(app.disguised)
            Toggle(dm("面板流畅刷新"),isOn:Binding(get:{app.format.fast},set:{ value in
                var draft = app.format
                draft.fast = value
                app.applyFormat(draft)
            }))
            Divider()
            Button(action:app.goods) {
                HStack {
                    Text(dm("硬通货提醒"))
                    Spacer()
                    Text(app.format.tracked.isEmpty ? dm("未开启") : dm("已选 {} 项", app.format.tracked.count)).foregroundStyle(palette.moss)
                    Image(systemName:"chevron.right").font(.caption)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.padding(20).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
    }
}

struct GoodsPage:View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app:Controller

    var body:some View {
        let pay = app.plan.value(app.now)
        let today = pay.earned
        let month = pay.daily*Double(pay.month.completed)+today
        VStack(alignment:.leading,spacing:10) {
            HStack {
                SectionTitle(name:dm("硬通货详情"),back:app.back)
                Icon(symbol:"plus",hint:dm("添加自定义硬通货")) {
                    app.present(GoodEditor(app:app,item:nil))
                }
            }
            Picker(dm("达成提醒"),selection:Binding(get:{app.format.monthlyGoods == true},set:{ monthly in
                var draft = app.format
                draft.monthlyGoods = monthly
                app.applyFormat(draft)
            })) {
                Text(dm("按今日")).tag(false)
                Text(dm("按本月")).tag(true)
            }.pickerStyle(.segmented)
            HStack(spacing:6) {
                Text(dm("提醒 · 可多选"))
                Spacer()
                Text(dm("今日")).frame(width:64,alignment:.trailing)
                Text(dm("本月")).frame(width:70,alignment:.trailing)
                Color.clear.frame(width:28,height:1)
            }.font(.caption).foregroundStyle(palette.moss)
            ScrollView {
                LazyVStack(spacing:3) {
                    ForEach(app.format.catalog) { item in
                        row(item,today:today,month:month)
                    }
                }
            }.frame(height:222)
            Divider()
            let total = app.format.monthlyGoods == true ? month : today
            if let next = app.format.nextReminder(at:total) {
                HStack {
                    Text(dm("再赚 ") + cash(next.gap(total)) + dm(" 达成 ") + next.unit)
                    Spacer()
                    Button(dm("全部关闭")) {
                        var draft = app.format
                        draft.reminders = []
                        app.applyFormat(draft)
                    }.buttonStyle(.plain).foregroundStyle(palette.moss)
                }.font(.caption.monospacedDigit())
            } else {
                Text(dm("勾选后，每赚够一份就提醒，累计收入不扣减。")).font(.caption)
            }
        }.padding(20).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
    }

    private func row(_ item:Good,today:Double,month:Double)->some View {
        let selected = app.format.reminders?.contains(item.unit) == true
        return HStack(spacing:6) {
            Button {
                var draft = app.format
                draft.toggleReminder(item)
                app.applyFormat(draft)
            } label:{
                HStack(spacing:6) {
                    Image(systemName:selected ? "checkmark.circle.fill":"circle").foregroundStyle(palette.moss)
                    Text(item.unit).font(.title3).frame(width:21)
                    VStack(alignment:.leading,spacing:2) {
                        Text(item.localizedName).font(.callout.weight(.medium)).lineLimit(1).help(item.localizedName)
                        Text("¥"+String(format:"%.9g",item.price))
                            .font(.caption).foregroundStyle(palette.moss)
                    }
                    Spacer(minLength:0)
                    Text(item.quantity(today)).frame(width:64,alignment:.trailing)
                    Text(item.quantity(month)).frame(width:70,alignment:.trailing)
                }.padding(.leading,4).padding(.vertical,6).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected:[])
            Icon(symbol:"pencil",hint:dm("修改")+item.localizedName) { app.present(GoodEditor(app:app,item:item)) }
        }.font(.callout.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.65)
        .background(selected ? palette.moss.opacity(0.1):.clear,in:RoundedRectangle(cornerRadius:8))
    }
}

struct GoodEditor:View {
    @Environment(\.panelPalette) private var palette
    let app:Controller
    let item:Good?
    @State var unit:String
    @State var name:String
    @State var price:String

    init(app:Controller,item:Good?) {
        self.app = app
        self.item = item
        _unit = State(initialValue:item?.unit ?? "")
        _name = State(initialValue:item?.localizedName ?? "")
        _price = State(initialValue:item.map { String(format:"%.9g",$0.price) } ?? "")
    }

    var body:some View {
        let value = Double(price) ?? 0
        let duplicate = app.format.occupied(unit,except:item?.unit)
        let label = name.trimmingCharacters(in:.whitespacesAndNewlines)
        let valid = unit.count == 1 && !unit.contains(where:\.isWhitespace) && !duplicate && !label.isEmpty && (0.01...9999999).contains(value)
        VStack(alignment:.leading,spacing:15) {
            SectionTitle(name:item == nil ? dm("添加硬通货"):dm("编辑硬通货"),back:app.back)
            Grid(alignment:.leading,horizontalSpacing:14,verticalSpacing:14) {
                GridRow { Text(dm("图标")); TextField(dm("一个符号或 Emoji"),text:$unit) }
                GridRow { Text(dm("名称")); TextField(dm("硬通货名称"),text:$name) }
                GridRow { Text(dm("单价")); TextField(dm("人民币（元）"),text:$price) }
            }.textFieldStyle(.roundedBorder)
            if duplicate { Text(dm("这个图标已被使用，请换一个。")).font(.caption).foregroundStyle(.red) }
            Primary(title:dm("保存"),enabled:valid) {
                var draft = app.format
                let savedName = item.flatMap { $0.localizedName == label ? $0.name : nil } ?? label
                let changed = Good(unit,savedName,value)
                if let item {
                    guard draft.replace(item.unit,with:changed) else { return }
                } else {
                    draft.toggleReminder(changed)
                }
                app.applyFormat(draft)
                app.back()
            }
        }.padding(20).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
    }
}
