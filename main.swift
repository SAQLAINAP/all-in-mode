// All-in Mode: a menu bar switch that keeps this Mac awake with the lid closed,
// so coding agents such as Claude Code, Codex and Grok Build stay reachable from a phone.
//
// macOS only allows this through `pmset disablesleep`, which needs root. Turning the
// mode on asks for an admin password once and starts a small root watchdog. The watchdog
// restores normal sleep when: you switch off, this app exits, the battery runs low, or
// the time limit passes. Turning off therefore needs no password.
import AppKit
import ServiceManagement

let batteryFloor = 15

/// Process names, lowercased, of the coding agents shown in the menu. Display only:
/// the mode keeps the whole Mac awake, whichever agent is in use.
let agentNames = [
    "claude": "Claude", "chatgpt": "ChatGPT", "codex": "Codex",
    "cursor": "Cursor", "cursor-agent": "Cursor", "grok build": "Grok Build", "grok": "Grok Build",
    "copilot": "Copilot", "opencode": "OpenCode", "antigravity": "Antigravity", "agy": "Antigravity",
]

/// macOS reports "serious" under heavy but normal load, so that only counts once it lasts.
let hotGrace: TimeInterval = 120

func isHot(_ state: ProcessInfo.ThermalState) -> Bool { state == .serious || state == .critical }

func tooHot(_ state: ProcessInfo.ThermalState, for seconds: TimeInterval) -> Bool {
    state == .critical || (state == .serious && seconds >= hotGrace)
}

func hasExternalDisplay() -> Bool {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
    CGGetOnlineDisplayList(16, &ids, &count)
    return ids.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) == 0 }
}

func timeLeft(_ seconds: TimeInterval) -> String {
    let minutes = max(0, Int((seconds / 60).rounded(.up)))
    if minutes < 60 { return "\(minutes) min" }
    return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
}

func agents(in processList: String) -> [String] {
    let found = processList.split(separator: "\n").compactMap { line in
        line.split(separator: "/").last.flatMap {
            agentNames[$0.trimmingCharacters(in: .whitespaces).lowercased()]
        }
    }
    return Set(found).sorted()
}

func shellQuote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

/// Runs as root. Embedded here, never read from a file, so nothing on disk can alter it.
func watchdogScript(pmset: String, flag: String, appPID: Int32, floor: Int, limit: Int, poll: Int) -> String {
    """
    P=\(shellQuote(pmset)); F=\(shellQuote(flag))
    "$P" -a disablesleep 1 || exit 1
    (
      trap '' HUP
      trap 'exit 0' TERM INT
      trap '"$P" -a disablesleep 0' EXIT
      START=$(/bin/date +%s)
      while [ -e "$F" ] && /bin/kill -0 \(appPID) 2>/dev/null; do
        NOW=$(/bin/date +%s)
        if [ \(limit) -gt 0 ] && [ $((NOW-START)) -ge \(limit) ]; then break; fi
        B=$("$P" -g batt)
        case "$B" in *"'Battery Power'"*)
          PCT=$(echo "$B" | /usr/bin/sed -n 's/.*[^0-9]\\([0-9][0-9]*\\)%.*/\\1/p' | /usr/bin/head -1)
          if [ -n "$PCT" ] && [ "$PCT" -le \(floor) ]; then break; fi ;;
        esac
        /bin/sleep \(poll)
      done
    ) </dev/null >/dev/null 2>&1 &
    """
}

