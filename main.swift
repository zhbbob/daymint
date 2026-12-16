import SwiftUI
import Sparkle
import AVFoundation

@MainActor final class Controller:NSObject, NSApplicationDelegate, NSPopoverDelegate, ObservableObject {
    @Published var effects = Effects() {
        didSet {
            guard oldValue != effects else { return }
            prefs.set(try? JSONEncoder().encode(effects),forKey:"effects")
            if oldValue.volume != effects.volume { chimes.adjustVolume(effects.volume) }
            if !effects.sounds || oldValue.headphones != effects.headphones { chimes.stop() }
        }
    }
    @Published private(set) var language = DaymintLanguage.current

    func setLanguage(_ value:DaymintLanguage) {
        guard language != value else { return }
        UserDefaults.standard.set(value.rawValue,forKey:DaymintLanguage.preference)
        language = value
        result = nil
        flash = nil
        reward = nil
        item.button?.toolTip = dm("日进 · 左击展开 · 右击切换模式 · ⌥ 单击隐藏或显示")
        drawStatus(ready ? plan.value(now) : nil)
    }

    let chimes = Chimes()
    let statusEffects = StatusEffects()
    @Published var settlement = Settlement()
    var liveGain:String?
    @Published var reward: Pulse?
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
    let homebrewManaged = Bundle.main.object(forInfoDictionaryKey:"DaymintHomebrewManaged") as? Bool == true
    lazy var updates = SPUStandardUpdaterController(startingUpdater:!smoke && !homebrewManaged,updaterDelegate:nil,userDriverDelegate:nil)
    var panel:NSPanel?
    var timer:Timer?
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let data = prefs.data(forKey:"plan"), let value = try? JSONDecoder().decode(Plan.self,from:data), value.error == nil { plan = value }
        mode = Mode(rawValue:prefs.string(forKey:"mode") ?? "") ?? .today
        hidden = prefs.bool(forKey:"hidden")
        if let data = prefs.data(forKey:"format"), let value = Format.restored(data), value.price > 0 { format = value }
        if ready, let data = prefs.data(forKey:"moment") { moment = try? JSONDecoder().decode(Moment.self,from:data) }
        if let data = prefs.data(forKey:"effects"), let saved = try? JSONDecoder().decode(Effects.self,from:data) {
            effects = saved
        }
        if !prefs.bool(forKey:"audioDefaults14") {
            effects.sounds = true
            effects.volume = 1.0
            prefs.set(true,forKey:"audioDefaults14")
        }
        if !prefs.bool(forKey:"batchSounds") {
            effects.cues.insert(.payout)
            prefs.set(true,forKey:"batchSounds")
        }
        if !prefs.bool(forKey:"coinSoundV2") {
            if effects.tone == .glass { effects.tone = .coin }
            prefs.set(true,forKey:"coinSoundV2")
        }
        if !homebrewManaged { _ = updates }
        restoreJournal()
        pop.delegate = self
        pop.behavior = .transient
        if let b = item.button {
            b.target = self
            b.action = #selector(toggle)
            b.sendAction(on:[.leftMouseUp,.rightMouseUp])
            b.font = .monospacedDigitSystemFont(ofSize:13,weight:.medium)
            b.toolTip = dm("日进 · 左击展开 · 右击切换模式 · ⌥ 单击隐藏或显示")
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
            precondition(effects.sounds && effects.volume == 1)
            DispatchQueue.main.asyncAfter(deadline:.now()+1.4) { [self] in
                print("shown",pop.isShown, item.button!.frame, item.button!.window?.frame as Any)
                print("setup",pop.contentSize)
                precondition(pop.isShown)
                save(Plan(salary:"15000"))
                precondition(statusEffects.title.contains("¥"))
                print("home",pop.contentSize)
                verifyEffects()
                let homeSize = pop.contentSize
                settings()
                precondition(pop.contentSize == homeSize)
                present(EffectsPage(app:self))
                precondition(pop.contentSize == homeSize)
                back()
                present(About(app:self))
                precondition(pop.contentSize == homeSize)
                back()
                let settingsPage = pageHost.children.last
                options()
                precondition(pop.contentSize == homeSize)
                back()
                precondition(pageHost.children.last === settingsPage)
                edit()
                save(plan)
                precondition(pageHost.children.last === settingsPage)
                back()
                precondition(live)
                cycle()
                precondition(mode == .month && statusEffects.title.contains("¥"))
                schedule()
                print("schedule",pop.contentSize)
                var test = plan
                test.change(1,in:test.month(now))
                save(test)
                precondition(try! JSONDecoder().decode(Plan.self,from:prefs.data(forKey:"plan")!).overrides == test.overrides)
                cycle()
                precondition(mode == .time && !statusEffects.title.contains("¥"))
                cycle()
                options()
                print("options",pop.contentSize)
                for style in [BarStyle.batch,.speed,.energy,.normal] {
                    handleClick(right:true,option:false)
                    precondition(format.style == style)
                    precondition(statusEffects.title.trimmingCharacters(in:.whitespaces) == format.label(plan.value(now),mode,hidden:false))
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
                precondition(statusEffects.title.isEmpty)
                handleClick(right:true,option:false)
                precondition(hidden && statusEffects.title.isEmpty && format.style == .normal)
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
    private func verifyEffects() {
        let original = plan
        let originalEffects = effects
        let originalFormat = format
        defer {
            plan = original
            format = originalFormat
            effects = originalEffects
            previous = nil
            tick()
        }
        var sample = Plan(salary:"3600",hourly:true)
        sample.end = 1260
        sample.dinner = Plan.Dinner(enabled:true,start:1080,end:1140)
        plan = sample
        effects.intensity = .lively
        let start = Calendar.current.date(from:DateComponents(year:2026,month:12,day:15,hour:9))!
        func simulate(_ seconds: Int) {
            now = start.addingTimeInterval(Double(seconds))
            let pay = plan.value(now)
            processFeedback(pay,key:dateKey(now))
            drawStatus(pay)
        }
        previous = nil
        simulate(0)
        simulate(1)
        precondition(statusEffects.title == "¥1.00" && statusEffects.gainText == "+¥1.00")
        format.style = .batch
        format.minSeconds = 5
        format.maxSeconds = 5
        resetFeedback()
        simulate(1)
        for second in 2...5 {
            simulate(second)
            precondition(statusEffects.title.contains("¥1.00"))
        }
        let reservedLength = item.length
        simulate(6)
        precondition(settlement.gain == 5 && statusEffects.title == "¥6.00")
        precondition(statusEffects.gainText == "+¥5.00" && item.length == reservedLength)
        simulate(7)
        precondition(statusEffects.title == "¥6.00" && statusEffects.gainText == nil)
        precondition(item.length == reservedLength)
        format.reminders = ["☕️","💎"]
        format.prices = ["💎":10]
        for second in 8...30 { simulate(second) }
        let leadingIcon = statusEffects.iconName
        simulate(31)
        precondition(settlement.gain == 5 && reward?.icon == "☕️" && settlement.balance == 31)
        precondition(statusEffects.title == "¥31.00" && statusEffects.iconName == "☕️" && leadingIcon != "☕️")
        let balance = settlement.balance
        setShowsGain(false)
        precondition(statusEffects.gainText == nil && settlement.balance == balance)
        setShowsGain(true)
        precondition(statusEffects.gainText == "+¥5.00" && settlement.balance == balance)
        simulate(32)
        simulate(33)
        precondition(reward?.icon != "💎")
        simulate(99)
        precondition(settlement.gain == nil && settlement.balance == 99)
        format.style = .normal
        format.reminders = [format.unit]
        format.price = 100
        resetFeedback()
        simulate(100)
        precondition(reward != nil && statusEffects.title.contains("¥100.00"))
        simulate(101)
        precondition(statusEffects.title.contains("¥101.00"))
        simulate(9*3600)
        precondition(statusIcon(plan.value(now)) == "🍚")
        precondition(statusEffects.iconName == "🍚")
        simulate(10*3600)
        simulate(12*3600-1)
        simulate(12*3600)
        precondition(flash != nil)
        for tone in Tone.allCases {
            for cue in Cue.allCases {
                let player = try! AVAudioPlayer(contentsOf:Chimes.clip(cue,tone)!)
                precondition(player.duration > 0.04 && player.duration < 1)
            }
        }
        print("two modes, multiple thresholds and 48 audio samples passed")
        privacy()
        precondition(reward == nil && settlement.balance == nil && statusEffects.title == "")
        privacy()
        print("income suffix, leading icon, discontinuity, dinner, off work, privacy passed")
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
        drawStatus(p)
    }
    func popoverDidClose(_ notification:Notification) {
        live = false
        if effects.panelOnly { chimes.stop() }
    }
    func goods() {
        guard !hidden else { return }
        present(GoodsPage(app:self))
    }
    func options() {
        guard !hidden else { return }
        present(BarOptions(app:self))
    }
    func applyFormat(_ f:Format) {
        resetFeedback()
        format = f
        prefs.set(try? JSONEncoder().encode(f),forKey:"format")
        tick()
    }
    func setShowsGain(_ visible:Bool) {
        format.showsGain = visible
        prefs.set(try? JSONEncoder().encode(format),forKey:"format")
        drawStatus(ready ? plan.value(now) : nil)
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
        sound([.start])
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
        let summary = m.kind.rawValue.daymintLocalized+" "+duration(secs)
        result = hidden ? summary : summary+(m.kind == .extra ? dm("  ·  折合 ")+cash(p.effectiveRate(extra:secs))+dm("/时"):dm("  ·  已赚 ")+cash(Double(secs)*p.rate))
        resultUntil = end.addingTimeInterval(6)
        clearMoment()
        let showTicket = live && pop.isShown && !hidden && !smoke
        if !smoke && end.timeIntervalSince(m.start) > 0 && (m.kind == .extra || plan.value(end).state != "已下班") {
            sound(showTicket && effects.printing && moving ? [.print,.finish] : [.finish])
        }
        if showTicket { receipt(entry,printing:true) }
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
        if ready {
            home()
        } else {
            parents.removeAll()
            renderPage(Setup(app:self,draft:plan))
        }
        NSApp.activate(ignoringOtherApps:true)
        pop.show(relativeTo:b.bounds,of:b,preferredEdge:.minY)
        pop.contentViewController?.view.window?.makeKey()
    }
    private var parents: [NSViewController] = []
    func present<V:View>(_ v:V) {
        if let current = pageHost.children.last { parents.append(current) }
        renderPage(v)
    }
    private let pageHost = NSViewController()
    private func renderPage<V:View>(_ v:V) {
        live = v is Home
        let height = min(400, (NSScreen.main?.visibleFrame.height ?? 700) - 48)
        let page = PanelPage(content:v,height:height)
        let size = NSSize(width:344,height:height)
        if pop.contentViewController == nil {
            pageHost.view = NSView(frame:NSRect(origin:.zero,size:size))
            pageHost.view.wantsLayer = true
            pageHost.preferredContentSize = size
            pop.contentViewController = pageHost
            pop.contentSize = size
        }
        install(NSHostingController(rootView:PanelColors(app:self,content:page)))
    }
    private func install(_ vc:NSViewController, returning:Bool = false) {
        if let old = pageHost.children.last {
            if pop.isShown && !hidden && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let fade = CATransition()
                fade.type = moving ? .push : .fade
                fade.subtype = returning ? .fromLeft : .fromRight
                fade.timingFunction = CAMediaTimingFunction(name:.easeOut)
                fade.duration = moving ? 0.21 : 0.12
                pageHost.view.layer?.add(fade,forKey:"page")
            }
            old.view.removeFromSuperview()
            old.removeFromParent()
        }
        pageHost.addChild(vc)
        vc.view.frame = pageHost.view.bounds
        vc.view.autoresizingMask = [.width,.height]
        pageHost.view.addSubview(vc.view)
    }
    func back() {
        guard let parent = parents.popLast() else { home(); return }
        live = parents.isEmpty && ready
        install(parent,returning:true)
    }
    func home(){
        parents.removeAll()
        renderPage(Home(app:self))
    }
    func settings() { guard !hidden else { return }; present(SettingsHome(app:self)) }
    func cycle() {
        mode = mode == .today ? .month : mode == .month ? .time : .today
        prefs.set(mode.rawValue,forKey:"mode")
        resetFeedback()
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
        resetFeedback()
        previous = nil
        plan = value
        prefs.set(try? JSONEncoder().encode(value),forKey:"plan")
        tick()
        if parents.isEmpty { home() } else { back() }
    }
    func privacy() {
        result = nil
        resetFeedback()
        hidden.toggle()
        pageHost.view.layer?.removeAllAnimations()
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
    let options = NSHostingView(rootView:BarOptions(app:controller).fixedSize())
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
    capture(EffectsPage(app:controller),"effects")
    capture(EffectsPage(app:controller,audio:true),"audio")
    controller.format.style = .batch
    controller.format.reminders = ["☕️","💎","🎫"]
    capture(BarOptions(app:controller),"batch")
    controller.format.style = .normal
    capture(GoodsPage(app:controller),"goods")
    capture(GoodEditor(app:controller,item:controller.format.catalog.first),"editGood")
    capture(SettingsHome(app:controller),"settings")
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
