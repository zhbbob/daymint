import SwiftUI

struct Pulse: Equatable {
    let id = UUID()
    let start = Date()
    let text: String
    var icon:String? = nil
}

// Let the native status button handle clicks, highlighting and accessibility.
private final class StatusContent: NSView {
    override func hitTest(_ point:NSPoint) -> NSView? { nil }
}

@MainActor final class StatusEffects {
    private let content = StatusContent()
    private let amount = NSTextField(labelWithString:"")
    private let increment = NSTextField(labelWithString:"")
    private let leading = NSImageView()
    private let amountFont = NSFont.monospacedDigitSystemFont(ofSize:13,weight:.medium)
    private let gainFont = NSFont.monospacedDigitSystemFont(ofSize:9,weight:.semibold)
    private(set) var iconName = ""
    private(set) var gainText:String?
    var title:String { amount.stringValue }

    init() {
        content.setAccessibilityElement(false)
        amount.font = amountFont
        increment.font = gainFont
        for view in [amount,increment,leading] as [NSView] {
            view.wantsLayer = true
            view.setAccessibilityElement(false)
            content.addSubview(view)
        }
        leading.imageScaling = .scaleNone
        increment.layer?.opacity = 0
    }

    private func icon(_ name: String) -> NSImage? {
        if name.isEmpty { return nil }
        if name.first?.isASCII == true, let symbol = NSImage(systemSymbolName:name,accessibilityDescription:name) {
            let image = symbol.withSymbolConfiguration(.init(pointSize:12,weight:.medium)) ?? symbol
            image.size = NSSize(width:18,height:16)
            image.isTemplate = true
            return image
        }
        let image = NSImage(size:NSSize(width:18,height:17))
        image.lockFocus()
        (name as NSString).draw(at:NSPoint(x:1,y:0),withAttributes:[.font:NSFont.systemFont(ofSize:13)])
        image.unlockFocus()
        return image
    }

    func draw(_ item:NSStatusItem,title:String,icon name:String,gain:String? = nil,
              gainSample:String? = nil,animate:Bool = false) {
        guard let button = item.button else { return }
        if content.superview !== button {
            button.addSubview(content)
        }

        if iconName != name {
            fadeReplacement(of:leading,animate:animate)
            leading.image = icon(name)
            iconName = name
        } else if !animate {
            leading.layer?.removeAnimation(forKey:"replacement")
        }

        if amount.stringValue != title {
            fadeReplacement(of:amount,animate:animate && !amount.stringValue.isEmpty && !title.isEmpty)
            amount.stringValue = title
        } else if !animate {
            amount.layer?.removeAnimation(forKey:"replacement")
        }

        let dark = button.effectiveAppearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
        let foreground = dark ? NSColor.white : NSColor.black
        amount.textColor = foreground
        leading.contentTintColor = foreground
        increment.textColor = dark ? NSColor(srgbRed:1,green:0.82,blue:0.30,alpha:1)
                                   : NSColor(srgbRed:0.54,green:0.32,blue:0.01,alpha:1)
        updateGain(gain,animate:animate && gainSample != nil)

        let height = button.bounds.height
        var x:CGFloat = 7
        leading.frame = NSRect(x:x,y:(height-18)/2,width:18,height:18)
        if !name.isEmpty { x += title.isEmpty ? 18 : 22 }
        let amountWidth = title.isEmpty ? 0 : textWidth(title,font:amountFont)
        let amountHeight = amount.fittingSize.height
        amount.frame = NSRect(x:x,y:(height-amountHeight)/2,width:amountWidth,height:amountHeight)
        x += amountWidth
        if let gainSample {
            x += 3
            let gainWidth = max(textWidth(gainSample,font:gainFont),
                                textWidth(increment.stringValue,font:gainFont))
            let gainHeight = increment.fittingSize.height
            increment.frame = NSRect(x:x,y:(height-gainHeight)/2-3,width:gainWidth,height:gainHeight)
            x += gainWidth
        } else {
            increment.frame = .zero
        }
        let length = x+7
        if item.length != length { item.length = length }
        content.frame = NSRect(x:0,y:0,width:length,height:height)
        let accessible = [name.isEmpty ? nil : accessibilityIcon(name),title,gain]
            .compactMap { $0 }.joined(separator:" ")
        button.setAccessibilityLabel(title.isEmpty ? dm("日进，金额已隐藏") : dm("日进 ") + accessible)
    }

