// ambidex for macOS: a menu bar button, or a command when run with an argument or as `ambidex`.
import AppKit
import IOKit.hidsystem
import ServiceManagement

enum Hand: String {
    case left, right
    var other: Hand { self == .left ? .right : .left }

    /// One hand today, the other tomorrow: the same day count as the Linux script.
    static var ofTheDay: Hand {
        let localSeconds = Int(Date().timeIntervalSince1970) + TimeZone.current.secondsFromGMT()
        return localSeconds / 86400 % 2 == 1 ? .left : .right
    }
}

/// The button mode of IOHIDSystem, the part of macOS that turns button presses into clicks.
/// It passes the mode to every mouse, including ones that connect later, and forgets it at restart.
///
/// Apple deprecated these calls without naming a replacement, and only documents them in the header:
/// https://github.com/apple-oss-distributions/IOKitUser/blob/main/hidsystem.subproj/IOHIDLib.h
/// How a mouse handles the mode, and why the built-in trackpad ignores it (`_buttonMode`):
/// https://github.com/apple-oss-distributions/IOHIDFamily/blob/main/IOHIDSystem/IOHIPointing.cpp
enum Mouse {
    static let changed = Notification.Name("io.github.lionnus.ambidex.changed")
    private static let appID = "io.github.lionnus.ambidex" as CFString

    static var hand: Hand? {
        var mode: Int32 = 0
        guard withHIDSystem({ IOHIDGetMouseButtonMode($0, &mode) }) else { return nil }
        return mode == Int32(kIOHIDButtonMode_ReverseLeftRightClicks.rawValue) ? .left : .right
    }

    /// Switches hands, saves the choice and tells the menu bar button.
    static func use(_ hand: Hand) -> Bool {
        let mode = hand == .left ? kIOHIDButtonMode_ReverseLeftRightClicks : kIOHIDButtonMode_EnableRightClick
        guard withHIDSystem({ IOHIDSetMouseButtonMode($0, Int32(mode.rawValue)) }), self.hand == hand
        else { return false }
        // CFPreferences takes the app ID, so the linked command and the app share one setting.
        // https://developer.apple.com/documentation/corefoundation/cfpreferencessetappvalue(_:_:_:)
        CFPreferencesSetAppValue("hand" as CFString, hand.rawValue as CFString, appID)
        CFPreferencesAppSynchronize(appID)
        DistributedNotificationCenter.default().postNotificationName(changed, object: nil, deliverImmediately: true)
        return true
    }

    static func restoreSavedHand() {
        guard let saved = CFPreferencesCopyAppValue("hand" as CFString, appID) as? String,
              let hand = Hand(rawValue: saved) else { return }
        _ = use(hand)
    }

    private static func withHIDSystem(_ call: (io_connect_t) -> kern_return_t) -> Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connection) == KERN_SUCCESS
        else { return false }
        defer { IOServiceClose(connection) }
        return call(connection) == KERN_SUCCESS
    }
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

func run(_ command: String) -> Never {
    func fail(_ message: String, code: Int32) -> Never {
        fputs(message + "\n", stderr)
        exit(code)
    }
    var target: Hand?
    switch command {
    case "-h", "--help", "help": print(usage); exit(0)
    case "status": break
    case "toggle": target = Mouse.hand?.other
    case "left", "right": target = Hand(rawValue: command)
    case "daily": target = .ofTheDay
    default: fail(usage, code: 2)
    }
    if let target { _ = Mouse.use(target) }
    guard let hand = Mouse.hand, target == nil || hand == target else {
        fail("ambidex: macOS did not accept the mouse setting", code: 1)
    }
    print(hand.rawValue)
    exit(0)
}

// MARK: - Menu bar button

/// https://developer.apple.com/documentation/appkit/nsstatusitem
final class MenuBarButton: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.image = NSImage(systemSymbolName: "computermouse", accessibilityDescription: "Mouse hand")
        item.button?.imagePosition = .imageLeading
        item.button?.target = self
        item.button?.action = #selector(clicked)
        // Switch on release, so that no button changes sides while it is held down.
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(refresh), name: Mouse.changed, object: nil,
            suspensionBehavior: .deliverImmediately)
        Mouse.restoreSavedHand()
        refresh()
    }

    @objc private func refresh() {
        item.button?.title = Mouse.hand.map { $0 == .left ? "L" : "R" } ?? "?"
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else if let hand = Mouse.hand {
            use(hand.other)
        }
    }

    private func use(_ hand: Hand) {
        if !Mouse.use(hand) { NSSound.beep() }
        refresh()
    }

    private func showMenu() {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector, checked: Bool = false) {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
            entry.state = checked ? .on : .off
        }
        add("Left-Handed", #selector(useLeft), checked: Mouse.hand == .left)
        add("Right-Handed", #selector(useRight), checked: Mouse.hand == .right)
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), checked: SMAppService.mainApp.status == .enabled)
        add("Quit ambidex", #selector(quit))
        // Attach the menu only while it is open, or a plain click would open it too.
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func useLeft() { use(.left) }
    @objc private func useRight() { use(.right) }
    @objc private func quit() { NSApp.terminate(nil) }

    /// https://developer.apple.com/documentation/servicemanagement/smappservice
    @objc private func toggleLogin() {
        let login = SMAppService.mainApp
        do {
            if login.status == .enabled { try login.unregister() } else { try login.register() }
        } catch {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

// MARK: - Start

// The app's program is `Ambidex`. The link to it for the terminal is `ambidex`.
let arguments = CommandLine.arguments
if arguments.count > 1 { run(arguments[1]) }
if arguments[0].split(separator: "/").last == "ambidex" { run("toggle") }

let button = MenuBarButton()
NSApplication.shared.delegate = button
NSApp.setActivationPolicy(.accessory)
NSApp.run()
