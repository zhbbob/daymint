import SwiftUI

struct EffectsPage: View {
    @Environment(\.panelPalette) private var palette
    @ObservedObject var app: Controller
    @State var audio = false
    @State private var notice = ""
    @State private var previewCue = Cue.payout
    @State private var expanded = false
    var body: some View {
        VStack(alignment:.leading,spacing:13) {
            SectionTitle(name:dm("动效与声音"),back:app.back)
            Picker(dm("设置"),selection:$audio) {
                Text(dm("动效")).tag(false)
                Text(dm("声音")).tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            ScrollView {
                VStack(alignment:.leading,spacing:13) {
                    if audio { audioSettings } else { motionSettings }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,2)
            }.frame(height:278)
        }.padding(20).frame(width:344).foregroundStyle(palette.ink).background(palette.paper).tint(palette.moss)
    }
    @ViewBuilder var motionSettings: some View {
        Picker(dm("强度"),selection:$app.effects.intensity) {
            ForEach(Intensity.allCases,id:\.self) { Text($0.rawValue.daymintLocalized) }
        }.pickerStyle(.segmented)
        HStack {
            Toggle(dm("状态图标"),isOn:$app.effects.icons)
            Spacer()
            Toggle("Emoji",isOn:$app.effects.emoji).disabled(!app.effects.icons)
        }
        Toggle(dm("数字滚动"),isOn:$app.effects.rolling)
        if app.reduced {
            Text(dm("系统已开启「减少动态效果」")).foregroundStyle(palette.moss)
        } else if app.effects.animated {
            Toggle(dm("小票打印动画"),isOn:$app.effects.printing)
        }
        Toggle(dm("收入里程碑与下班庆祝"),isOn:Binding(get:{app.life.celebrate},set:{ enabled in
            var life = app.life
            life.celebrate = enabled
            app.updateLife(life)
        }))
    }
    @ViewBuilder var audioSettings: some View {
        Toggle(dm("开启音效"),isOn:$app.effects.sounds)
        if app.effects.sounds {
            Picker(dm("音色"),selection:$app.effects.tone) {
                ForEach(Tone.allCases,id:\.self) { Text($0.rawValue.daymintLocalized) }
            }.pickerStyle(.segmented)
            HStack {
                Text(dm("音量"))
                Slider(value:$app.effects.volume,in:0...1).accessibilityLabel(dm("音量"))
                Text("\(Int((app.effects.volume*100).rounded()))%").monospacedDigit().frame(width:40,alignment:.trailing)
            }
            Toggle(dm("仅耳机播放"),isOn:$app.effects.headphones).onChange(of:app.effects.headphones) { notice = "" }
            Toggle(dm("仅面板展开时播放"),isOn:$app.effects.panelOnly)
            HStack {
                Picker(dm("试听"),selection:$previewCue) {
                    ForEach(Cue.allCases,id:\.self) { Text($0.rawValue.daymintLocalized) }
                }.labelsHidden()
                Button(dm("试听")) {
                    if app.disguised {
                        notice = dm("伪装模式已静音")
                    } else if app.effects.headphones && !OutputRoute.headphones {
                        notice = dm("未识别到耳机，已静音")
                    } else {
                        notice = app.chimes.play(previewCue,settings:app.effects,preview:true) ? "" : dm("音效播放失败")
                    }
                }
            }
            if !notice.isEmpty { Text(notice).font(.caption).foregroundStyle(palette.moss) }
            DisclosureGroup(dm("选择提示事件"),isExpanded:$expanded) {
                LazyVGrid(columns:[GridItem(.flexible(),alignment:.leading),GridItem(.flexible(),alignment:.leading)],spacing:10) {
                    ForEach(Cue.allCases,id:\.self) { cue in
                        Toggle(cue.rawValue.daymintLocalized,isOn:Binding(get:{app.effects.cues.contains(cue)},set:{ enabled in
                            if enabled { app.effects.cues.insert(cue) }
                            else { app.effects.cues.remove(cue) }
                        })).font(.callout)
                    }
                }.padding(.top,8)
            }
        } else {
            Text(dm("开启后可试听四种音色，按事件选择提示音。")).font(.callout).foregroundStyle(palette.moss)
        }
    }
}

struct AmountHeading: View {
    @Environment(\.panelPalette) private var palette
    let title: String
    let feedback: String?
    let animated: Bool

    var body: some View {
        HStack(spacing:5) {
            if let feedback {
                if feedback == "✦" {
                    Label(dm("收入里程碑"),systemImage:"sparkle")
                } else {
                    Text(feedback).monospacedDigit()
                        .foregroundStyle(feedback.hasPrefix("+") ? adaptive(0x895200,0xffd14d) : palette.ink)
                }
            } else {
                Text(title)
                Image(systemName:"arrow.left.arrow.right").font(.system(size:10))
            }
        }
        .font(.system(size:12,weight:.medium))
        .foregroundStyle(feedback == nil ? palette.moss : palette.ink)
        .frame(height:16)
        .keyframeAnimator(initialValue:0.0,trigger:feedback) { view, progress in
            view.opacity(animated ? 1 - progress * 0.65 : 1)
                .offset(y:animated ? progress * 3 : 0)
        } keyframes:{ _ in
            LinearKeyframe(1,duration:0)
            CubicKeyframe(0,duration:0.28)
        }.clipped()
    }
}

struct ProgressShine: View {
    @State private var end = false
    var body: some View {
        GeometryReader { geometry in
            LinearGradient(colors:[.clear,.white.opacity(0.48),.clear],startPoint:.leading,endPoint:.trailing)
                .frame(width:48)
                .offset(x:end ? geometry.size.width : -48)
                .onAppear { withAnimation(.easeInOut(duration:0.65)) { end = true } }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ActivityMark: View {
    let kind: Activity
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/15)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate * 2.8
            let wave = sin(phase)
            ZStack {
                switch kind {
                case .meeting:
                    Image(systemName:"bubble.left.fill").offset(x:-4,y:wave*1.8+2)
                    Image(systemName:"bubble.right.fill").offset(x:4,y:-wave*1.8-3).opacity(0.65-0.3*wave)
                case .breakTime:
                    Image(systemName:"fish.fill").offset(x:wave*4,y:sin(phase*2)).rotationEffect(.degrees(wave*7))
                case .relax:
                    Image(systemName:"cup.and.saucer.fill").offset(y:2)
                    Image(systemName:"wind").font(.system(size:8)).rotationEffect(.degrees(-90))
                        .offset(y:-7-wave*2).opacity(0.5+wave*0.45)
                case .extra:
                    Image(systemName:"moon.fill")
                    Image(systemName:"sparkle").font(.system(size:8)).offset(x:5,y:-5).opacity(0.5+wave*0.5)
                }
            }.frame(width:21,height:24)
        }.accessibilityHidden(true)
    }
}