    private func accessibilityIcon(_ name:String) -> String? {
        name.count == 1 ? name : nil
    }

    private func textWidth(_ text:String,font:NSFont) -> CGFloat {
        ceil((text as NSString).size(withAttributes:[.font:font]).width)+2
    }

    private func fadeReplacement(of view:NSView,animate:Bool) {
        view.layer?.removeAnimation(forKey:"replacement")
        guard animate else { return }
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.14
        fade.timingFunction = CAMediaTimingFunction(name:.easeOut)
        view.layer?.add(fade,forKey:"replacement")
    }

    private func updateGain(_ text:String?,animate:Bool) {
        guard let layer = increment.layer else { return }
        let wasVisible = gainText != nil
        gainText = text
        if let text, text != increment.stringValue {
            fadeReplacement(of:increment,animate:animate && wasVisible)
            increment.stringValue = text
        }
        let target:Float = text == nil ? 0 : 1
        guard layer.opacity != target || !animate else { return }
        let start = layer.presentation()?.opacity ?? layer.opacity
        layer.removeAnimation(forKey:"visibility")
        if !animate { layer.removeAnimation(forKey:"replacement") }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.opacity = target
        CATransaction.commit()
        if animate {
            let fade = CABasicAnimation(keyPath:"opacity")
            fade.fromValue = start
            fade.toValue = target
            fade.duration = target == 0 ? 0.22 : 0.14
            fade.timingFunction = CAMediaTimingFunction(name:.easeOut)
            layer.add(fade,forKey:"visibility")
        }
        if !animate && text == nil { increment.stringValue = "" }
    }
}

extension Controller {
    var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    var moving: Bool { effects.animated && !reduced && !hidden }
    var disguised: Bool { format.style == .speed || format.style == .energy }
    var batchActive: Bool { format.style == .batch && !hidden }
    func menuBarIncome(_ pay:Pay) -> Double {
        batchActive ? settlement.balance ?? pay.earned.roundedToCents : pay.earned
    }

    func sound(_ candidates: [Cue]) {
        guard !smoke, effects.sounds, !hidden, !disguised, !effects.panelOnly || pop.isShown,
              let cue = candidates.first(where:effects.cues.contains) else { return }
        _ = chimes.play(cue,settings:effects)
    }

    func resetFeedback() {
        settlement = Settlement()
        liveGain = nil
        reward = nil
        flash = nil
        chimes.stop()
    }

    func processFeedback(_ pay: Pay, key: String) {
        defer {
            previous = pay
            previousKey = key
            previousTime = now
        }
        let dt = now.timeIntervalSince(previousTime)
        guard !hidden else { return }
        guard let prior = previous, key == previousKey, (0..<5).contains(dt),
              pay.elapsed >= prior.elapsed, pay.elapsed-prior.elapsed <= 5 else {
            resetFeedback()
            if batchActive { settlement.advance(pay,range:format.interval) }
            return
        }
        if now >= flashUntil && flash != nil { flash = nil }
        if let reward, now.timeIntervalSince(reward.start) >= 1.6 { self.reward = nil }
        if format.style == .normal {
            liveGain = pay.incrementText(since:prior,mode:mode)
        }
        let before = menuBarIncome(prior)
        if batchActive { settlement.advance(pay,range:format.interval) }
        let award = format.highestAward(from:before,to:menuBarIncome(pay),monthBase:pay.daily*Double(pay.month.completed))
        var events = pay.cues(since:prior,awarded:award != nil)
        if batchActive && settlement.gain != nil && pay.elapsed > prior.elapsed {
            events.insert(.payout,at:0)
        }
        sound(events)
        let finish = events.contains(.off)
        if let award {
            let item = award.item
            reward = Pulse(text:item.unit + " +" + String(award.count),icon:item.unit)
            flash = dm("又赚到 {} 份 ", award.count) + item.localizedName
        } else if life.celebrate && finish {
            flash = [dm("今日劳动已售罄。"),dm("下班啦，接下来的时间归你。"),dm("今天的你，成功赎回了自己。"),dm("本日服务器即将停止响应。")].randomElement()
            if moving { reward = Pulse(text:dm("下班啦")) }
        } else if life.celebrate && moving && !batchActive {
            if let special = pay.milestone(since:prior) {
                flash = special
            } else if pay.crossings(since:prior,unit:effects.intensity.threshold) > 0 {
                flash = dm("今天已赚 ")+cash(pay.earned)
            } else { return }
            if format.style == .normal && reward?.icon == nil { reward = Pulse(text:"✦") }
        } else { return }
        flashUntil = now.addingTimeInterval(finish ? 5 : 3)
    }

