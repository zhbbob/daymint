import Foundation

struct Plan: Codable {
    var salary = ""
    var hourly = false
    var days = Set(2...6)
    var start = 540, end = 1080, lunch = 720, back = 780
    var rest = true
    struct Dinner: Codable {
        var enabled = false
        var start = 1080
        var end = 1140
    }
    var dinner: Dinner?
    private var breaks: [(name: String, start: Int, end: Int)] {
        var periods: [(String, Int, Int)] = []
        if rest { periods.append(("午休中", lunch, back)) }
        if let dinner, dinner.enabled { periods.append(("晚餐休息中", dinner.start, dinner.end)) }
        return periods
    }
    // Optional for compatibility with 1.0 preferences.
    var overrides: [String:Bool]?
    var wish:String?
    var target:Double?
    func month(_ date:Date, calendar c:Calendar = .current) -> Month {
        let parts = c.dateComponents([.year,.month,.day],from:date)
        let first = c.date(from:c.dateComponents([.year,.month],from:date))!
        let wd = c.component(.weekday,from:first)
        let key = String(format:"%04d-%02d-",parts.year!,parts.month!)
        let shifts = c.range(of:.day,in:.month,for:date)!.map { day in
            let regular = days.contains((wd+day-2)%7+1)
            return Shift(day:day, regular:regular, override:overrides?[key+String(day)])
        }
        return Month(key:key, number:parts.month!, today:parts.day!, offset:(wd+5)%7, shifts:shifts)
    }
    mutating func change(_ day:Int, in month:Month) {
        let shift = month.shifts[day-1]
        var map = overrides ?? [:]
        map[month.key+String(day)] = shift.work == shift.regular ? !shift.regular : nil
        overrides = map
    }
    var amount: Double { Double(salary.trimmingCharacters(in: .whitespaces).replacingOccurrences(of:",", with:"")) ?? 0 }
    var error: String? {
        if !(0.01...99999999).contains(amount) { return "请输入有效的人民币金额" }
        if days.isEmpty { return "至少选择一个工作日" }
        if start >= end { return "下班时间须晚于上班时间" }
        if rest && !(start < lunch && lunch < back && back < end) { return "午休须在班内，结束时间须晚于开始时间" }
        if let dinner, dinner.enabled {
            if !(start < dinner.start && dinner.start < dinner.end && dinner.end <= end) {
                return "晚餐休息须在班内，结束时间须晚于开始时间"
            }
            if rest && dinner.start < back { return "晚餐休息须排在午休之后" }
        }
        return nil
    }
    func value(_ date: Date, calendar c: Calendar = .current) -> Pay {
        let parts = c.dateComponents([.weekday,.hour,.minute,.second], from: date)
        let now = parts.hour! * 3600 + parts.minute! * 60 + parts.second!
        let m = month(date,calendar:c)
        let work = m.shifts[m.today-1].work
        let periods = breaks
        let pause = periods.first { $0.start*60 <= now && now < $0.end*60 }
        let total = (end - start - periods.reduce(0) { $0 + $1.end - $1.start }) * 60
        let restElapsed = periods.reduce(0) { $0 + min(max(now - $1.start*60, 0), ($1.end-$1.start)*60) }
        let elapsed = work ? min(max(now-start*60,0),(end-start)*60) - restElapsed : 0
        let count = m.count
        let daily = count == 0 ? 0 : hourly ? amount * Double(total)/3600 : amount/Double(count)
        let state = !work ? "休息日" : now < start*60 ? "未开工" : now >= end*60 ? "已下班" : pause?.name ?? "计薪中"
        let note: String
        if !work { note = "今天，安心休息" }
        else if now < start*60 { note = "\(clock(start)) 开始计薪" }
        else if now >= end*60 { note = "今天辛苦了" }
        else if let pause { note = clock(pause.end) + (pause.end == end ? " 下班" : " 继续计薪") }
        else { note = "距下班 " + duration(end*60-now) }
        return Pay(daily:daily, total:total, elapsed:elapsed, count:count, state:state, note:note, month:m, countdown:work ? duration(max(0,end*60-now)) : "休息日")
    }
}
struct Shift {
    let day:Int, regular:Bool, override:Bool?
    var work:Bool { override ?? regular }
}
struct Month {
    let key:String, number:Int, today:Int, offset:Int, shifts:[Shift]
    var count:Int { shifts.filter(\.work).count }
    var completed:Int { shifts.prefix(today-1).filter(\.work).count }
}
enum Mode:String, CaseIterable {
    case today = "今日已赚", month = "本月累计", time = "距下班"
}
struct Pay {
    var onBreak: Bool { state == "午休中" || state == "晚餐休息中" }
    let daily:Double, total:Int, elapsed:Int, count:Int, state:String, note:String
    let month:Month, countdown:String
    var monthly:Double { (daily*Double(month.completed)+earned).roundedToCents }
    var projected:Double { daily*Double(count) }
    var monthProgress:Double { count == 0 ? 0 : (Double(month.completed)+progress)/Double(count) }
    func display(_ mode:Mode, hidden:Bool, compact:Bool = false)->String {
        if mode == .time { return state == "已下班" ? state : countdown }
        if hidden { return compact ? "" : "¥ ••••" }
        return mode == .month ? cash(monthly) : cash(earned,compact && rate >= 0.01 ? 2:3)
    }
    var progress:Double { Double(elapsed)/Double(total) }
    var earned:Double { daily*progress }
    var rate:Double { daily/Double(total) }
}
func clock(_ m:Int)->String { String(format:"%02d:%02d",m/60,m%60) }
func duration(_ s:Int)->String { String(format:"%02d:%02d:%02d",s/3600,s/60%60,s%60) }
func cash(_ x:Double,_ digits:Int=2)->String { "¥"+String(format:"%.*f",digits,x) }