@discardableResult
func run(_ path: String, _ args: [String]) -> (code: Int32, out: String) {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return (-1, "\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

struct Snapshot {
    var sleepDisabled = false, lidClosed = false, onBattery = false
    var agentsRunning: [String] = []
    var battery = 100

    static func take() -> Snapshot {
        var s = Snapshot()
        s.sleepDisabled = run("/usr/bin/pmset", ["-g"]).out
            .range(of: #"SleepDisabled\s+1"#, options: .regularExpression) != nil
        let batt = run("/usr/bin/pmset", ["-g", "batt"]).out
        s.onBattery = batt.contains("'Battery Power'")
        if let r = batt.range(of: #"\d+%"#, options: .regularExpression) {
            s.battery = Int(batt[r].dropLast()) ?? 100
        }
        s.lidClosed = run("/usr/sbin/ioreg", ["-r", "-k", "AppleClamshellState", "-d", "1"]).out
            .contains("\"AppleClamshellState\" = Yes")
        s.agentsRunning = agents(in: run("/bin/ps", ["-Axo", "comm="]).out)
        return s
    }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/AllInMode")
    let log = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/AllInMode.log")
    let queue = DispatchQueue(label: "allin.poll")

    var snap = Snapshot()
    var flag: URL?
    var busy = false
    var note: String?
    var startedAt: Date?
    var lidClosedAt: Date?
    var lastTick: Date?
    var longestGap: TimeInterval = 0
    var hotSince: Date?

    var hours: Int {
        get { UserDefaults.standard.object(forKey: "hours") as? Int ?? 4 }
        set { UserDefaults.standard.set(newValue, forKey: "hours") }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        for f in (try? FileManager.default.contentsOfDirectory(at: support, includingPropertiesForKeys: nil)) ?? []
        where f.lastPathComponent.hasPrefix("on-") { try? FileManager.default.removeItem(at: f) }
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        draw()
        tick()
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
    }

    func applicationWillTerminate(_ n: Notification) { removeFlag() }

    func tick() {
        queue.async {
            let s = Snapshot.take()
            DispatchQueue.main.async { self.apply(s) }
        }
    }

    func apply(_ s: Snapshot) {
        let now = Date(), wasClosed = snap.lidClosed
        // A gap between ticks while the lid is shut means the Mac slept.
        if lidClosedAt != nil, let last = lastTick { longestGap = max(longestGap, now.timeIntervalSince(last)) }
        lastTick = now
        snap = s

        if flag != nil && !busy && !s.sleepDisabled {
            let timedOut = hours > 0 && now.timeIntervalSince(startedAt ?? now) >= Double(hours * 3600) - 10
            note = timedOut ? "Turned off: time limit reached"
                : s.onBattery && s.battery <= batteryFloor ? "Turned off: battery at \(s.battery)%"
                : "Turned off by the system"
            write(note!)
            endAutomatically()
        }

        let heat = ProcessInfo.processInfo.thermalState
        hotSince = isHot(heat) ? hotSince ?? now : nil
        if flag != nil && !busy, let since = hotSince, tooHot(heat, for: now.timeIntervalSince(since)) {
            note = "Turned off: the Mac was too hot"
            write(note!)
            endAutomatically()
        }

        if s.lidClosed && !wasClosed {
            lidClosedAt = now
            longestGap = 0
            write("Lid closed, mode \(flag != nil ? "on" : "off"), battery \(s.battery)%")
            // With sleep disabled the panel can stay lit under the lid.
            if flag != nil { queue.async { run("/usr/bin/pmset", ["displaysleepnow"]) } }
        } else if !s.lidClosed, let closed = lidClosedAt {
            let mins = String(format: "%.1f", now.timeIntervalSince(closed) / 60)
            let verdict = longestGap < 30 ? "stayed awake" : "slept (longest gap \(Int(longestGap))s)"
            note = "Last lid-close: \(mins) min, \(verdict)"
            write("Lid opened. \(note!), battery \(s.battery)%")
            lidClosedAt = nil
        }
        draw()
    }

    /// After an automatic switch-off with the lid shut, nobody is there to put the Mac to sleep.
    func endAutomatically() {
        busy = true
        removeFlag()
        queue.async {
            let s = self.waitForNormalSleep()
            // A closed Mac with an external display is in use, so leave that one awake.
            let sleepNow = !s.sleepDisabled && s.lidClosed && !hasExternalDisplay()
            DispatchQueue.main.async {
                self.busy = false
                self.apply(s)
                if sleepNow {
                    self.write("Lid is closed, going to sleep")
                    self.queue.async { run("/usr/bin/pmset", ["sleepnow"]) }
                }
            }
        }
    }

    /// Blocks until the watchdog has restored sleep, for up to 10 seconds. Call on `queue`.
    func waitForNormalSleep() -> Snapshot {
        var s = Snapshot.take()
        for _ in 0..<10 where s.sleepDisabled { Thread.sleep(forTimeInterval: 1); s = Snapshot.take() }
        return s
    }

    func write(_ line: String) {
        let data = Data("\(ISO8601DateFormatter().string(from: Date())) \(line)\n".utf8)
        if let h = try? FileHandle(forWritingTo: log) {
            defer { try? h.close() }
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: data)
        } else { try? data.write(to: log) }
    }

    func removeFlag() {
        if let f = flag { try? FileManager.default.removeItem(at: f) }
        flag = nil
        startedAt = nil
    }

    func draw() {
        let on = flag != nil && snap.sleepDisabled
        item.button?.image = NSImage(systemSymbolName: on ? "bolt.circle.fill" : "bolt.circle",
                                     accessibilityDescription: on ? "All-in mode on" : "All-in mode off")
        item.button?.title = on ? " All-in" : ""
        item.button?.imagePosition = .imageLeading
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector? = nil, on: Bool = false, tag: Int = 0) {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
            i.target = self
            i.isEnabled = action != nil && !busy
            i.state = on ? .on : .off
            i.tag = tag
            menu.addItem(i)
        }
        add(busy ? "Working…" : flag != nil ? "Turn All-in mode off" : "Turn All-in mode on…", #selector(toggle))
        if flag == nil && snap.sleepDisabled && !busy {
            add("Sleep is still disabled. Restore normal sleep…", #selector(restore))
        }
        menu.addItem(.separator())
        if flag != nil, let start = startedAt {
            add(hours == 0 ? "On, no time limit"
                : "On, \(timeLeft(Double(hours * 3600) - Date().timeIntervalSince(start))) left")
        }
        if hotSince != nil { add("The Mac is running hot") }
        add("Battery \(snap.battery)%\(snap.onBattery ? "" : ", plugged in") (turns off at \(batteryFloor)%)")
        add(snap.agentsRunning.isEmpty ? "No coding agent detected" : "Running: " + snap.agentsRunning.joined(separator: ", "))
        if let n = note { add(n) }
        menu.addItem(.separator())
        for h in [1, 4, 8, 0] {
            add(h == 0 ? "No time limit" : "Turn off after \(h) h", flag == nil ? #selector(setHours) : nil, on: hours == h, tag: h)
        }
        menu.addItem(.separator())
        add("Open at login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Show log", #selector(showLog))
        add("Quit", #selector(quit))
    }

    @objc func setHours(_ s: NSMenuItem) { hours = s.tag }
    @objc func toggleLogin() {
        let login = SMAppService.mainApp
        do {
            if login.status == .enabled { try login.unregister() } else { try login.register() }
        } catch {
            note = "Could not change Open at login"
            write("\(note!): \(error.localizedDescription)")
        }
        if login.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
    @objc func showLog() { NSWorkspace.shared.activateFileViewerSelecting([log]) }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func toggle() { flag == nil ? turnOn() : turnOff() }

    func turnOn() {
        let f = support.appendingPathComponent("on-\(UUID().uuidString)")
        guard FileManager.default.createFile(atPath: f.path, contents: nil) else {
            note = "Could not write to Application Support"
            return
        }
        let script = watchdogScript(pmset: "/usr/bin/pmset", flag: f.path, appPID: getpid(),
                                    floor: batteryFloor, limit: hours * 3600, poll: 3)
        elevate(script, prompt: "All-in Mode will keep this Mac awake with the lid closed.") { ok in
            if ok {
                self.flag = f
                self.startedAt = Date()
                self.note = nil
                self.write("Mode on, limit \(self.hours) h")
            } else {
                try? FileManager.default.removeItem(at: f)
                self.note = "Not turned on: admin approval was not given"
            }
        }
    }

    func turnOff() {
        busy = true
        removeFlag()
        write("Mode off")
        // Wait for the watchdog to restore sleep before allowing another switch-on.
        queue.async {
            let s = self.waitForNormalSleep()
            DispatchQueue.main.async { self.busy = false; self.apply(s) }
        }
    }

    @objc func restore() {
        elevate("/usr/bin/pmset -a disablesleep 0", prompt: "All-in Mode will restore normal sleep.") { _ in }
    }

    func elevate(_ script: String, prompt: String, done: @escaping (Bool) -> Void) {
        busy = true
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        }
        let osa = "do shell script \"\(esc(script))\" with prompt \"\(esc(prompt))\" with administrator privileges"
        queue.async {
            let r = run("/usr/bin/osascript", ["-e", osa])
            let s = Snapshot.take()
            DispatchQueue.main.async {
                if r.code != 0 { self.write("Admin step failed: \(r.out.trimmingCharacters(in: .whitespacesAndNewlines))") }
                done(r.code == 0)
                self.busy = false
                self.apply(s)
            }
        }
    }
}

// Lets test.sh exercise the real watchdog against a fake pmset, without root.
if CommandLine.arguments.count == 7, CommandLine.arguments[1] == "--print-watchdog" {
    let a = CommandLine.arguments
    print(watchdogScript(pmset: a[2], flag: a[3], appPID: Int32(a[4])!, floor: Int(a[5])!, limit: Int(a[6])!, poll: 1))
    exit(0)
}

if CommandLine.arguments.dropFirst().first == "--agents" {
    print(agents(in: String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)).joined(separator: ", "))
    exit(0)
}
if CommandLine.arguments.count == 4, CommandLine.arguments[1] == "--heat" {
    let state = ProcessInfo.ThermalState(rawValue: Int(CommandLine.arguments[2])!)!
    print(tooHot(state, for: Double(CommandLine.arguments[3])!))
    exit(0)
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--time-left" {
    print(timeLeft(Double(CommandLine.arguments[2])!))
    exit(0)
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
