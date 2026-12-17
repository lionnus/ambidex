// The macOS version of ambidex: a menu bar button, and a command when run with an argument.
import AppKit
import IOKit
import IOKit.hidsystem
import ServiceManagement

let appID = "io.github.lionnus.ambidex" as CFString
let changed = Notification.Name("io.github.lionnus.ambidex.changed")

// MARK: - Mouse hand

enum Hand: String {
    case left, right
    var other: Hand { self == .left ? .right : .left }
}

func withHIDSystem<T>(_ body: (io_connect_t) -> T?) -> T? {
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOHIDSystem"))
    guard service != 0 else { return nil }
    defer { IOObjectRelease(service) }
    var connection: io_connect_t = 0
    guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connection) == KERN_SUCCESS
    else { return nil }
    defer { IOServiceClose(connection) }
    return body(connection)
}

func currentHand() -> Hand? {
    withHIDSystem { connection in
        var mode: Int32 = 0
        guard IOHIDGetMouseButtonMode(connection, &mode) == KERN_SUCCESS else { return nil }
        return mode == Int32(kIOHIDButtonMode_ReverseLeftRightClicks.rawValue) ? .left : .right
    }
}

@discardableResult
func apply(_ hand: Hand) -> Bool {
    let mode = hand == .left ? kIOHIDButtonMode_ReverseLeftRightClicks : kIOHIDButtonMode_EnableRightClick
    return withHIDSystem { IOHIDSetMouseButtonMode($0, Int32(mode.rawValue)) == KERN_SUCCESS } ?? false
}

// macOS forgets the hand at restart, so ambidex saves it and the app sets it again.
func savedHand() -> Hand? {
    CFPreferencesAppSynchronize(appID)
    return (CFPreferencesCopyAppValue("hand" as CFString, appID) as? String).flatMap(Hand.init)
}

func switchTo(_ hand: Hand) -> Bool {
    guard apply(hand), currentHand() == hand else { return false }
    CFPreferencesSetAppValue("hand" as CFString, hand.rawValue as CFString, appID)
    CFPreferencesAppSynchronize(appID)
    DistributedNotificationCenter.default().postNotificationName(changed, object: nil, deliverImmediately: true)
    return true
}

func handOfTheDay() -> Hand {
    let seconds = Int(Date().timeIntervalSince1970) + TimeZone.current.secondsFromGMT()
    return (seconds / 86400) % 2 == 1 ? .left : .right
}

// MARK: - Command

let usage = """
Usage: ambidex [toggle|left|right|status|daily]

  toggle  switch to the other hand (default)
  left    make the right button the primary button
  right   make the left button the primary button
  status  print left or right
  daily   use one hand today and the other tomorrow
"""

func fail(_ message: String, code: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

func runCommand(_ command: String) -> Never {
    let unavailable = "ambidex: macOS did not accept the mouse setting"
    let target: Hand
    switch command {
    case "-h", "--help", "help": print(usage); exit(0)
    case "toggle", "status":
        guard let hand = currentHand() else { fail(unavailable, code: 1) }
        if command == "status" { print(hand.rawValue); exit(0) }
        target = hand.other
    case "left": target = .left
    case "right": target = .right
    case "daily": target = handOfTheDay()
    default: fail(usage, code: 2)
    }
    guard switchTo(target) else { fail(unavailable, code: 1) }
    print(target.rawValue)
    exit(0)
}

// MARK: - Menu bar button

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var notifyPort: IONotificationPortRef?
    private var devices: io_iterator_t = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        let button = item.button!
        button.image = NSImage(systemSymbolName: "computermouse", accessibilityDescription: "Mouse hand")
        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(clicked)
        // Switch on release, so that no button changes sides while it is held down.
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(refresh), name: changed, object: nil, suspensionBehavior: .deliverImmediately)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(restore), name: NSWorkspace.didWakeNotification, object: nil)
        watchDevices()
        restore()
    }

    @objc private func restore() {
        if let hand = savedHand() { apply(hand) }
        refresh()
    }

    @objc private func refresh() {
        let hand = currentHand()
        item.button?.title = hand.map { $0 == .left ? "L" : "R" } ?? "?"
        item.button?.toolTip = hand.map { "Mouse: \($0.rawValue)-handed" } ?? "Mouse setting unavailable"
    }

    // Set the hand again when a mouse connects.
    private func watchDevices() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notifyPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        let callback: IOServiceMatchingCallback = { context, iterator in
            AppDelegate.drain(iterator)
            let app = Unmanaged<AppDelegate>.fromOpaque(context!).takeUnretainedValue()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { app.restore() }
        }
        IOServiceAddMatchingNotification(
            port, kIOFirstMatchNotification, IOServiceMatching("IOHIDEventService"),
            callback, Unmanaged.passUnretained(self).toOpaque(), &devices)
        AppDelegate.drain(devices)
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else if let hand = currentHand() {
            choose(hand.other)
        }
    }

    private func choose(_ hand: Hand) {
        if !switchTo(hand) { NSSound.beep() }
        refresh()
    }

    private func showMenu() {
        let menu = NSMenu()
        let hand = currentHand()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
            entry.state = on ? .on : .off
        }
        add("Left-Handed", #selector(chooseLeft), on: hand == .left)
        add("Right-Handed", #selector(chooseRight), on: hand == .right)
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Quit ambidex", #selector(quit))
        // A menu that stays attached would also open on a plain click.
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func chooseLeft() { choose(.left) }
    @objc private func chooseRight() { choose(.right) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

// MARK: - Start

// `ambidex` in a terminal is a link to the app's program, so its name tells the two apart.
let arguments = CommandLine.arguments
if arguments.count > 1 {
    runCommand(arguments[1])
} else if (arguments[0] as NSString).lastPathComponent == "ambidex" {
    runCommand("toggle")
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
