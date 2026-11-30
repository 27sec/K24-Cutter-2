import SwiftUI

struct ControlPanel: View {
    @EnvironmentObject var model: EditorModel

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                TimelineBar()
                    .frame(height: 62)
                zoomControls
            }

            // Marks + current time
            HStack(spacing: 14) {
                Button { if let t = model.markIn { model.seek(to: t) } } label: {
                    Text(model.fmt(model.markIn)).font(.system(size: 26, design: .monospaced))
                }
                .buttonStyle(.plain)
                .frame(width: 240, alignment: .trailing)
                .help("Start mark — click to go there")

                Button { model.setMarkIn() } label: { Image(systemName: "chevron.left.to.line") }
                    .buttonStyle(.big)
                    .help("Set START mark at cursor  ( [ or I )")

                TimeField()

                Button { model.setMarkOut() } label: { Image(systemName: "chevron.right.to.line") }
                    .buttonStyle(.big)
                    .help("Set END mark at cursor  ( ] or O )")

                Button { if let t = model.markOut { model.seek(to: t) } } label: {
                    Text(model.fmt(model.markOut)).font(.system(size: 26, design: .monospaced))
                }
                .buttonStyle(.plain)
                .frame(width: 240, alignment: .leading)
                .help("End mark — click to go there")
            }
            .controlSize(.large)

            // Transport
            HStack(spacing: 10) {
                group {
                    tb("backward.end.fill", "Go to start (Home)") { model.goToStart() }
                    tb("gobackward.60", "Back 1 minute (PgUp)") { model.jump(seconds: -60) }
                }
                group {
                    jb(-10, "Back 10 s (⌥← / J)")
                    jb(-5, "Back 5 s")
                    jb(-1, "Back 1 s (⇧←)")
                }
                group {
                    tb("backward.frame.fill", "Previous frame (←)") { model.step(frames: -1) }
                }
                Button { model.togglePlay() } label: {
                    Image(systemName: model.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 68))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .help("Play / Pause (Space)")
                group {
                    tb("forward.frame.fill", "Next frame (→)") { model.step(frames: 1) }
                }
                group {
                    jb(1, "Forward 1 s (⇧→)")
                    jb(5, "Forward 5 s")
                    jb(10, "Forward 10 s (⌥→ / L)")
                }
                group {
                    tb("goforward.60", "Forward 1 minute (PgDn)") { model.jump(seconds: 60) }
                    tb("forward.end.fill", "Go to end (End)") { model.goToEnd() }
                }
            }

            // Actions
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(.secondary)
                    Slider(value: $model.volume, in: 0...1).frame(width: 110)
                }
                Button("Clear Marks") { model.clearMarks() }
                    .buttonStyle(.big)
                    .disabled(model.markIn == nil && model.markOut == nil)
                Button("Update Segment") { model.updateSelectedSegment() }
                    .buttonStyle(.big)
                    .disabled(model.selection.count != 1 || model.markedRange == nil)
                    .help("Replace the selected segment with the current START/END marks")
                Spacer()
                Button {
                    model.addSegment()
                } label: { Label("Add Segment (A)", systemImage: "plus.rectangle.on.rectangle") }
                    .buttonStyle(.big)
                    .disabled(model.markedRange == nil)
                Button {
                    model.stopPlayback()
                    model.showExport = true
                } label: { Label("Export…", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.bigProminent)
                    .disabled(model.exportSegments.isEmpty)
                Spacer().frame(width: 130)
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .disabled(model.info == nil)
    }

    /// Zoom − / level / + / Fit, to the right of the timeline.
    private var zoomControls: some View {
        group {
            tb("minus.magnifyingglass", "Zoom out timeline (−)") { model.zoomOut() }
                .disabled(model.zoom <= 1)
            Button { model.zoomToFit() } label: {
                Text(zoomLabel)
                    .font(.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit())
                    .frame(width: 96, height: 52)
            }
            .buttonStyle(.borderless)
            .help("Visible span of the timeline — click to fit the whole file (0)")
            tb("plus.magnifyingglass", "Zoom in timeline (+) — zoom far enough to pick single frames") { model.zoomIn() }
                .disabled(model.zoom >= model.maxZoom)
        }
    }

    private var zoomLabel: String {
        guard model.info != nil, model.zoom > 1 else { return "Fit" }
        let span = model.viewSpan
        let frames = span * model.fps
        if frames < 300 { return "\(Int(frames.rounded())) f" }
        if span < 120 { return "\(Int(span.rounded())) s" }
        return "\(Int((span / 60).rounded())) min"
    }

    @ViewBuilder private func group<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        HStack(spacing: 8) { c() }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
    }

    /// Jump button labelled with its offset, e.g. "−5s" / "+10s".
    private func jb(_ secs: Int, _ help: String) -> some View {
        Button { model.jump(seconds: Double(secs)) } label: {
            Text(secs < 0 ? "−\(-secs)s" : "+\(secs)s")
                .font(.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit())
                .frame(width: 68, height: 52)
        }
        .buttonStyle(.borderless)
        .help(help)
    }

    private func tb(_ icon: String, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 30)).frame(width: 60, height: 52)
        }
        .buttonStyle(.borderless)
        .help(help)
    }
}

