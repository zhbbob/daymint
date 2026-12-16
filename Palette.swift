import SwiftUI

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = PanelPalette.graphite
}
extension EnvironmentValues {
    var panelPalette: PanelPalette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
extension PanelPalette {
    var paper: Color {
        switch self {
        case .sage: return adaptive(0xfaf8ef,0x12251f)
        case .blue: return adaptive(0xf2f6fa,0x17232f)
        case .clay: return adaptive(0xfcf4ed,0x2e211e)
        case .graphite: return adaptive(0xf6f5f3,0x232325)
        }
    }
    var ink: Color {
        switch self {
        case .sage: return adaptive(0x1a362e,0xf8eed5)
        case .blue: return adaptive(0x1a354a,0xe6f0fa)
        case .clay: return adaptive(0x492c25,0xffefe6)
        case .graphite: return adaptive(0x262628,0xf4f3ef)
        }
    }
    var moss: Color {
        switch self {
        case .sage: return adaptive(0x245c4c,0x9fdbc1)
        case .blue: return adaptive(0x315e83,0xa9cde8)
        case .clay: return adaptive(0x884737,0xf2b69e)
        case .graphite: return adaptive(0x56555a,0xc6c5cb)
        }
    }
}
struct PanelColors<Content: View>: View {
    @ObservedObject var app: Controller
    let content: Content
    var body: some View {
        content.environment(\.panelPalette,app.life.palette ?? .graphite)
            .environment(\.locale,app.language.locale)
    }
}

struct PanelPage<Content: View>: View {
    @Environment(\.panelPalette) private var palette
    let content: Content
    let height: CGFloat
    var body: some View {
        ViewThatFits(in:.vertical) {
            content.fixedSize(horizontal:false,vertical:true)
            ScrollView { content.fixedSize(horizontal:false,vertical:true) }
        }
        .frame(width:344,height:height,alignment:.top)
        .background(palette.paper)
    }
}
