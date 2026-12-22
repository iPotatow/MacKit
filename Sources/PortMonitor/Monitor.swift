// Adapted from diegobruegger-prog/cablepeek @ 830b1af. See LICENSE-CablePeek.
import SwiftUI
import AppKit
import IOKit

struct Card: View {
    let p: PortState; let settled: Bool; let left: Bool
    var interactive = false
    var decor: Decor = .none
    var since = Date()
    @State private var state = ""   // "", busy, ok, fail
    @State private var output: String?
    var title: String {
        if let output { return p.speedText.map { "\($0) · \(output)" } ?? output }
        return p.speedText ?? (settled ? L("Keine Daten", "No data", "暂无数据") : L("Erkenne …", "Detecting …", "正在检测…"))
    }
    var volumes: [String] { p.devices.flatMap(\.volumes) }
    func eject() {
        state = "busy"
        Eject.run(volumes) { state = $0 ? "ok" : "fail" }
    }
    @ViewBuilder var ejectPart: some View {
        if state == "busy" { ProgressView().controlSize(.small).frame(width: 28) }
        else if state == "ok" { Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).frame(width: 28) }
        else {
            Button(action: eject) {
                Image(systemName: "eject.fill").font(.system(size: 12)).frame(width: 28, height: 28)
                    .background(Circle().fill(.primary.opacity(0.1))).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(L("Auswerfen: ", "Eject: ", "推出：") + volumes.joined(separator: ", "))
            .accessibilityLabel(L("Auswerfen", "Eject", "推出"))
        }
    }
    var line: String {
        switch state {
        case "busy": return L("Wird ausgeworfen …", "Ejecting …", "正在推出…")
        case "ok": return L("Ausgeworfen, Kabel kann raus", "Ejected, safe to unplug", "已推出，可以安全拔出")
        case "fail": return L("In Gebrauch, nicht ausgeworfen", "In use, not ejected", "设备正在使用，无法推出")
        default: return p.verdict ?? p.detail
        }
    }
    /// Charger without USB-PD: same lightning bolt, just orange.
    var slowCharge: Bool { p.main == nil && !p.isThunderbolt && p.charger?.pd == false }
    var slowScreen: Bool { p.main == nil && p.screen?.slow == true }
    var color: Color { p.slowStorage || slowCharge || slowScreen ? .orange : (p.speedText == nil ? .secondary : .green) }
    var body: some View {
        HStack(spacing: 11) {
            DecorIcon(decor: decor, since: since, color: color) {
                Image(systemName: p.sdMBs != nil ? "sdcard.fill" : p.slowStorage ? "exclamationmark" : (p.main == nil && p.screen != nil && !p.isThunderbolt) ? "display" : (p.speedText == nil ? "cable.connector" : "bolt.fill"))
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(color).frame(width: 18)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
                    .task {
                        guard p.controllerID != nil, p.charger == nil else { return }
                        while !Task.isCancelled {
                            output = await Task.detached { [p] in p.outputText(short: true) }.value
                            try? await Task.sleep(for: .seconds(1))
                        }
                    }
                if settled || p.speedText != nil {
                    Text(line).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    if p.verdict != nil && state.isEmpty { Text(p.detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
                }
                // Hovered with several devices behind a hub or dock: each one with its own speed.
                if interactive && p.sdMBs == nil && p.listed.count > 1 {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(p.listed.prefix(6).enumerated()), id: \.offset) { _, d in
                            HStack(spacing: 6) {
                                Text(d.volumes.isEmpty ? d.name : d.volumes.joined(separator: ", ")).lineLimit(1)
                                Spacer(minLength: 8)
                                Text(PortState.fmt(d.bps)).monospacedDigit().foregroundStyle(d.bps < 1e9 && !d.volumes.isEmpty ? .orange : .secondary)
                            }
                        }
                        if p.listed.count > 6 {
                            let remaining = p.listed.count - 6
                            Text(L("und \(remaining) weitere", "and \(remaining) more", "另有 \(remaining) 台设备"))
                        }
                    }
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .frame(maxWidth: 280).padding(.top, 4)
                }
            }
            if interactive && !volumes.isEmpty { ejectPart }
        }
        .padding(.horizontal, 15).padding(.vertical, 10)
        // Seasonal particles sit behind the text, on the glass.
        .background(DecorLayer(decor: decor, since: since).clipShape(RoundedRectangle(cornerRadius: 20)))
        .modifier(Glass())
        .fixedSize()
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: left ? .leading : .trailing)
    }
}
/// Small glass indicator on the edge: shows where you can hover. Clicks pass through.
struct Hint: View {
    var body: some View {
        Group {
            if #available(macOS 26, *) { Capsule().fill(.white.opacity(0.08)).glassEffect(.regular, in: .capsule) }
            else { Capsule().fill(.ultraThinMaterial) }
        }
        // Outlined in light and dark so it stays visible on any background.
        .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 0.5).padding(0.5))
        .overlay(Capsule().strokeBorder(.black.opacity(0.22), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.25), radius: 1.5)
        .frame(width: 6, height: 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
/// First click takes effect immediately without bringing the app to the foreground.
final class CardHost: NSHostingView<Card> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }
struct Glass: ViewModifier {
    @Environment(\.plainGlass) var plain
    func body(content: Content) -> some View {
        if plain { content.background(Color(white: 0.16).opacity(0.92), in: RoundedRectangle(cornerRadius: 20)).environment(\.colorScheme, .dark) }
        else if #available(macOS 26, *) { content.glassEffect(.regular, in: .rect(cornerRadius: 20)) }
        else { content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20)) }
    }
}