/// NSTextField that only becomes first responder when clicked, so AppKit never
/// auto-focuses it (e.g. after a sheet closes) and steals the editing shortcuts.
final class ClickToEditField: NSTextField {
    var allowFocus = false
    override var acceptsFirstResponder: Bool { allowFocus && super.acceptsFirstResponder }
    override func mouseDown(with event: NSEvent) {
        allowFocus = true
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }
    override func cancelOperation(_ sender: Any?) {   // Esc leaves the field
        window?.makeFirstResponder(nil)
    }
}

/// Editable current-time field (HH:MM:SS.ff). Shows the cursor when not being edited.
struct TimeField: NSViewRepresentable {
    @EnvironmentObject var model: EditorModel

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var model: EditorModel
        var editing = false
        init(model: EditorModel) { self.model = model }
        func controlTextDidBeginEditing(_ obj: Notification) { editing = true }
        func controlTextDidEndEditing(_ obj: Notification) {
            editing = false
            guard let f = obj.object as? NSTextField else { return }
            (f as? ClickToEditField)?.allowFocus = false
            let movement = obj.userInfo?["NSTextMovement"] as? Int
            if movement == NSTextMovement.return.rawValue {
                if let t = TimeFmt.parse(f.stringValue, fps: model.fps) { model.seek(to: t) } else { NSSound.beep() }
                f.window?.makeFirstResponder(nil)
            }
            f.stringValue = model.fmt(model.cursor)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeNSView(context: Context) -> NSTextField {
        let f = ClickToEditField()
        f.font = .monospacedSystemFont(ofSize: 18, weight: .semibold)
        f.alignment = .center
        f.bezelStyle = .roundedBezel
        f.delegate = context.coordinator
        f.toolTip = "Type a time (HH:MM:SS.ff or seconds) and press Return to jump"
        f.translatesAutoresizingMaskIntoConstraints = false
        f.widthAnchor.constraint(equalToConstant: 160).isActive = true
        return f
    }

    func updateNSView(_ f: NSTextField, context: Context) {
        context.coordinator.model = model
        if !context.coordinator.editing {
            let s = model.fmt(model.cursor)
            if f.stringValue != s { f.stringValue = s }
        }
    }
}

// MARK: - Timeline

struct TimelineBar: View {
    @EnvironmentObject var model: EditorModel

    private let barH: CGFloat = 34

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let v0 = model.viewStart
            let span = max(model.viewSpan, 0.001)
            let x: (Double) -> CGFloat = { CGFloat(($0 - v0) / span) * w }
            let t: (CGFloat) -> Double = { v0 + Double($0 / w) * span }