extension Double { var roundedToCents:Double { (self*100).rounded()/100 } }

enum BarStyle:String, Codable, CaseIterable {
    case normal = "跟随面板", batch = "间隔入账", speed = "网速外观", energy = "电量外观"
    var title:String {
        switch self {
        case .normal: return "实时滚动"
        default: return rawValue
        }
    }
}
struct Good:Identifiable, Codable {
    let unit:String
    let name:String
    var price:Double
    var id:String { unit }
    func multiples(_ amount:Double) -> Int { Int(floor(amount/price + 1e-9)) }
    func gap(_ amount:Double) -> Double { (Double(multiples(amount))+1)*price-amount }
    init(_ unit:String,_ name:String,_ price:Double) {
        self.unit = unit
        self.name = name
        self.price = price
    }
    static let presets = [
        Good("🪙","一元硬币",1), Good("💎","648 充值",648), Good("🚬","华子 · 包",65), Good("🎫","演唱会门票",1280),
        Good("☕️","咖啡",30), Good("🎮","3A 游戏",298), Good("🧱","乐高套装",499),
        Good("🎧","降噪耳机",1499), Good("✈️","往返机票",1800), Good("🏨","周末酒店",699),
        Good("🧋","奶茶",18), Good("🎬","电影票",45), Good("📱","旗舰手机",7999)
    ]
    func quantity(_ amount:Double) -> String {
        let ratio = amount / price
        if ratio > 0 && ratio < 0.01 { return "<0.01" }
        return String(format:"%.2f",floor(ratio*100+1e-9)/100)
    }
}
struct Format:Codable {
    var style = BarStyle.normal
    var unit = "☕️"
    var price = 30.0
    var fast = true
    var showsGain:Bool?
    var monthlyGoods:Bool?
    var reminders:Set<String>?

    static func restored(_ data:Data) -> Format? {
        let decoder = JSONDecoder()
        if let value = try? decoder.decode(Format.self,from:data) { return value }
        // Build 12 stored a single reminder as a menu bar style.
        guard var legacy = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              legacy["style"] as? String == "硬通货" else { return nil }
        legacy["style"] = BarStyle.normal.rawValue
        guard let migrated = try? JSONSerialization.data(withJSONObject:legacy),
              var value = try? decoder.decode(Format.self,from:migrated) else { return nil }
        value.reminders = [value.unit]
        return value
    }