@MainActor final class Overlay {
    private var panels: [Int: NSPanel] = [:]
    /// When each card appeared, so its animation plays once and is not restarted by updates.
    private var born: [Int: Date] = [:]
    /// Christmas hat and snow from 1 to 26 December, see Anim.swift.
    static var decor: Decor { Decor.forToday() }
    private var timers: [Int: Timer] = [:]
    private var hints: [Int: NSPanel] = [:]
    static var hintsOn: Bool {
        get { UserDefaults.standard.object(forKey: "MacKit.portMonitor.edgeHints") as? Bool ?? true }   // Default: on
        set { UserDefaults.standard.set(newValue, forKey: "MacKit.portMonitor.edgeHints") }
    }
    private var lastPorts: [PortState] = []
    var anyVisible: Bool { !panels.isEmpty }
    /// Hint for each occupied port when its card is not open.
    func syncHints(_ ports: [PortState]) {
        lastPorts = ports
        var want: Set<Int> = []
        for p in ports where Self.hintsOn && p.active && panels[p.number] == nil {
            guard let f = Self.frame(p), let s = Self.screen() else { continue }
            want.insert(p.number)
            let r = NSRect(x: Self.left(p) ? s.frame.minX : s.frame.maxX - 14, y: f.midY - 26, width: 14, height: 52)
            let w = hints[p.number] ?? {
                let w = NSPanel(contentRect: r, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false
                w.level = .statusBar; w.ignoresMouseEvents = true; w.hidesOnDeactivate = false
                // No .fullScreenAuxiliary: markers stay off full-screen apps such as videos and slides.
                w.collectionBehavior = [.canJoinAllSpaces, .stationary]
                w.contentView = NSHostingView(rootView: Hint())
                hints[p.number] = w; return w
            }()
            if w.frame != r { w.setFrame(r, display: true) }
            w.orderFrontRegardless()
        }
        for (n, w) in hints where !want.contains(n) { w.orderOut(nil); hints[n] = nil }
    }
    /// Cached: looked up on every mouse move otherwise. Cleared when displays change.
    private static var cachedScreen: NSScreen??
    static func screenChanged() { cachedScreen = nil }
    static func screen() -> NSScreen? {
        if let c = cachedScreen { return c }
        let s = findScreen(); cachedScreen = .some(s); return s
    }
    private static func findScreen() -> NSScreen? {
        NSScreen.screens.first {
            guard let id = $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
            return CGDisplayIsBuiltin(id.uint32Value) != 0
        } ?? NSScreen.main
    }
    static let size = NSSize(width: 420, height: 200)
    static func left(_ p: PortState) -> Bool { !p.location.hasPrefix("right") && p.location != "sd" }
    static func frame(_ p: PortState) -> NSRect? {
        guard let s = screen() else { return nil }
        let l = p.location
        // The ports are at the back of the case, so at the bottom of the screen near the hinge.
        // If the location is unknown, stack by number to avoid overlap.
        // The SD slot is at the front right, so lower than the right USB-C port.
        let dy: CGFloat = l == "sd" ? 20 : l == "magsafe" ? 230 : l.hasSuffix("back") ? 150 : l.hasSuffix("front") ? 70 : l == "left" || l == "right" ? 110 : 70 + 80 * CGFloat(p.number - 1)
        // The window is taller than the card so a device list fits; keep its centre where it was.
        return NSRect(origin: NSPoint(x: left(p) ? s.frame.minX : s.frame.maxX - size.width, y: s.frame.minY + dy - (size.height - 100) / 2), size: size)
    }
    /// Narrow strip along the edge that reveals the display.
    static func edge(_ p: PortState) -> NSRect? {
        guard let f = frame(p) else { return nil }
        return NSRect(x: left(p) ? f.minX - 1 : f.maxX - 5, y: f.midY - 35, width: 6, height: 70)
    }
    /// Visible card (excluding the empty part of the window).
    func card(_ p: PortState) -> NSRect? {
        guard let f = Self.frame(p), let w = panels[p.number] else { return nil }
        let fit = (w.contentView as? NSHostingView<Card>)?.fittingSize ?? NSSize(width: 300, height: 108)
        let cw = min(f.width, fit.width), ch = max(80, min(f.height, fit.height))
        return NSRect(x: Self.left(p) ? f.minX - 1 : f.maxX - cw, y: f.midY - ch / 2, width: cw + 1, height: ch)
    }
    func visible(_ n: Int) -> Bool { panels[n] != nil }
    func hideSoon(_ n: Int, _ t: Double) {
        timers[n]?.invalidate()
        timers[n] = Timer.scheduledTimer(withTimeInterval: t, repeats: false) { _ in MainActor.assumeIsolated { self.hide(n) } }
    }
    func show(_ p: PortState, settled: Bool, seconds: Double = 4, interactive: Bool = false) {
        guard let target = Self.frame(p) else { return }
        let left = Self.left(p), size = Self.size
        let end = target.origin
        let fresh = panels[p.number] == nil
        let w = panels[p.number] ?? {
            let w = NSPanel(contentRect: NSRect(origin: end, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false
            w.level = .statusBar; w.ignoresMouseEvents = true; w.hidesOnDeactivate = false
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panels[p.number] = w; return w
        }()
        // Clickable only while hovered (eject); otherwise clicks pass through.
        w.ignoresMouseEvents = !interactive
        if fresh { born[p.number] = Date() }
        w.contentView = CardHost(rootView: Card(p: p, settled: settled, left: left, interactive: interactive,
                                                decor: Self.decor, since: born[p.number] ?? Date()))
        if fresh {
            w.setFrame(NSRect(origin: NSPoint(x: end.x + (left ? -24 : 24), y: end.y), size: size), display: true)
            w.alphaValue = 0
        }
        w.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.3; c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            w.animator().alphaValue = 1
            w.animator().setFrame(NSRect(origin: end, size: size), display: true)
        }
        timers[p.number]?.invalidate()
        let n = p.number
        timers[n] = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
            MainActor.assumeIsolated { self.hide(n) }
        }
        if fresh { syncHints(lastPorts) }
    }
    func hide(_ n: Int) {
        timers[n]?.invalidate()
        guard let w = panels.removeValue(forKey: n) else { return }
        syncHints(lastPorts)
        // Ordering the panel out alone leaves the card's power sampling task running.
        NSAnimationContext.runAnimationGroup({ c in c.duration = 0.35; w.animator().alphaValue = 0 },
                                             completionHandler: { MainActor.assumeIsolated { w.orderOut(nil); w.contentView = nil } })
    }

    func reset() {
        for timer in timers.values { timer.invalidate() }
        for panel in Array(panels.values) + Array(hints.values) {
            panel.orderOut(nil)
            panel.contentView = nil
        }
        panels.removeAll()
        hints.removeAll()
        timers.removeAll()
        born.removeAll()
        lastPorts = []
    }
}

@MainActor public enum PortMonitoring {
    private static var monitor: Monitor?
    public static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: "MacKit.portMonitor.enabled") }
        set {
            UserDefaults.standard.set(newValue, forKey: "MacKit.portMonitor.enabled")
            applyPreferences()
        }
    }

    public static func applyPreferences() {
        if enabled && monitor == nil {
            monitor = Monitor()
            monitor?.start()
        } else if !enabled {
            stop()
        }
    }

    public static func stop() {
        monitor?.stop()
        monitor = nil
    }

    public static func showConnections() { monitor?.showAll() }
}

