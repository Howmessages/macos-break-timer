import SwiftUI
import Combine
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
	private let engine = Engine()
	private var statusItem: NSStatusItem!
	private var popover: NSPopover?
	private var clickMonitor: Any?
	private var cancellable: AnyCancellable?

	func applicationDidFinishLaunching(_ notification: Notification) {
		statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
		if let button = statusItem.button {
			button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
			button.imagePosition = .imageOnly
			button.target = self
			button.action = #selector(togglePopover)
		}
		cancellable = engine.$phase.removeDuplicates()
			.sink { [weak self] phase in self?.refreshIcon(phase) }
		refreshIcon(engine.phase)
		engine.start()
	}

	private var lastSymbol = ""
	private func refreshIcon(_ phase: Engine.Phase) {
		guard let button = statusItem.button else { return }
		let symbol = phase == .countdown ? "hourglass" : "timer"
		if symbol != lastSymbol {
			button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
			lastSymbol = symbol
		}
	}

	@objc private func togglePopover() {
		if let popover, popover.isShown { popover.performClose(nil); return }
		guard let button = statusItem.button else { return }
		let p = NSPopover()
		p.behavior = .transient
		p.delegate = self
		p.contentViewController = NSHostingController(rootView: MenuView(engine: engine))
		p.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
		popover = p
		clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
			MainActor.assumeIsolated { self?.popover?.performClose(nil) }
		}
	}

	func popoverDidClose(_ notification: Notification) {
		popover = nil
		if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
		clickMonitor = nil
	}
}

func format(_ s: Int) -> String {
	String(format: "%d:%02d", s / 60, s % 60)
}

struct MenuView: View {
	@ObservedObject var engine: Engine
	@AppStorage(Settings.workMinutes) private var workMinutes = Settings.defaultWorkMinutes
	@AppStorage(Settings.countdownSeconds) private var countdownSeconds = Settings.defaultCountdownSeconds
	@AppStorage(Settings.idleSeconds) private var idleSeconds = Settings.defaultIdleSeconds
	@AppStorage(Settings.playSound) private var playSound = Settings.defaultPlaySound
	@StateObject private var login = LoginItem()

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			VStack(alignment: .leading, spacing: 2) {
				Text("Active time: \(format(engine.activeSeconds)) / \(workMinutes):00")
					.font(.headline).monospacedDigit()
				Text(status).font(.caption).foregroundStyle(.secondary)
			}
			Divider()
			Stepper("Work time: \(workMinutes) min", value: $workMinutes, in: 1...1440)
			Stepper("Rest time: \(countdownSeconds) sec", value: $countdownSeconds, in: 5...3600, step: 5)
			Stepper("Idle after: \(idleSeconds) sec", value: $idleSeconds, in: 1...60)
			Toggle("Play sound when rest time ends", isOn: $playSound)
			Toggle("Start at login", isOn: Binding(get: { login.enabled }, set: { login.set($0) }))
			Divider()
			HStack {
				Button("Reset timer") { engine.resetNow() }
				Spacer()
				Button("Quit") { NSApplication.shared.terminate(nil) }
			}
		}
		.padding(14)
		.frame(width: 270)
	}

	private var status: String {
		if engine.phase == .countdown { return "Rest time: \(engine.countdownRemaining)s" }
		if let r = engine.idleResetRemaining { return "Paused. Resets in \(r)s if you stay away" }
		if engine.isIdle { return "Paused (not in use)" }
		return "Tracking"
	}
}

final class LoginItem: ObservableObject {
	@Published var enabled = SMAppService.mainApp.status == .enabled

	func set(_ on: Bool) {
		do {
			if on { try SMAppService.mainApp.register() }
			else { try SMAppService.mainApp.unregister() }
		} catch {}
		enabled = SMAppService.mainApp.status == .enabled
	}
}