    var tracked:[Good] {
        guard let reminders, !reminders.isEmpty else { return [] }
        return catalog.filter { reminders.contains($0.unit) }
    }
    mutating func toggleReminder(_ item:Good) {
        var enabled = reminders ?? []
        if !enabled.insert(item.unit).inserted {
            enabled.remove(item.unit)
        } else {
            select(item)
        }
        reminders = enabled
        if !enabled.contains(unit), let first = tracked.first { select(first) }
    }
    var minSeconds:Int?
    var maxSeconds:Int?
    var prices:[String:Double]?
    var custom: [String:String]?
    var interval:ClosedRange<Int> {
        let low = min(120,max(3,minSeconds ?? 5))
        return low...min(120,max(low,maxSeconds ?? 15))
    }
    // Older preferences used the symbol as the key for names and prices.
    // Keep the ordered records together once the user edits a symbol.
    var editedGoods:[Good]?
    var catalog:[Good] {
        if let editedGoods { return editedGoods }
        var items = Good.presets
        for (symbol,name) in (custom ?? [:]).sorted(by: { $0.key < $1.key }) {
            if let index = items.firstIndex(where: { $0.unit == symbol }) {
                items[index] = Good(symbol,name,prices?[symbol] ?? price)
            } else {
                items.append(Good(symbol,name,prices?[symbol] ?? price))
            }
        }
        if !items.contains(where: { $0.unit == unit }) { items.append(Good(unit,"自定义",price)) }
        for i in items.indices {
            let symbol = items[i].unit
            items[i].price = symbol == unit ? price : prices?[symbol] ?? items[i].price
        }
        return items
    }
    var selected: Good { catalog.first { $0.unit == unit } ?? Good(unit,"自定义",price) }
    func occupied(_ symbol:String, except original:String?) -> Bool {
        let key = symbol.replacingOccurrences(of:"\u{FE0F}",with:"")
        return catalog.contains { $0.unit != original && $0.unit.replacingOccurrences(of:"\u{FE0F}",with:"") == key }
    }

    @discardableResult mutating func replace(_ original:String,with item:Good) -> Bool {
        var items = catalog
        guard let index = items.firstIndex(where: { $0.unit == original }),
              !occupied(item.unit,except:original) else { return false }
        items[index] = item
        editedGoods = items
        prices = nil
        custom = nil
        if reminders?.remove(original) != nil { reminders?.insert(item.unit) }
        if unit == original { unit = item.unit; price = item.price }
        return true
    }

    mutating func select(_ item: Good) {
        var items = catalog
        if let index = items.firstIndex(where: { $0.unit == item.unit }) {
            items[index] = item
        } else {
            items.append(item)
        }
        editedGoods = items
        prices = nil
        custom = nil
        unit = item.unit
        price = item.price
    }
    func label(_ p:Pay, _ mode:Mode, hidden:Bool)->String {
        if hidden { return "" }
        switch style {
        case .normal: return p.display(mode,hidden:false,compact:true)
        case .batch: return cash(p.earned.roundedToCents)
        case .speed: return String(format:"↑ %.1f KB/s",p.earned)
        case .energy: return String(format:"⚡︎ %.1f%%",p.progress*100)
        }
    }
}
enum Activity:String, Codable, CaseIterable {
    case meeting = "开会", breakTime = "摸鱼", relax = "放空", extra = "无偿加班"
    var icon:String {
        switch self {
        case .meeting: return "person.2"
        case .breakTime: return "fish"
        case .relax: return "cup.and.saucer"
        case .extra: return "moon"
        }
    }
}
struct Moment:Codable {
    let kind:Activity
    let start:Date
    func seconds(_ plan:Plan, until now:Date, calendar c:Calendar = .current)->Int {
        let next = c.date(byAdding:.day,value:1,to:c.startOfDay(for:start))!
        let end = max(start,min(now,next.addingTimeInterval(-1)))
        let a = plan.value(start,calendar:c)
        let b = plan.value(end,calendar:c)
        if kind == .extra {
            let cutoff = c.startOfDay(for:start).addingTimeInterval(Double(plan.end*60))
            return b.state == "已下班" ? max(0,Int(min(next,now).timeIntervalSince(max(start,cutoff)))):0
        }
        return max(0,b.elapsed-a.elapsed)
    }
}
extension Pay {
    func effectiveRate(extra:Int)->Double { daily*3600/Double(total+max(0,extra)) }
    func smoothAmount(at date:Date, snapshot:Date)->Double {
        guard state == "计薪中" else { return earned }
        let dt = date.timeIntervalSinceReferenceDate - floor(snapshot.timeIntervalSinceReferenceDate)
        return earned + min(Double(total-elapsed),max(0,dt))*rate
    }
    func nextUnit(price:Double)->Int? {
        guard rate > 0, price > 0, state == "计薪中" || onBreak else { return nil }
        let target = (floor(earned/price+1e-10)+1)*price
        guard target <= daily+1e-9 else { return nil }
        return max(1,Int(ceil((target-earned)/rate-1e-8)))
    }
}