            Canvas { ctx, size in
                let bar = CGRect(x: 0, y: 8, width: size.width, height: barH - 16)
                ctx.clip(to: Path(CGRect(origin: .zero, size: size)))
                ctx.fill(Path(roundedRect: bar, cornerRadius: 3), with: .color(Color(red: 0.75, green: 0.25, blue: 0.25)))
                for s in model.segments where x(s.end) >= 0 && x(s.start) <= w {
                    let r = CGRect(x: x(s.start), y: bar.minY, width: max(1, x(s.end) - x(s.start)), height: bar.height)
                    ctx.fill(Path(r), with: .color(model.selection.contains(s.id) ? Color(red: 0.2, green: 0.9, blue: 0.35) : Color(red: 0.15, green: 0.68, blue: 0.25)))
                }
                if let i = model.markIn {
                    let o = model.markOut ?? model.cursor
                    if o > i {
                        let r = CGRect(x: x(i), y: bar.minY, width: max(1, x(o) - x(i)), height: bar.height)
                        ctx.fill(Path(r), with: .color(Color.blue.opacity(0.55)))
                    }
                    bracket(&ctx, x(i), barH, left: true)
                }
                if let o = model.markOut { bracket(&ctx, x(o), barH, left: false) }

                drawRuler(&ctx, size: size, v0: v0, span: span, x: x)

                // cursor: as wide as one frame when zoomed in that far
                let frameW = CGFloat(1 / model.fps / span) * w
                let cw = max(8, frameW)
                let cx = x(model.cursor)
                let cr = CGRect(x: frameW > 8 ? cx : cx - 4, y: 2, width: cw, height: barH - 4)
                ctx.fill(Path(roundedRect: cr, cornerRadius: 2), with: .color(.white.opacity(frameW > 8 ? 0.55 : 1)))
                ctx.stroke(Path(roundedRect: cr, cornerRadius: 2), with: .color(.black.opacity(0.6)), lineWidth: 1)
                if frameW > 8 {
                    ctx.fill(Path(CGRect(x: cx - 1, y: 0, width: 2, height: size.height)), with: .color(.yellow))
                }
            }
            .frame(width: w, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                model.seek(to: t(g.location.x))
            })
            .simultaneousGesture(MagnificationGesture()
                .onChanged { m in
                    let base = model.pinchBase ?? model.zoom
                    if model.pinchBase == nil { model.pinchBase = base }
                    model.setZoom(base * Double(m))
                }
                .onEnded { _ in model.pinchBase = nil })
            .background(ScrollCatcher { dx, dy in
                // horizontal swipe / wheel pans; ⌘ or ⌥ + vertical wheel zooms
                if NSEvent.modifierFlags.contains(.command) || NSEvent.modifierFlags.contains(.option) {
                    model.setZoom(model.zoom * pow(1.01, Double(dy)))
                } else {
                    let d = abs(dx) > abs(dy) ? dx : dy
                    model.panTimeline(by: -Double(d) / Double(w) * span)
                }
            })
        }
        .help("Red = removed, green = kept, blue = START→END. Zoom with + / − / 0, pinch, or ⌘-scroll; scroll to pan.")
    }

    /// Time ruler under the bar. Zoomed in far enough it shows one tick per frame.
    private func drawRuler(_ ctx: inout GraphicsContext, size: CGSize, v0: Double, span: Double, x: (Double) -> CGFloat) {
        let fps = model.fps
        let fd = 1 / fps
        let w = size.width
        let pxPerSec = Double(w) / span
        let top = barH + 2
        // label step: smallest "nice" interval with ≥ 90 px between labels
        let steps: [Double] = [1, 2, 5, 10, 15].map { $0 * fd } +
            [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600]
        let major = steps.first { $0 * pxPerSec >= 90 } ?? 3600
        let minor = steps.last { $0 < major && $0 * pxPerSec >= 6 && (major / $0).rounded() == major / $0 }
            ?? (fd * pxPerSec >= 6 ? fd : nil)

        if let minor {
            var p = Path()
            var tt = (v0 / minor).rounded(.down) * minor
            while tt <= v0 + span {
                let px = x(tt); p.move(to: CGPoint(x: px, y: top)); p.addLine(to: CGPoint(x: px, y: top + 6))
                tt += minor
            }
            ctx.stroke(p, with: .color(.secondary), lineWidth: 1)
        }
        var p = Path()
        var tt = (v0 / major).rounded(.down) * major
        while tt <= v0 + span + major {
            let px = x(tt)
            p.move(to: CGPoint(x: px, y: top)); p.addLine(to: CGPoint(x: px, y: top + 11))
            let label = major < 1 ? model.fmt(tt) : TimeFmt.string(tt, fps: fps).components(separatedBy: ".").first ?? ""
            ctx.draw(Text(label).font(.system(size: 13, design: .monospaced)).foregroundColor(.secondary),
                     at: CGPoint(x: px + 3, y: top + 12), anchor: .topLeading)
            tt += major
        }
        ctx.stroke(p, with: .color(.primary.opacity(0.8)), lineWidth: 1.5)
    }

    private func bracket(_ ctx: inout GraphicsContext, _ x: CGFloat, _ h: CGFloat, left: Bool) {
        var p = Path()
        let d: CGFloat = left ? 5 : -5
        p.move(to: CGPoint(x: x + d, y: 1))
        p.addLine(to: CGPoint(x: x, y: 1))
        p.addLine(to: CGPoint(x: x, y: h - 1))
        p.addLine(to: CGPoint(x: x + d, y: h - 1))
        ctx.stroke(p, with: .color(.primary), lineWidth: 2)
    }
}