@MainActor private final class Monitor: NSObject, NSMenuDelegate {
    private var events: [Any] = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    var item: NSStatusItem!
    let overlay = Overlay()
    var ports: [PortState] = []
    var connectedAt: [Int: Date] = [:]
    var shown: [Int: String] = [:]
    var pending = false
    var notify: IONotificationPortRef?
    var iters: [io_iterator_t] = []


    func stop() {
        tick?.invalidate()
        poll?.invalidate()
        dwell?.timer.invalidate()
        for event in events { NSEvent.removeMonitor(event) }
        for (center, token) in observers { center.removeObserver(token) }
        for iterator in iters { IOObjectRelease(iterator) }
        if let notify { IONotificationPortDestroy(notify) }
        overlay.reset()
        NSStatusBar.system.removeStatusItem(item)
        item = nil
    }

    func start() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        ports = Hardware.scan(); icon()

        Overlay.screenChanged()
        overlay.syncHints(ports)
        listen()
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.mouse(NSEvent.mouseLocation) }
        }) { events.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.mouse(NSEvent.mouseLocation) }
            return event
        }) { events.append(local) }
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            let token = ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.soon() }
            }
            observers.append((ws, token))
        }
        let center = NotificationCenter.default
        let screen = center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { Overlay.screenChanged(); self?.soon() }
        }
        observers.append((center, screen))
        schedule()
    }
    func listen() {
        notify = IONotificationPortCreate(kIOMainPortDefault)
        guard let notify, let source = IONotificationPortGetRunLoopSource(notify) else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source.takeUnretainedValue(), .commonModes)
        let cb: IOServiceMatchingCallback = { ctx, it in
            while case let e = IOIteratorNext(it), e != 0 { IOObjectRelease(e) }
            MainActor.assumeIsolated { Unmanaged<Monitor>.fromOpaque(ctx!).takeUnretainedValue().soon() }
        }
        // IOMedia: SD cards and drives; IOThunderboltSwitch: Thunderbolt devices.
        for c in ["IOUSBHostDevice", "IOPortTransportComponentCCUSBPDSOPp", "IOPortTransportState", "IOPortFeaturePowerSource",
                  "IOMedia", "IOThunderboltSwitch"] {
            for k in [kIOFirstMatchNotification, kIOTerminatedNotification] {
                var it: io_iterator_t = 0
                guard IOServiceAddMatchingNotification(notify, k, IOServiceMatching(c), cb, Unmanaged.passUnretained(self).toOpaque(), &it) == KERN_SUCCESS else { continue }
                while case let e = IOIteratorNext(it), e != 0 { IOObjectRelease(e) }
                iters.append(it)
            }
        }
    }
    /// Fast while a port is settling after a plug-in, slow fallback otherwise; IOKit and mount
    /// notifications trigger a scan immediately, so the slow timer only catches missed changes.
    var tick: Timer?
    func schedule() {
        let interval: TimeInterval = connectedAt.isEmpty ? 5 : 1
        if let t = tick, t.isValid, t.timeInterval == interval { return }
        tick?.invalidate()
        let t = Timer(timeInterval: interval, repeats: true) { _ in MainActor.assumeIsolated { self.refresh() } }
        t.tolerance = interval * 0.3; RunLoop.main.add(t, forMode: .common); tick = t
    }
    func soon() {
        if pending { return }; pending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in MainActor.assumeIsolated { self?.pending = false; self?.refresh() } }
    }
    func refresh() {
        let now = Hardware.scan()
        for old in ports where old.active && !now.contains(where: { $0.number == old.number }) {
            overlay.hide(old.number)
            connectedAt[old.number] = nil
            shown[old.number] = nil
            held.remove(old.number)
        }
        for var p in now {
            let old = ports.first { $0.number == p.number }
            if !p.active { if connectedAt.removeValue(forKey: p.number) != nil || old?.active == true { overlay.hide(p.number); shown[p.number] = nil; held.remove(p.number) }; continue }
            if old?.active != true || old?.uuid != p.uuid { connectedAt[p.number] = Date(); shown[p.number] = nil }
            // Keep updating for 8 s after plugging in, then only in the menu.
            guard let t = connectedAt[p.number] else { continue }
            let age = Date().timeIntervalSince(t)
            let settled = age > 3
            // Type-C is briefly selected first (5 V, 15 W); USB-PD follows after ~0.5 s. Don't show it until then;
            // pure 5 V chargers still appear after the settling period.
            if !settled, p.charger?.pd == false { p.charger = nil }
            let key = "\(p.speedText ?? "")|\(p.verdict ?? "")|\(p.detail)|\(settled || p.speedText != nil)"
            if shown[p.number] != key, !held.contains(p.number) { shown[p.number] = key; overlay.show(p, settled: settled) }
            if age > 8 { connectedAt[p.number] = nil }
        }
        ports = now; icon(); overlay.syncHints(ports); schedule()
    }
    func icon() {
        let slow = ports.contains { $0.active && $0.slowStorage }
        // Custom icon: USB-C port. Slow = small dot, not a warning triangle.
        // Width only includes the dot area when the dot is shown (#10: empty space on the right).
        let img = NSImage(size: NSSize(width: slow ? 24 : 19, height: 16), flipped: false) { _ in
            NSColor.black.set()
            let port = NSBezierPath(roundedRect: NSRect(x: 1, y: 4, width: 17, height: 8), xRadius: 4, yRadius: 4)
            port.lineWidth = 1.5; port.stroke()
            NSBezierPath(roundedRect: NSRect(x: 5, y: 7.1, width: 9, height: 1.8), xRadius: 0.9, yRadius: 0.9).fill()
            if slow { NSBezierPath(ovalIn: NSRect(x: 19, y: 10.5, width: 4.5, height: 4.5)).fill() }
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = slow ? L("MacKit: langsame Verbindung", "MacKit: slow connection", "MacKit：低速连接") : "MacKit · USB-C"
        item.button?.image = img
    }
    var dwell: (port: Int, timer: Timer)?
    var held: Set<Int> = []
    var poll: Timer?
    func mouse(_ m: NSPoint) {
        // Most moves are nowhere near an edge or a card: nothing to do.
        if held.isEmpty, dwell == nil, !overlay.anyVisible {
            guard let s = Overlay.screen()?.frame, m.x <= s.minX + 8 || m.x >= s.maxX - 8 else { return }
        }
        var over: Int?
        for p in ports where p.active {
            let n = p.number
            if overlay.visible(n), overlay.card(p)?.contains(m) == true {
                if !held.contains(n) { held.insert(n); overlay.show(p, settled: true, seconds: 600, interactive: true) } else { overlay.hideSoon(n, 600) }
            } else if held.remove(n) != nil, overlay.visible(n) { overlay.hideSoon(n, 0.4) }
            if !overlay.visible(n), Overlay.edge(p)?.contains(m) == true { over = n }
        }
        if held.isEmpty { poll?.invalidate(); poll = nil }
        else if poll == nil {
            poll = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { _ in
                MainActor.assumeIsolated { self.mouse(NSEvent.mouseLocation) }
            }
        }
        if over == dwell?.port { return }
        dwell?.timer.invalidate(); dwell = nil
        guard let n = over else { return }
        // Wait briefly so simply passing by doesn't trigger anything.
        dwell = (n, Timer.scheduledTimer(withTimeInterval: 0.2, repeats: false) { _ in
            MainActor.assumeIsolated {
                self.dwell = nil
                guard let p = Hardware.scan().first(where: { $0.number == n && $0.active }),
                      Overlay.edge(p)?.contains(NSEvent.mouseLocation) == true else { return }
                self.held.insert(n)
                self.overlay.show(p, settled: true, seconds: 600, interactive: true)
                self.mouse(NSEvent.mouseLocation)
            }
        })
    }
    @objc func showAll() { for p in Hardware.scan() where p.active { overlay.show(p, settled: true, seconds: 8) } }
    @objc func edgeHints() { Overlay.hintsOn.toggle(); overlay.syncHints(ports) }
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        refresh()
        let separator = L(": ", ": ", "：")
        for p in ports {
            let status = p.active ? (p.speedText ?? L("keine Daten", "no data", "暂无数据")) : L("frei", "empty", "未连接")
            let i = NSMenuItem(title: "\(p.place)\(separator)\(status)", action: nil, keyEquivalent: "")
            if p.active {
                let sub = NSMenu()
                for d in p.devices {
                    let volumes = d.volumes.isEmpty ? "" : " (\(d.volumes.joined(separator: ", ")))"
                    let speed = p.sdMBs != nil ? "\(p.speedText!) (\(p.sdMode))" : PortState.fmt(d.bps)
                    sub.addItem(withTitle: "\(d.name)\(volumes)\(separator)\(speed)", action: nil, keyEquivalent: "")
                }
                if let c = p.charger, let charge = p.chargeText {
                    let limit = c.maxWatts > c.watts ? L(", Netzteil bis \(c.maxWatts) W", ", charger up to \(c.maxWatts) W",
                                                         "，充电器最高 \(c.maxWatts) W") : ""
                    sub.addItem(withTitle: L("Laden", "Charging", "充电功率") + separator + charge + limit, action: nil, keyEquivalent: "")
                }
                if let output = p.outputText() { sub.addItem(withTitle: output, action: nil, keyEquivalent: "") }
                if p.sdMBs == nil {
                    let chip = p.cable.map { L("Kabelchip", "Cable chip", "线缆芯片") + separator + "\($0.speed), \($0.watts) W, \($0.extra)" }
                    sub.addItem(withTitle: chip ?? L("Kein Kabelchip gefunden", "No cable chip found", "未检测到线缆芯片"), action: nil, keyEquivalent: "")
                }
                if let v = p.verdict { sub.addItem(withTitle: v, action: nil, keyEquivalent: "") }
                i.submenu = sub
            }
            m.addItem(i)
        }
        // External displays, also those on HDMI: refresh rate, and a hint when it is set lower than possible.
        for sc in Hardware.screens() {
            let i = NSMenuItem(title: "\(sc.name)\(separator)\(sc.hz) Hz", action: nil, keyEquivalent: "")
            let sub = NSMenu()
            sub.addItem(withTitle: "\(sc.w) × \(sc.h) · \(sc.hz) Hz", action: nil, keyEquivalent: "")
            if sc.slow { sub.addItem(withTitle: sc.advice, action: nil, keyEquivalent: "") }
            i.submenu = sub; m.addItem(i)
        }
        m.addItem(.separator())
        m.addItem(withTitle: L("Anzeigen", "Show now", "显示连接卡片"), action: #selector(showAll), keyEquivalent: "").target = self
        let h = m.addItem(withTitle: L("Markierung am Rand zeigen", "Show edge markers", "显示屏幕边缘标记"), action: #selector(edgeHints), keyEquivalent: ""); h.target = self
        h.state = Overlay.hintsOn ? .on : .off
    }
}