    func statusIcon(_ pay: Pay) -> String {
        let normal = mode == .month ? "calendar" : mode == .time ? "clock" : "sun.horizon.fill"
        guard effects.icons else { return normal }
        let emoji = effects.emoji
        switch pay.state {
        case "未开工": return emoji ? "🌅" : "sunrise.fill"
        case "午休中": return emoji ? "🍱" : "fork.knife"
        case "晚餐休息中": return "🍚"
        case "休息日": return emoji ? "🌴" : "beach.umbrella.fill"
        case "已下班":
            if moment?.kind == .extra { return emoji ? "🌙" : "moon.stars.fill" }
            return emoji ? "✅" : "checkmark.circle.fill"
        default: break
        }
        if let activity = moment?.kind {
            switch activity {
            case .meeting: return emoji ? "💬" : "bubble.left.and.bubble.right.fill"
            case .breakTime: return emoji ? "🐟" : "fish.fill"
            case .relax: return emoji ? "☕" : "cup.and.saucer.fill"
            case .extra: return "moon.fill"
            }
        }
        if format.style == .normal && mode != .today { return normal }
        if remaining <= 600 { return emoji ? "⏳" : "hourglass" }
        let hour = Calendar.current.component(.hour,from:now)
        if hour >= 18 { return emoji ? "🌙" : "moon.fill" }
        if hour >= 13 { return emoji ? "☕" : "cup.and.saucer.fill" }
        return emoji ? "☀️" : "sun.max.fill"
    }

    var remaining: Int {
        let parts = Calendar.current.dateComponents([.hour,.minute,.second],from:now)
        return (plan.end - (parts.hour ?? 0)*60 - (parts.minute ?? 0))*60 - (parts.second ?? 0)
    }

    func drawStatus(_ pay: Pay?) {
        guard let pay, !hidden else {
            statusEffects.draw(item,title:ready ? "" : dm("日进"),icon:ready ? "eye.slash":"sun.horizon.fill")
            return
        }
        let title = batchActive ? cash(menuBarIncome(pay)) : format.label(pay,mode,hidden:false)
        let showsMoney = !disguised && (batchActive || mode != .time)
        let icon = disguised ? "" : (showsMoney ? reward?.icon : nil) ?? statusIcon(pay)
        let showGain = showsMoney && format.showsGain != false && pay.state == "计薪中"
        let gain = batchActive ? settlement.gain.map { "+" + cash($0) } : liveGain
        // Keep space for the gain even while it is transparent.
        let digits = !batchActive && mode == .today && pay.rate < 0.01 ? 3 : 2
        let longestInterval = batchActive ? format.interval.upperBound + 5 : 5
        let sample = "+" + cash(max(0.01,pay.rate*Double(longestInterval)),digits)
        statusEffects.draw(item,title:title,icon:icon,gain:showGain ? gain : nil,
                           gainSample:showGain ? sample : nil,animate:moving && !disguised)
    }
}