extension Pay {
    func aside(activity:Activity?,format:Format,hidden:Bool)->String {
        switch state {
        case "休息日": return "今天的待办，只有好好休息。"
        case "未开工": return "还没到点，先慢慢吃个早饭。"
        case "晚餐休息中": return "晚饭慢慢吃，饭后也歇一会儿。"
        case "午休中": return "午休暂停计薪，吃饭不用赶。"
        case "已下班": return activity == .extra ? "再坐一会儿，时薪可要打折了。" : "今天的工资已赚满，剩下的时间归你。"
        default: break
        }
        switch activity {
        case .meeting: return "这场会有没有结论，工资都有着落。"
        case .breakTime: return "鱼在游，工资也在走。"
        case .relax: return "脑袋放个假，工资照常走。"
        default: break
        }
        if progress >= 0.9375 { return "快到点了，别开新坑。" }
        if !hidden && format.unit.unicodeScalars.first?.value == 0x2615 && earned >= 3*format.price {
            return "已赚到 "+String(Int(earned/format.price))+" 杯咖啡，建议不要全部喝掉。"
        }
        if progress >= 0.75 { return "最后四分之一，留点力气给下班后。" }
        if progress >= 0.5 { return "过半了，离下班比离上班近了。" }
        return progress >= 0.25 ? "肩膀放松，工资照涨。" : "今天的第一笔，已经在路上了。"
    }
}

