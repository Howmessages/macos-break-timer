import Foundation
import CoreGraphics
import SwiftUI

/// Settings keys (stored in UserDefaults, edited from the menu bar popover).
enum Settings {
	static let workMinutes = "workMinutes"          // active time before the countdown shows
	static let countdownSeconds = "countdownSeconds" // visible countdown AND idle-reset countdown
	static let idleSeconds = "idleSeconds"           // no input for this long = "not using the Mac"
	static let playSound = "playSound"               // play a sound when the countdown ends

	static let defaultWorkMinutes = 20
	static let defaultCountdownSeconds = 20
	static let defaultIdleSeconds = 5
	static let defaultPlaySound = true
}

@MainActor
final class Engine: ObservableObject {
	enum Phase { case tracking, countdown }

	@Published private(set) var phase: Phase = .tracking
	@Published private(set) var activeSeconds: Int = 0
	@Published private(set) var countdownRemaining: Int = 0
	@Published private(set) var isIdle = false
	@Published private(set) var idleResetRemaining: Int? = nil

	private var timer: Timer?
	private let overlay = OverlayController()

	private var workSeconds: Int {
		max(1, UserDefaults.standard.integerOrDefault(Settings.workMinutes, Settings.defaultWorkMinutes)) * 60
	}
	private var countdownSeconds: Int {
		max(1, UserDefaults.standard.integerOrDefault(Settings.countdownSeconds, Settings.defaultCountdownSeconds))
	}
	private var idleThreshold: Int {
		max(1, UserDefaults.standard.integerOrDefault(Settings.idleSeconds, Settings.defaultIdleSeconds))
	}

	func start() {
		guard timer == nil else { return }
		timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
			Task { @MainActor in self?.tick() }
		}
		timer?.tolerance = 0.1
	}

	func resetNow() {
		overlay.hide()
		phase = .tracking
		activeSeconds = 0
		idleResetRemaining = nil
	}

	private func secondsSinceInput() -> Double {
		let types: [CGEventType] = [
			.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown,
			.leftMouseDragged, .rightMouseDragged, .scrollWheel, .keyDown, .flagsChanged,
		]
		return types
			.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }
			.min() ?? 0
	}

	private func tick() {
		switch phase {
		case .countdown:
			countdownRemaining -= 1
			if countdownRemaining <= 0 {
				overlay.hide()
				if UserDefaults.standard.boolOrDefault(Settings.playSound, Settings.defaultPlaySound) { DoneSound.play() }
				phase = .tracking
				activeSeconds = 0
				idleResetRemaining = nil
			} else {
				overlay.update(remaining: countdownRemaining)
			}

		case .tracking:
			isIdle = secondsSinceInput() >= Double(idleThreshold)
			if isIdle {
				guard activeSeconds > 0 else { idleResetRemaining = nil; return }
				let remaining = (idleResetRemaining ?? countdownSeconds) - 1
				if remaining <= 0 {
					activeSeconds = 0
					idleResetRemaining = nil
				} else {
					idleResetRemaining = remaining
				}
			} else {
				idleResetRemaining = nil
				activeSeconds += 1
				if activeSeconds >= workSeconds {
					countdownRemaining = countdownSeconds
					phase = .countdown
					overlay.show(remaining: countdownRemaining)
				}
			}
		}
	}
}

extension UserDefaults {
	func integerOrDefault(_ key: String, _ fallback: Int) -> Int {
		object(forKey: key) == nil ? fallback : integer(forKey: key)
	}
}

extension UserDefaults {
	func boolOrDefault(_ key: String, _ fallback: Bool) -> Bool {
		object(forKey: key) == nil ? fallback : bool(forKey: key)
	}
}
