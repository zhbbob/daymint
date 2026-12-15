import SwiftUI

@MainActor final class Controller:NSObject, NSApplicationDelegate, NSPopoverDelegate, ObservableObject {
    @Published var life = Lifestyle()
    @Published var books:[String:DayBook] = [:]
    @Published var outlook:Outlook?
    @Published var flash:String?
    var previous:Pay?
    var previousKey = "", cachedKey = ""
    var previousTime = Date.distantPast, flashUntil = Date.distantPast
    @Published var format = Format()
    @Published var moment:Moment?
    @Published var result:String?
    @Published var live = false
    var resultUntil = Date.distantPast
    @Published var plan = Plan()
    @Published var now = Date()
    @Published var hidden = false
    @Published var mode = Mode.today
    @Published var pinned = false
    var ready:Bool { plan.error == nil }
    let smoke = CommandLine.arguments.contains("--smoke")
    let testDomain = "in.huib.daymint.test."+UUID().uuidString
    lazy var prefs = smoke ? UserDefaults(suiteName:testDomain)! : UserDefaults.standard
    lazy var item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    let pop = NSPopover()
    var panel:NSPanel?
    var timer:Timer?
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let data = prefs.data(forKey:"plan"), let value = try? JSONDecoder().decode(Plan.self,from:data), value.error == nil { plan = value }
        mode = Mode(rawValue:prefs.string(forKey:"mode") ?? "") ?? .today
        hidden = prefs.bool(forKey:"hidden")
        if let data = prefs.data(forKey:"format"), let value = try? JSONDecoder().decode(Format.self,from:data), value.price > 0 { format = value }
        if ready, let data = prefs.data(forKey:"moment") { moment = try? JSONDecoder().decode(Moment.self,from:data) }
        restoreJournal()
        pop.delegate = self
        pop.behavior = .transient
        if let b = item.button {
            b.target = self
            b.action = #selector(toggle)
            b.sendAction(on:[.leftMouseUp,.rightMouseUp])
            b.font = .monospacedDigitSystemFont(ofSize:13,weight:.medium)
            b.toolTip = "日进 · 左击展开 · 右击切换模式 · ⌥ 单击隐藏或显示"
        }
        tick()
        let t = Timer(timeInterval:1,target:self,selector:#selector(tick),userInfo:nil,repeats:true)
        t.fireDate = Date(timeIntervalSinceReferenceDate:floor(Date().timeIntervalSinceReferenceDate)+1)
        t.tolerance = 0.02
        RunLoop.main.add(t,forMode:.common)
        timer = t
        if prefs.bool(forKey:"pin") && ready { pin() }
        if !ready { DispatchQueue.main.asyncAfter(deadline:.now()+0.3) { if !self.pop.isShown { self.show() } } }
        if smoke {
            DispatchQueue.main.asyncAfter(deadline:.now()+1.4) { [self] in
                print("shown",pop.isShown, item.button!.frame, item.button!.window?.frame as Any)
                print("setup",pop.contentSize)
                precondition(pop.isShown)
                save(Plan(salary:"15000"))
                precondition(item.button!.title.contains("¥"))
                print("home",pop.contentSize)
                settings()
                let settingsPage = pop.contentViewController
                options()
                back()
                precondition(pop.contentViewController === settingsPage)
                edit()
                save(plan)
                precondition(pop.contentViewController === settingsPage)
                back()
                precondition(live)
                cycle()
                precondition(mode == .month && item.button!.title.contains("¥"))
                schedule()
                print("schedule",pop.contentSize)
                var test = plan
                test.change(1,in:test.month(now))
                save(test)
                precondition(try! JSONDecoder().decode(Plan.self,from:prefs.data(forKey:"plan")!).overrides == test.overrides)
                cycle()
                precondition(mode == .time && !item.button!.title.contains("¥"))
                cycle()
                options()
                print("options",pop.contentSize)
                for style in [BarStyle.goods,.speed,.energy,.normal] {
                    handleClick(right:true,option:false)
                    precondition(format.style == style)
                    precondition(item.button!.title.trimmingCharacters(in:.whitespaces) == format.label(plan.value(now),mode,hidden:false))
                }
                home()
                precondition(live)
                moment = Moment(kind:.meeting,start:now.addingTimeInterval(-90))
                finish()
                precondition(moment == nil && result != nil)
                result = nil
                let sample = books[dateKey(now)]!.entries.last!
                let rec = try! JSONDecoder().decode([String:DayBook].self,from:prefs.data(forKey:"journal")!)
                precondition(rec[dateKey(now)]?.entries.count == 1)
                let imageData = receiptPNG(sample,safe:true)!
                let scratch = NSPasteboard.withUniqueName()
                precondition(scratch.setData(imageData,forType:.png) && scratch.data(forType:.png) == imageData)
                scratch.releaseGlobally()
                var cfg = life
                cfg.light = .auto
                life = cfg
                let fake = Calendar.current.date(from:DateComponents(year:2026,month:12,day:15,hour:8))!
                appearance(plan.value(fake))
                precondition(NSApp.appearance?.name == .darkAqua)
                appearance(plan.value(fake.addingTimeInterval(3700)))
                precondition(NSApp.appearance?.name == .aqua)
                cfg.light = .system
                cfg.payday = 25
                updateLife(cfg)
                let prior = Moment(kind:.meeting,start:fake.addingTimeInterval(3600))
                let priorEntry = archive(prior,until:fake.addingTimeInterval(86400))
                _ = archive(prior,until:fake.addingTimeInterval(86400))
                precondition(priorEntry.seconds == 28800)
                precondition(books[dateKey(fake)]!.entries.filter{$0.start == prior.start}.count == 1)
                restoreJournal()
                precondition(life.payday == 25)
                print("clipboard, appearance, archive and restore passed")
                receipt(sample)
                print("receipt",pop.contentSize)
                for n in 0...2 {
                    studio(n)
                    print("studio",n,pop.contentSize)
                    journal(n)
                    print("report",n,pop.contentSize)
                }
                home()
                pin()
                precondition(panel!.isVisible)
                handleClick(right:false,option:true)
                precondition(item.button!.title.isEmpty)
                handleClick(right:true,option:false)
                precondition(hidden && item.button!.title.isEmpty && format.style == .normal)
                handleClick(right:false,option:true)
                pin()
                edit()
                print("settings",pop.contentSize)
                pop.animates = false
                handleClick(right:false,option:false)
                precondition(!pop.isShown && !live)
                handleClick(right:false,option:false)
                precondition(pop.isShown && live)
                pop.close()
                prefs.removePersistentDomain(forName:testDomain)
                print("smoke passed")
                exit(0)
            }
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if !pop.isShown { show() }
        return true
    }
    @objc func tick() {
        now = Date()
        let p = ready ? plan.value(now):nil
        if let p { refreshDay(p) }
        if result != nil && now >= resultUntil { result = nil }
        if let m = moment, let p {
            if !Calendar.current.isDate(now,inSameDayAs:m.start) || p.state == "休息日" || (m.kind == .extra && p.state != "已下班") {
                if !Calendar.current.isDate(now,inSameDayAs:m.start) { _ = archive(m,until:now) }
                clearMoment()
            } else if m.kind != .extra && p.state == "已下班" { finish() }
        }
        guard let b = item.button else { return }
        var title = p.map { format.label($0,mode,hidden:hidden) } ?? "日进"
        if life.showPayday && format.style == .normal && !hidden, let days = outlook?.untilPay { title = days == 0 ? "发薪日":"💰 \(days)d" }
        if flash != nil && !hidden && now.timeIntervalSince(flashUntil) < -2 { title += " ✦" }
        let symbol = hidden && ready ? "eye.slash" : !ready || format.style == .normal ? (mode == .month ? "calendar" : mode == .time ? "clock" : "sun.horizon.fill") : ""
        if (b.image?.accessibilityDescription ?? "") != symbol {
            b.image = symbol.isEmpty ? nil:NSImage(systemSymbolName:symbol,accessibilityDescription:symbol)
            b.image?.isTemplate = true
            b.imagePosition = symbol.isEmpty ? .noImage:.imageLeading
        }
        let label = symbol.isEmpty || title.isEmpty ? title:" "+title
        let gold = flash != nil && !hidden && now.timeIntervalSince(flashUntil) < -2
        if b.title != label || gold || b.contentTintColor != nil {
            b.contentTintColor = gold ? .systemOrange:nil
            b.title = label
        }
    }
    func popoverDidClose(_ notification:Notification) { live = false }
    func options() {
        guard !hidden else { return }
        present(BarOptions(app:self,draft:format,price:String(format:"%.12g",format.price)))
    }
    func applyFormat(_ f:Format) {
        format = f
        prefs.set(try? JSONEncoder().encode(f),forKey:"format")
        tick()
    }
    func rotate() {
        guard !hidden else { return }
        let choices = BarStyle.allCases
        var f = format
        f.style = choices[(choices.firstIndex(of:f.style)!+1)%choices.count]
        applyFormat(f)
    }
    func workToday() {
        let month = plan.month(Date())
        guard !month.shifts[month.today-1].work else { return }
        var draft = plan
        draft.change(month.today,in:month)
        save(draft)
    }
    func begin(_ kind:Activity) {
        let start = Date()
        let p = plan.value(start)
        guard moment == nil, p.state == (kind == .extra ? "已下班":"计薪中") else { return }
        result = nil
        moment = Moment(kind:kind,start:start)
        prefs.set(try? JSONEncoder().encode(moment!),forKey:"moment")
        tick()
    }
    func clearMoment() {
        moment = nil
        prefs.removeObject(forKey:"moment")
    }
    func finish() {
        guard let m = moment else { return }
        let end = Date()
        let entry = archive(m,until:end)
        let secs = entry.seconds
        let p = plan.value(m.start)
        let summary = m.kind.rawValue+" "+duration(secs)
        result = hidden ? summary : summary+(m.kind == .extra ? "  ·  折合 "+cash(p.effectiveRate(extra:secs))+"/时":"  ·  已赚 "+cash(Double(secs)*p.rate))
        resultUntil = end.addingTimeInterval(6)
        clearMoment()
        if live && pop.isShown && !hidden && !smoke { receipt(entry) }
    }
    @objc func toggle() {
        let event = NSApp.currentEvent
        let right = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        handleClick(right:right,option:event?.modifierFlags.contains(.option) == true)
    }
    func handleClick(right:Bool,option:Bool) {
        if ready && right { rotate(); return }
        if ready && option { privacy(); return }
        if pop.isShown { pop.performClose(nil) } else { show() }
    }
    func show() {
        guard let b = item.button else { return }
        if ready { home() } else { parents.removeAll(); pop.contentViewController = nil; edit() }
        NSApp.activate(ignoringOtherApps:true)
        pop.show(relativeTo:b.bounds,of:b,preferredEdge:.minY)
        pop.contentViewController?.view.window?.makeKey()
    }
    private var parents: [NSViewController] = []
    func present<V:View>(_ v:V) {
        if let current = pop.contentViewController { parents.append(current) }
        live = v is Home
        install(NSHostingController(rootView:PanelColors(app:self,content:v).fixedSize()))
    }
    private func install(_ vc:NSViewController) {
        pop.contentViewController = vc
        pop.contentSize = vc.view.fittingSize
    }
    func back() {
        guard let parent = parents.popLast() else { home(); return }
        live = parents.isEmpty && ready
        install(parent)
    }
    func home(){
        parents.removeAll()
        pop.contentViewController = nil
        present(Home(app:self))
    }
    func settings() { guard !hidden else { return }; present(SettingsHome(app:self)) }
    func cycle() {
        mode = mode == .today ? .month : mode == .month ? .time : .today
        prefs.set(mode.rawValue,forKey:"mode")
        item.button?.image = nil
        tick()
    }
    func schedule(){ present(Schedule(app:self,draft:plan,date:now)) }
    func edit(){
        guard !hidden || !ready else { return }
        present(Setup(app:self,draft:plan))
    }
    func save(_ value:Plan) {
        guard value.error == nil else { return }
        cachedKey = ""
        previous = nil
        plan = value
        prefs.set(try? JSONEncoder().encode(value),forKey:"plan")
        tick()
        if parents.isEmpty { home() } else { back() }
    }
    func privacy() {
        result = nil
        hidden.toggle()
        if pop.isShown { home() }
        prefs.set(hidden,forKey:"hidden")
        tick()
    }
    func pin() {
        pinned.toggle()
        prefs.set(pinned,forKey:"pin")
        if !pinned { panel?.orderOut(nil); panel = nil; return }
        let rect = NSScreen.main!.visibleFrame
        let w = NSPanel(contentRect:NSRect(x:rect.maxX-240,y:rect.maxY-112,width:212,height:80),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = true
        w.level = .floating
        w.isMovableByWindowBackground = true
        w.hidesOnDeactivate = false
        w.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        w.contentView = NSHostingView(rootView:PanelColors(app:self,content:Mini(app:self)))
        w.setFrameAutosaveName("DaymintMini")
        panel = w
        w.orderFrontRegardless()
    }
}
MainActor.assumeIsolated {
let application = NSApplication.shared
let controller = Controller()
if CommandLine.arguments.contains("--preview") {
    @MainActor func render<V:View>(_ v:V,_ name:String) {
        let r = ImageRenderer(content:v.fixedSize())
        r.scale = name == "mark" ? 8 : 2
        if let cg = r.cgImage { try! NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name+".png")) }
    }
    render(Mark(),"mark")
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:344,height:500),styleMask:.borderless,backing:.buffered,defer:false)
    let view = NSHostingView(rootView:Setup(app:controller,draft:Plan()).fixedSize())
    window.contentView = view
    window.setContentSize(view.fittingSize)
    window.displayIfNeeded()
    view.layoutSubtreeIfNeeded()
    let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
    view.cacheDisplay(in:view.bounds,to:rep)
    try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"setup.png"))
    controller.plan = Plan(salary:"15000")
    controller.now = Calendar.current.date(from:DateComponents(year:2026,month:12,day:15,hour:15,minute:27))!
    let options = NSHostingView(rootView:BarOptions(app:controller,draft:Format(),price:"30").fixedSize())
    window.contentView = options
    window.setContentSize(options.fittingSize)
    window.displayIfNeeded()
    options.layoutSubtreeIfNeeded()
    let bitmap = options.bitmapImageRepForCachingDisplay(in:options.bounds)!
    options.cacheDisplay(in:options.bounds,to:bitmap)
    try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"options.png"))
    @MainActor func capture<V:View>(_ content:V,_ name:String) {
        let host = NSHostingView(rootView:content.fixedSize())
        window.contentView = host
        window.setContentSize(host.fittingSize)
        window.displayIfNeeded()
        host.layoutSubtreeIfNeeded()
        let image = host.bitmapImageRepForCachingDisplay(in:host.bounds)!
        host.cacheDisplay(in:host.bounds,to:image)
        try! image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name+".png"))
    }
    controller.life.hourly = 125
    controller.life.people = 12
    controller.life.payday = 25
    controller.life.commute = 70
    controller.life.costs = 45
    controller.outlook = Outlook(controller.now,controller.plan,controller.life)
    let event = Moment(kind:.meeting,start:controller.now.addingTimeInterval(-2820))
    let testEntry = Entry(event,controller.now,controller.plan,controller.life,controller.format)
    var sampleDay = controller.book(controller.now)
    sampleDay.entries = [testEntry]
    controller.books = [sampleDay.id:sampleDay]
    try! receiptPNG(testEntry,safe:true)!.write(to:URL(fileURLWithPath:"private.png"))
    try! receiptPNG(testEntry,safe:false)!.write(to:URL(fileURLWithPath:"ticket.png"))
    for n in 0...2 {
        capture(Studio(app:controller,page:n,draft:controller.life),"studio"+String(n))
        capture(Reports(app:controller,tab:n,day:sampleDay.id),"report"+String(n))
    }
    capture(ReceiptPage(app:controller,entry:testEntry),"export")
    capture(Home(app:controller),"home")
    NSApp.appearance = NSAppearance(named:.darkAqua)
    window.appearance = NSApp.appearance
    capture(Home(app:controller).environment(\.colorScheme,.dark),"night")
    capture(Studio(app:controller,page:1,draft:controller.life).environment(\.colorScheme,.dark),"darkstudio")
    NSApp.appearance = NSAppearance(named:.aqua)
    window.appearance = NSApp.appearance
    controller.moment = Moment(kind:.meeting,start:controller.now.addingTimeInterval(-1575))
    render(Home(app:controller),"meeting")
    controller.moment = nil
    controller.mode = .month
    render(Home(app:controller),"month")
    var sample = controller.plan
    sample.change(18,in:sample.month(controller.now))
    sample.change(19,in:sample.month(controller.now))
    render(Schedule(app:controller,draft:sample,date:controller.now),"calendar")
    controller.mode = .time
    render(Home(app:controller),"time")
    controller.hidden = true
    render(Home(app:controller),"hidden")
    controller.hidden = false
    controller.mode = .today
    render(Mini(app:controller),"mini")
    controller.now = controller.now.addingTimeInterval(2*3600+25*60)
    capture(Home(app:controller),"sunset")
    controller.now = controller.now.addingTimeInterval(95*60)
    render(Home(app:controller),"evening")
    controller.moment = Moment(kind:.extra,start:controller.now.addingTimeInterval(-3600))
    render(Home(app:controller),"overtime")
    exit(0)
}
application.delegate = controller
application.setActivationPolicy(.accessory)
application.run()
withExtendedLifetime(controller) {} 
}