enum PanelPalette:String, CaseIterable,Codable {
    case sage = "青瓷", blue = "雾蓝", clay = "陶土", graphite = "石墨"
}
enum Light:String,CaseIterable,Codable {
    case system = "跟随系统", day = "浅色", night = "深色", auto = "随排班"
}
enum Voice:String,CaseIterable,Codable {
    case gentle = "温柔", friend = "嘴替", dry = "冷幽默"
}
enum ShiftPay:String,CaseIterable,Codable {
    case same = "当天", early = "周五提前", late = "周一顺延"
}
struct Lifestyle:Codable,Equatable {
    var palette:PanelPalette?
    var light = Light.system
    var voice = Voice.dry
    var celebrate = true
    var payday = 0, adjust = ShiftPay.same
    var commute = 0, costs = 0.0, people = 1, hourly = 0.0
    func netHourly(_ p:Pay, extra:Int)->Double {
        (p.daily-costs)*3600/Double(p.total+commute*60+extra)
    }
}
func dateKey(_ date:Date,_ c:Calendar = .current)->String {
    let a = c.dateComponents([.year,.month,.day],from:date)
    return String(format:"%04d-%02d-%02d",a.year!,a.month!,a.day!)
}
func hm(_ date:Date)->String {
    let c = Calendar.current
    return clock(c.component(.hour,from:date)*60+c.component(.minute,from:date))
}
struct Outlook {
    var untilPay:Int?
    var shiftsToPay = 0
    var shiftsToBreak = 0
    var restDays = 0
    var breakText:String {
        if restDays == 0 { return "近期没有排休" }
        return shiftsToBreak == 0 ? "休息 \(restDays) 天" : "再上 \(shiftsToBreak) 天，休 \(restDays) 天"
    }
    var paydayText:String {
        guard let days = untilPay else { return "未设发薪日" }
        return days == 0 ? "今天是发薪日" : "发薪还有 \(days) 天"
    }
    init(_ date:Date,_ plan:Plan,_ life:Lifestyle,_ c:Calendar = .current) {
        let today = c.startOfDay(for:date)
        let first = c.date(from:c.dateComponents([.year,.month],from:date))!
        if life.payday > 0 {
            for step in -1...2 {
                let base = c.date(byAdding:.month,value:step,to:first)!
                let day = min(c.range(of:.day,in:.month,for:base)!.count,life.payday)
                var payday = c.date(byAdding:.day,value:day-1,to:base)!
                let wd = c.component(.weekday,from:payday)
                if wd == 7 || wd == 1 {
                    let shift = life.adjust == .same ? 0 : life.adjust == .early ? (wd == 7 ? -1:-2) : (wd == 7 ? 2:1)
                    payday = c.date(byAdding:.day,value:shift,to:payday)!
                }
                if payday >= today {
                    untilPay = c.dateComponents([.day],from:today,to:payday).day
                    break
                }
            }
        }
        var found = false
        for i in 0..<70 {
            let d = c.date(byAdding:.day,value:i,to:today)!
            let key = c.dateComponents([.year,.month,.day],from:d)
            let id = String(format:"%04d-%02d-%d",key.year!,key.month!,key.day!)
            let working = plan.overrides?[id] ?? plan.days.contains(c.component(.weekday,from:d))
            if working && i == 0 && plan.value(date,calendar:c).state == "已下班" { continue }
            if working && i < (untilPay ?? 0) { shiftsToPay += 1 }
            if working && restDays > 0 { found = true }
            if !found {
                if working { shiftsToBreak += 1 } else { restDays += 1 }
            }
            if found && i >= (untilPay ?? 0) { break }
        }
    }
}
struct Entry:Codable,Identifiable {
    let start:Date, end:Date, kind:Activity, seconds:Int, amount:Double, people:Int, hourly:Double, unit:String, price:Double
    var id:Date { start }
    var team:Double { Double(people)*hourly*Double(seconds)/3600 }
    init(_ m:Moment,_ until:Date,_ plan:Plan,_ life:Lifestyle,_ format:Format) {
        start = m.start
        kind = m.kind
        let c = Calendar.current
        let midnight = c.startOfDay(for:start)
        let limit = m.kind == .extra ? c.date(byAdding:.day,value:1,to:midnight)! : c.date(bySettingHour:plan.end/60,minute:plan.end%60,second:0,of:midnight)!
        end = max(start,min(until,limit))
        seconds = m.seconds(plan,until:end)
        amount = kind == .extra ? 0:plan.value(start).rate*Double(seconds)
        people = life.people
        hourly = life.hourly
        unit = format.unit
        price = format.price
    }
}
struct DayBook:Codable,Identifiable {
    var id:String
    var daily:Double
    var scheduled:Int
    var entries:[Entry] = []
    func seconds(_ k:Activity)->Int { entries.filter{$0.kind == k}.reduce(0){$0+$1.seconds} }
    var paidRest:Double { entries.filter{$0.kind == .relax || $0.kind == .breakTime}.reduce(0){$0+$1.amount} }
    var paidMeetings:Double { entries.filter{$0.kind == .meeting}.reduce(0){$0+$1.amount} }
}
extension Pay {
    func milestone(since previous:Pay)->String? {
        if state == "已下班" && previous.state != state { return "下班啦，接下来的时间归你。" }
        if previous.monthly < 10000 && monthly >= 10000 { return "本月破万，万元户你好。" }
        for (n,line) in [(1314,"建议停止对公司的深情。"),(1024,"程序员快乐。"),(1000,"今天四位数了！"),(888,"八八八，今天发发发。"),(666,"今天这班上得很顺。"),(520,"今天也记得爱自己。"),(404,"工作热情未找到。"),(250,"两百五到手，数字而已。"),(100,"今天的第一张红票子。"),(52,"今天先爱自己一点。"),(6.66,"开局很顺。")] {
            if previous.earned < Double(n) && earned >= Double(n) { return line }
        }
        return nil
    }
    func phrase(_ voice:Voice,_ activity:Activity?,_ format:Format,_ hidden:Bool)->String {
        if voice == .dry { return aside(activity:activity,format:format,hidden:hidden) }
        let gentle = voice == .gentle
        if state == "休息日" { return gentle ? "今天不赶时间，慢慢来。" : "今天谁都别想叫我开会。" }
        if onBreak { return gentle ? "好好吃饭，眼睛也歇一歇。" : "先吃饱，再对齐。" }
        if state == "未开工" { return gentle ? "早上好，给自己一点时间。" : "人到了，工位还在开机。" }
        if state == "已下班" { return gentle ? "今天辛苦了，早点回家。" : "到点了，撤！" }
        if activity == .meeting { return gentle ? "开了这么久，喝口水吧。" : "这事能发条消息说吗？" }
        if activity != nil { return gentle ? "容许自己发一会儿呆。" : "我在给大脑清缓存。" }
        let index = min(3,Int(progress*4))
        return (gentle ? ["先做一件小事就好。","抬头看看窗外吧。","过半了，松松肩膀。","留一点精力给今晚。"] : ["今天拒绝空腹开会。","下个任务，想想吃什么。","过半了，胜利在望。","别接新活了，真的。"])[index]
    }
}

