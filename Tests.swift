import Foundation
@main struct Tests {
 static func main() {
 var p = Plan(salary:"23,000")
 let fmt = DateFormatter()
 fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
 func at(_ t:String,_ day:String="2026-12-15")->Pay { p.value(fmt.date(from:day+" "+t)!) }
 assert(at("08:00:00").earned == 0)
 assert(at("09:00:01").elapsed == 1)
 assert(at("12:00:00").earned == 375)
 assert(at("12:59:59").earned == 375)
 assert(at("13:00:01").elapsed == 10801)
 assert(at("23:00:00").earned == 1000)
 assert(at("16:00:00","2026-12-19").earned == 0)
 assert(at("00:00:00","2026-12-16").earned == 0)
 p.hourly = true; p.salary = "100"
 assert(at("18:00:00").earned == 800)
 p.rest = false
 assert(at("18:00:00").earned == 900)
 p.days = [7]
 assert(at("18:00:00","2026-12-19").earned == 900)
 p.end = p.start
 assert(p.error != nil)
 let old = #"{"salary":"23000","hourly":false,"days":[2,3,4,5,6],"start":540,"end":1080,"lunch":720,"back":780,"rest":true}"#
 p = try! JSONDecoder().decode(Plan.self,from:Data(old.utf8))
 let mid = at("15:00:00")
 assert(mid.monthly == 10625 && mid.projected == 23000)
 assert(mid.month.offset == 1 && mid.month.completed == 10)
 assert(mid.display(.time,hidden:false) == "03:00:00")
 assert(mid.display(.today,hidden:true,compact:true) == "")
 assert(!mid.display(.month,hidden:true).contains("10625"))
 assert(at("23:00:00","2026-12-31").monthProgress == 1)
 assert(at("00:00:00","2027-01-01").monthly == 0)
 p.change(15,in:mid.month)
 assert(at("15:00:00").earned == 0 && at("15:00:00").count == 22)
 p.change(19,in:at("15:00:00").month)
 assert(at("18:00:00","2026-12-19").earned == 1000)
 assert(at("18:00:00","2026-12-31").monthly == 23000)
 assert(at("18:00:00","2027-01-15").earned > 0)
 p.hourly = true; p.salary = "100"
 p.change(15,in:at("15:00:00").month)
 assert(at("15:00:00").projected == 19200)
 let m = at("15:00:00").month
 for shift in m.shifts where shift.work { p.change(shift.day,in:m) }
 p.hourly = false
 assert(at("15:00:00").count == 0 && at("15:00:00").monthly == 0 && at("15:00:00").monthProgress == 0)
 p.wish = "旅行"; p.target = 1234
 let copy = try! JSONDecoder().decode(Plan.self,from:JSONEncoder().encode(p))
 assert(copy.wish == p.wish && copy.target == p.target && copy.overrides == p.overrides)
 assert(at("12:30:00","2028-02-01").month.shifts.count == 29)
 p = Plan(salary:"23000")
 func d(_ t:String)->Date { fmt.date(from:"2026-12-15 "+t)! }
 let meeting = Moment(kind:.meeting,start:d("11:50:00"))
 assert(meeting.seconds(p,until:d("12:50:00")) == 600)
 assert(meeting.seconds(p,until:d("13:10:00")) == 1200)
 assert(meeting.seconds(p,until:d("20:30:00")) == 18600)
 assert(meeting.seconds(p,until:fmt.date(from:"2026-12-16 10:00:00")!) == 18600)
 let overtime = Moment(kind:.extra,start:d("18:15:00"))
 assert(overtime.seconds(p,until:d("19:15:00")) == 3600)
 assert(abs(mid.effectiveRate(extra:3600)-1000/9.0)<0.0001)
 assert(at("12:20:00").nextUnit(price:30) == 432)
 assert(at("13:00:00").nextUnit(price:30) == 432)
 assert(at("17:59:00").nextUnit(price:30) == nil)
 assert(at("09:00:00").smoothAmount(at:d("09:00:00").addingTimeInterval(0.5),snapshot:d("09:00:00")) == mid.rate*0.5)
 assert(at("12:10:00").smoothAmount(at:d("12:10:00").addingTimeInterval(0.5),snapshot:d("12:10:00")) == 375)
 for style in BarStyle.allCases {
    let f = Format(style:style)
    assert(f.label(mid,.today,hidden:true) == "")
    assert(!f.label(mid,.today,hidden:false).isEmpty)
 }
 let oldFormat = #"{"style":"硬通货","unit":"🍗","price":25,"fast":false}"#
 var converted = Format.restored(Data(oldFormat.utf8))!
 assert(converted.style == .normal && converted.reminders == ["🍗"] && converted.label(mid,.today,hidden:false) == cash(mid.earned))
 assert(converted.interval == 5...15 && converted.selected.price == 25)
 converted.select(Good("💎","648 充值",600))
 converted.select(Good("🎫","演唱会门票",900))
 let reloaded = try! JSONDecoder().decode(Format.self,from:JSONEncoder().encode(converted))
 assert(reloaded.catalog.first { $0.unit == "💎" }?.price == 600)
 assert(reloaded.catalog.first { $0.unit == "🍗" }?.price == 25)
 assert(reloaded.selected.quantity(1800) == "2.00")
 assert(reloaded.selected.quantity(899.99) == "0.99")
 assert(Format(style:.energy).label(mid,.today,hidden:false).contains("62.5%"))
 assert(mid.aside(activity:nil,format:Format(),hidden:false).contains("20 杯"))
 assert(!mid.aside(activity:nil,format:Format(),hidden:true).contains("杯"))
 assert(mid.aside(activity:.meeting,format:Format(),hidden:false).contains("这场会"))
 assert(at("12:15:00").aside(activity:.meeting,format:Format(),hidden:false).contains("午休"))
 var life = Lifestyle()
 life.payday = 19
 life.adjust = .early
 let early = Outlook(d("11:00:00"),p,life)
 assert(early.untilPay == 3 && early.shiftsToPay == 3)
 assert(early.shiftsToBreak == 4 && early.restDays == 2)
 life.adjust = .late
 assert(Outlook(d("18:01:00"),p,life).untilPay == 6)
 assert(Outlook(d("18:01:00"),p,life).shiftsToBreak == 3)
 life.payday = 31; life.adjust = .same
 assert(Outlook(fmt.date(from:"2027-02-27 09:30:00")!,p,life).untilPay == 1)
 life.payday = 1; life.adjust = .early
 assert(Outlook(fmt.date(from:"2026-07-31 11:30:00")!,p,life).untilPay == 0)
 life.payday = 31; life.adjust = .late
 assert(Outlook(fmt.date(from:"2026-02-02 11:30:00")!,p,life).untilPay == 0)
 life.commute = 120; life.costs = 80
 assert(abs(life.netHourly(mid,extra:3600)-920.0/11)<0.000001)
 life.people = 12; life.hourly = 125
 let entry = Entry(meeting,d("13:10:00"),p,life,Format())
 assert(entry.seconds == 1200 && entry.team == 500)
 assert(Entry(meeting,d("20:00:00"),p,life,Format()).end == d("18:00:00"))
 let late = Entry(overtime,d("19:15:00"),p,life,Format())
 assert(late.seconds == 3600 && late.amount == 0)
 let period = DayBook(id:"2026-12-15",daily:mid.daily,scheduled:mid.total,entries:[entry,late])
 assert(period.seconds(.meeting) == 1200 && period.paidRest == 0)
 let clone = try! JSONDecoder().decode(DayBook.self,from:JSONEncoder().encode(period))
 assert(clone.entries.count == 2 && clone.paidMeetings == entry.amount)
 assert(at("09:48:00").milestone(since:at("09:47:59")) != nil)
 assert(at("18:00:00").milestone(since:at("17:59:59"))!.contains("下班"))
 assert(at("15:00:00").milestone(since:at("14:59:59")) == nil)
 let legacy = #"{"scene":"列车","light":"深色","voice":"温柔","cat":true,"animate":true,"celebrate":false,"payday":15,"adjust":"当天","commute":80,"costs":10,"people":4,"hourly":50,"showPayday":true}"#
 var migrated = try! JSONDecoder().decode(Lifestyle.self,from:Data(legacy.utf8))
 assert(migrated.palette == nil && migrated.light == .night && migrated.payday == 15 && migrated.commute == 80 && !migrated.celebrate)
 for selection in PanelPalette.allCases.map(Optional.some)+[nil] {
    migrated.palette = selection
    let restored = try! JSONDecoder().decode(Lifestyle.self,from:JSONEncoder().encode(migrated))
    assert(restored == migrated)
 }
 p = Plan(salary:"100",hourly:true)
 p.end = 1260
 p.dinner = Plan.Dinner(enabled:true,start:1080,end:1140)
 assert(p.error == nil && at("18:00:00").onBreak)
 assert(at("18:59:59").earned == 800 && at("19:00:00").elapsed == 28800)
 assert(!at("19:00:00").onBreak && at("21:00:00").earned == 1000)
 assert(meeting.seconds(p,until:d("19:10:00")) == 19200)
 p.dinner?.start = 760
 assert(p.error != nil)
 for voice in Voice.allCases {
    for pay in [mid,at("12:05:00"),at("08:00:00"),at("23:00:00")] {
        var line = ""
        for _ in 0..<20 {
            let next = pay.randomLine(voice:voice,activity:.meeting,excluding:line)
            assert(!next.isEmpty && next != line)
            line = next
        }
    }
 }
 p = Plan(salary:"3600",hourly:true)
 p.end = 1260
 p.dinner = Plan.Dinner(enabled:true,start:1080,end:1140)
 let startOfShift = at("09:00:00")
 assert(at("09:00:01").incrementText(since:startOfShift,mode:.today) == "+¥1.00")
 assert(at("09:00:01").incrementText(since:startOfShift,mode:.month) == "+¥1.00")
 assert(at("09:00:01").incrementText(since:startOfShift,mode:.time) == nil)
 assert(at("09:00:00").incrementText(since:startOfShift,mode:.today) == nil)
 let ticket = startOfShift.daily * Double(startOfShift.month.completed) + 5
 assert(at("09:00:05").crossings(since:startOfShift,unit:ticket) == 0)
 var multi = Format()
 multi.toggleReminder(Good("💎","648 充值",10))
 multi.toggleReminder(Good("☕️","咖啡",30))
 for style in [BarStyle.normal,.batch] {
    multi.style = style
    assert(multi.highestAward(from:9,to:10,monthBase:0)?.item.price == 10)
    assert(multi.highestAward(from:10,to:20,monthBase:0)?.item.price == 10)
    assert(multi.nextReminder(at:20)?.price == 30)
    assert(multi.highestAward(from:20,to:30,monthBase:0)?.item.price == 30)
    assert(multi.highestAward(from:30,to:31,monthBase:0) == nil)
    assert(multi.highestAward(from:31,to:40,monthBase:0)?.item.price == 10)
    assert(multi.highestAward(from:0,to:61,monthBase:0)?.count == 2)
 }
 multi.monthlyGoods = true
 assert(multi.highestAward(from:0,to:5,monthBase:25)?.item.price == 30)
 multi.toggleReminder(multi.selected)
 assert(multi.highestAward(from:0,to:5,monthBase:25)?.item.price == 10)
 multi.toggleReminder(multi.selected)
 assert(multi.tracked.isEmpty)
 assert(at("09:00:05").crossings(since:startOfShift,unit:ticket,monthlyBasis:true) == 1)
 var counter = Settlement()
 counter.advance(at("09:00:00"),range:5...5)
 counter.advance(at("09:00:04"),range:5...5)
 assert(counter.gain == nil && counter.balance == 0)
 counter.advance(at("09:00:05"),range:5...5)
 assert(counter.gain == 5 && counter.balance == 5)
 counter.advance(at("09:00:05"),range:5...5)
 assert(counter.gain == 5)
 counter.advance(at("09:00:06"),range:5...5)
 assert(counter.balance == 5 && counter.gain == nil)
 counter.advance(at("12:00:00"),range:5...5)
 assert(counter.balance == 10800 && counter.gain == nil)
 counter.advance(at("13:00:00"),range:5...5)
 counter.advance(at("13:00:05"),range:5...5)
 assert(counter.gain == 5)
 counter.advance(at("21:00:00"),range:5...5)
 assert(counter.balance == 36000 && counter.gain == nil)
 var random = Settlement()
 for second in 0...120 {
    let pay = p.value(d("09:00:00").addingTimeInterval(Double(second)))
    random.advance(pay,range:3...9)
    if random.gain != nil || second == 0 { assert((3...9).contains(random.deadline-second)) }
 }
 assert(at("09:01:40").cues(since:at("09:01:39"),awarded:true) == [.hundred,.goods,.ten,.tick])
 assert(at("09:06:44").milestone(since:at("09:06:43"))?.contains("未找到") == true)
 assert(at("18:00:00").cues(since:at("17:59:59")).first == .dinner)
 assert(at("18:01:00").cues(since:at("18:00:59")).isEmpty)
 assert(at("19:00:00").cues(since:at("18:59:59")) == [.resume])
 assert(at("20:59:57").closingLine(seconds:3)?.contains("3") == true)
 assert(at("21:00:00").cues(since:at("20:59:59")).first == .off)
 p.salary = "172.8"
 var fractional = Settlement()
 fractional.advance(at("09:00:00"),range:5...5)
 fractional.advance(at("09:00:05"),range:5...5)
 assert(fractional.gain == 0.24)
 p.salary = "0.36"
 var tiny = Settlement()
 tiny.advance(at("09:00:00"),range:5...5)
 tiny.advance(at("09:00:05"),range:5...5)
 assert(tiny.gain == nil)
 tiny.advance(at("09:01:40"),range:5...5)
 assert(tiny.gain == 0.01)
 var edited = Format()
 assert(edited.catalog.first { $0.unit == "🪙" }?.price == 1)
 edited.toggleReminder(Good("🪙","一元硬币",1))
 edited.toggleReminder(Good("🧊","冰",2))
 assert(!edited.replace("🧊",with:Good("🪙","重复",3)))
 assert(edited.occupied("☕",except:"🧊"))
 assert(edited.replace("🧊",with:Good("🍧","冰沙",6)))
 assert(edited.replace("🪙",with:Good("💰","金币",1)))
 assert(edited.replace("💎",with:Good("💎","充值",328)))
 let restored = Format.restored(try! JSONEncoder().encode(edited))!
 assert(restored.selected.name == "冰沙" && restored.price == 6)
 assert(restored.reminders == ["🍧","💰"] && restored.tracked.count == 2)
 assert(!restored.catalog.contains { $0.unit == "🪙" || $0.unit == "🧊" })
 assert(restored.catalog.first { $0.unit == "💎" }?.name == "充值")
 assert(restored.highestAward(from:5,to:6,monthBase:0)?.item.name == "冰沙")
 var settings = Effects()
 assert(settings.intensity == .gentle && settings.sounds && settings.volume == 1)
 settings.sounds = false
 settings.volume = 0.27
 settings.intensity = .lively
 settings.cues.remove(.hundred)
 let savedSettings = try! JSONEncoder().encode(settings)
 assert(try! JSONDecoder().decode(Effects.self,from:savedSettings) == settings)
 assert(settings.cues.contains(.payout))
 assert(daymintText("设置",language:.english) == "Settings")
 assert(daymintText("设置",language:.chinese) == "设置")
 assert(daymintText("再上 {} 天，休 {} 天",language:.english,arguments:[3,2]) == "Work 3 days, off 2")
 assert(daymintText("再上 {} 天，休 {} 天",language:.chinese,arguments:[3,2]) == "再上 3 天，休 2 天")
 assert(daymintText("648 充值",language:.english) == "¥648 top-up")
 print("All checks passed")
 }
}
