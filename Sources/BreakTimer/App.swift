import SwiftUI
import ServiceManagement

@main
struct BreakTimerApp: App {
	@StateObject private var engine = Engine()

	var body: some Scene {
		MenuBarExtra {
			MenuView(engine: engine)
		} label: {
			Label(menuTitle, systemImage: engine.phase == .countdown ? "hourglass" : "timer")
				.onAppear { engine.start() }
		}
		.menuBarExtraStyle(.window)
	}

	private var menuTitle: String { format(engine.activeSeconds) }
}

func format(_ s: Int) -> String {
	String(format: "%d:%02d", s / 60, s % 60)
}

struct MenuView: View {
	@ObservedObject var engine: Engine
	@AppStorage(Settings.workMinutes) private var workMinutes = Settings.defaultWorkMinutes
	@AppStorage(Settings.countdownSeconds) private var countdownSeconds = Settings.defaultCountdownSeconds
	@AppStorage(Settings.idleSeconds) private var idleSeconds = Settings.defaultIdleSeconds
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
			Stepper("Countdown: \(countdownSeconds) sec", value: $countdownSeconds, in: 5...3600, step: 5)
			Stepper("Idle after: \(idleSeconds) sec", value: $idleSeconds, in: 1...60)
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
		if engine.phase == .countdown { return "Break countdown: \(engine.countdownRemaining)s" }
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
