import SwiftUI
import UniformTypeIdentifiers

extension Controller {
    func restoreJournal() {
        if let data = prefs.data(forKey:"lifestyle"), let l = try? JSONDecoder().decode(Lifestyle.self,from:data) { life = l }
        if let data = prefs.data(forKey:"journal"), let b = try? JSONDecoder().decode([String:DayBook].self,from:data) { books = b }
    }
    func updateLife(_ l:Lifestyle) {
        life = l
        prefs.set(try? JSONEncoder().encode(l),forKey:"lifestyle")
        cachedKey = ""
        tick()
    }
    func appearance(_ p:Pay) {
        let dark:Bool?
        switch life.light {
        case .system: dark = nil
        case .night: dark = true
        case .day: dark = false
        case .auto: dark = p.state == "已下班" || p.state == "未开工" || (p.state == "休息日" && !(7..<19).contains(Calendar.current.component(.hour,from:now)))
        }
        let name:NSAppearance.Name? = dark.map { $0 ? .darkAqua:.aqua }
        if NSApp.appearance?.name != name { NSApp.appearance = name.flatMap { NSAppearance(named:$0) } }
    }
    func book(_ d:Date)->DayBook {
        let key = dateKey(d)
        let p = plan.value(d)
        let work = p.state != "休息日"
        return DayBook(id:key,daily:work ? p.daily:0,scheduled:work ? p.total:0,entries:books[key]?.entries ?? [])
    }
    func persist(_ b:DayBook) {
        books[b.id] = b
        prefs.set(try? JSONEncoder().encode(books),forKey:"journal")
    }
    func archive(_ m:Moment,until date:Date)->Entry {
        let e = Entry(m,date,plan,life,format)
        var b = books[dateKey(m.start)] ?? book(m.start)
        if !b.entries.contains(where:{$0.start == e.start}) {
            b.entries.append(e)
            persist(b)
        }
        return e
    }
    func refreshDay(_ p:Pay) {
        let key = dateKey(now)
        let bucket = key+"-"+p.state
        if cachedKey != bucket {
            outlook = Outlook(now,plan,life)
            cachedKey = bucket
            let updated = book(now)
            if books[key]?.daily != updated.daily || books[key]?.scheduled != updated.scheduled { persist(updated) }
            appearance(p)
        }
        if life.light == .auto && p.state == "休息日" { appearance(p) }
        if let prior = previous, life.celebrate && !hidden && key == previousKey,
           now.timeIntervalSince(previousTime) < 5, let line = p.milestone(since:prior) {
            flash = line
            flashUntil = now.addingTimeInterval(4)
        }
        previous = p
        previousKey = key
        previousTime = now
        if now >= flashUntil || hidden || !life.celebrate { if flash != nil { flash = nil } }
    }
    func studio(_ section:Int = 0) { guard !hidden else { return }; present(Studio(app:self,page:section,draft:life)) }
    func journal(_ section:Int = 0) { guard !hidden else { return }; present(Reports(app:self,tab:section,day:dateKey(now))) }
    func receipt(_ e:Entry) { guard !hidden else { return }; present(ReceiptPage(app:self,entry:e)) }
    func message(_ p:Pay)->String {
        if !hidden, let flash { return "✦ "+flash }
        let s = Calendar.current.component(.second,from:now)
        if !hidden && moment == nil && p.state == "计薪中" {
            if let forecast = outlook, forecast.shiftsToBreak == 1 && p.progress >= 0.75 && s < 20 {
                return "再过 "+p.countdown+"，连休 "+String(forecast.restDays)+" 天。"
            }
            if life.costs > 0 && (20..<40).contains(s) { return p.earned >= life.costs ? "今天的固定开销已经赚回来了。" : "今天回本还差 "+cash(life.costs-p.earned) }
            if s >= 40, let outlook, let n = outlook.untilPay {
                return n == 0 ? "今天是发薪日，记得查收。":outlook.paydayText+"  ·  "+String(outlook.shiftsToPay)+" 个班次待上"
            }
        }
        return p.phrase(life.voice,moment?.kind,format,hidden)
    }
}