extension Pay {
    func randomLine(voice:Voice,activity:Activity?,excluding previous:String)->String {
        let situational:[String]
        switch state {
        case "午休中","晚餐休息中":
            situational = ["筷子拿稳，消息等会儿再回。","吃完再走，休息也在排班里。","给眼睛放个假，看看窗外。","这顿饭，慢慢吃。"]
        case "已下班" where activity == .extra:
            situational = ["加班计时开着，末班车可不等人。","留个明天的开头，今天就到这儿吧。","屏幕亮着，夜色也很好看。"]
        case "已下班","休息日":
            situational = ["电脑合上，书可以翻开了。","今晚的时间，请随意支配。","今天也给生活留个座位。","去散个步，路线随心情。"]
        case "未开工":
            situational = ["第一封邮件可以等早餐吃完。","先喝口水，再打开今天的待办。","开工之前，这几分钟归你。"]
        default:
            switch activity {
            case .meeting:
                situational = ["会还在开，计时器记着呢。","散会以后，记得站起来走走。","刚才那一轮讨论，也算进今天了。","等人进会议室的时间也算钱。"]
            case .breakTime,.relax:
                situational = ["给脑子一点空白，数字自己会走。","此刻的工作是呼吸。","歇一会儿，秒针替你值班。"]
            default:
                situational = ["刚才那几秒，也进账了。","杯子空了就去接水，工作会等你。","先把眼前这一件做完。","看完这句话，余额又多了一点。"]
            }
        }
        let personal:[String]
        switch voice {
        case .gentle: personal = ["把肩膀放下来一点。","慢慢呼一口气。","允许自己留一点空白。","看一眼远处，再回来。","今天也值得被好好照顾。"]
        case .friend: personal = ["要不要一起去接杯水？","今天也给自己留个好位置。","别皱眉啦，眉头也该轮休。","来，先伸个懒腰。","想好下一顿吃什么了吗？"]
        case .dry: personal = ["本条文案无需回复收到。","眨眼成功，本次无需复盘。","今日建议已读，可以不回。","系统建议把肩膀移出耳朵附近。","伸懒腰申请已自动批准。"]
        }
        return (situational + personal).filter { $0 != previous }.randomElement() ?? previous
    }
}