/// Transparent view that reports scroll-wheel / trackpad deltas while the pointer is over it.
/// Uses a local event monitor so it works even though SwiftUI content sits on top.
struct ScrollCatcher: NSViewRepresentable {
    let onScroll: (CGFloat, CGFloat) -> Void
    init(_ onScroll: @escaping (CGFloat, CGFloat) -> Void) { self.onScroll = onScroll }

    final class V: NSView {
        var onScroll: ((CGFloat, CGFloat) -> Void)?
        private var monitor: Any?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
                guard let self, let win = self.window, e.window === win, win.attachedSheet == nil else { return e }
                let p = self.convert(e.locationInWindow, from: nil)
                guard self.bounds.contains(p) else { return e }
                let k: CGFloat = e.hasPreciseScrollingDeltas ? 1 : 10
                self.onScroll?(e.scrollingDeltaX * k, e.scrollingDeltaY * k)
                return nil
            }
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
    func makeNSView(context: Context) -> V { let v = V(); v.onScroll = onScroll; return v }
    func updateNSView(_ v: V, context: Context) { v.onScroll = onScroll }
}

// MARK: - Big buttons (2× the standard large control size)

/// Push button drawn at twice the size of a `.large` macOS button:
/// 26 pt text (vs 13 pt) and ~56 pt tall (vs ~28 pt).
struct BigButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        BigButtonBody(configuration: configuration, prominent: prominent)
    }
}

private struct BigButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 26, weight: prominent ? .semibold : .regular))
            .lineLimit(1)
            .padding(.horizontal, 22)
            .frame(minHeight: 56)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 11)
                    .fill(prominent ? Color.accentColor : Color.primary.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11)
                    .fill(Color.black.opacity(configuration.isPressed ? 0.18 : 0))
            )
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(RoundedRectangle(cornerRadius: 11))
    }
}

extension ButtonStyle where Self == BigButtonStyle {
    static var big: BigButtonStyle { BigButtonStyle() }
    static var bigProminent: BigButtonStyle { BigButtonStyle(prominent: true) }
}
