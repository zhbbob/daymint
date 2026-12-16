import Foundation

enum Intensity: String, Codable, CaseIterable {
    case quiet = "极简", gentle = "轻盈", lively = "活跃"
    var threshold: Double { self == .lively ? 10 : 100 }
}

enum Tone: String, Codable, CaseIterable {
    case glass = "玻璃", coin = "金币", wood = "木质", pixel = "电子"
}

enum Cue: String, Codable, CaseIterable {
    case payout = "间隔入账", tick = "每秒计薪", ten = "每满 10 元", hundred = "每满 100 元", goods = "赚够一份硬通货"
    case start = "开始计时", finish = "结束计时", print = "打印小票"
    case lunch = "午休开始", dinner = "晚餐开始", resume = "恢复工作", off = "下班"
}

struct Effects: Codable, Equatable {
    var intensity = Intensity.gentle
    var icons = true
    var emoji = false
    var rolling = true
    var printing = true
    var sounds = true
    var tone = Tone.coin
    var volume = 1.0
    var headphones = false
    var panelOnly = false
    var cues: Set<Cue> = [.payout,.hundred,.goods,.start,.finish,.print,.lunch,.dinner,.off]
    var animated: Bool { intensity != .quiet }
}

// Freeze the displayed balance, never the pay clock. Only the next deadline is random.
struct Settlement {
    private(set) var balance:Double?
    private(set) var deadline = 0
    private(set) var gain:Double?
    private var lastSecond:Int?

    mutating func advance(_ pay:Pay,range:ClosedRange<Int>) {
        guard lastSecond != pay.elapsed || pay.state != "计薪中" else { return }
        let current = pay.earned.roundedToCents
        defer { lastSecond = pay.elapsed }
        gain = nil
        guard pay.state == "计薪中", let prior = lastSecond, pay.elapsed >= prior, let balance else {
            self.balance = current
            deadline = pay.elapsed + Int.random(in:range)
            return
        }
        guard pay.elapsed >= deadline, current > balance else { return }
        gain = (current - balance).roundedToCents
        self.balance = current
        deadline = pay.elapsed + Int.random(in:range)
    }
}

struct Award {
    let item:Good
    let count:Int
}

extension Format {
    func nextReminder(at total:Double) -> Good? {
        tracked.min { a,b in
            let left = a.gap(total), right = b.gap(total)
            return abs(left-right) < 1e-9 ? a.price > b.price : left < right
        }
    }

    func highestAward(from old:Double,to new:Double,monthBase:Double) -> Award? {
        guard new > old, style == .normal || style == .batch else { return nil }
        let base = monthlyGoods == true ? monthBase : 0
        var best:Award?
        for item in tracked where item.price > (best?.item.price ?? 0) {
            let count = item.multiples(base+new) - item.multiples(base+old)
            if count > 0 { best = Award(item:item,count:count) }
        }
        return best
    }
}

extension Pay {
    func incrementText(since old:Pay,mode:Mode) -> String? {
        guard mode != .time, elapsed > old.elapsed else { return nil }
        let digits = mode == .today && rate < 0.01 ? 3 : 2
        let factor = digits == 3 ? 1000.0 : 100.0
        let oldAmount = mode == .month ? old.monthly : old.earned
        let newAmount = mode == .month ? monthly : earned
        let difference = (newAmount*factor).rounded() - (oldAmount*factor).rounded()
        guard difference > 0 else { return nil }
        return "+" + cash(difference/factor,digits)
    }

    func crossings(since old: Pay, unit: Double, monthlyBasis:Bool = false) -> Int {
        guard unit > 0, elapsed > old.elapsed else { return 0 }
        let offset = monthlyBasis ? daily*Double(month.completed) : 0
        return Int(floor((earned+offset)/unit + 1e-9) - floor((old.earned+offset)/unit + 1e-9))
    }

    func cues(since old: Pay, awarded:Bool = false) -> [Cue] {
        var events: [Cue] = []
        if state != old.state {
            switch state {
            case "已下班": events.append(.off)
            case "午休中": events.append(.lunch)
            case "晚餐休息中": events.append(.dinner)
            case "计薪中" where old.onBreak: events.append(.resume)
            default: break
            }
        }
        if crossings(since:old,unit:100) > 0 { events.append(.hundred) }
        if awarded { events.append(.goods) }
        if crossings(since:old,unit:10) > 0 { events.append(.ten) }
        if elapsed > old.elapsed && state == "计薪中" { events.append(.tick) }
        return events
    }

    func closingLine(seconds: Int) -> String? {
        guard state == "计薪中", seconds > 0 else { return nil }
        switch seconds {
        case 1...10: return dm("下班倒计时  ·  {}", seconds)
        case 11...60: return dm("请确认随身物品。")
        case 61...300: return dm("键盘已进入预关机状态。")
        case 301...600: return dm("自由正在加载。")
        case 601...900: return dm("此时不宜开启新需求。")
        case 901...1800: return dm("可以开始有序收尾了。")
        case 1801...3600: return dm("最后一小时，保持低调。")
        default: return nil
        }
    }
}
