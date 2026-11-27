import AppKit
import SwiftUI

final class CountdownModel: ObservableObject {
	@Published var remaining = 0
}

struct CountdownView: View {
	@ObservedObject var model: CountdownModel

	var body: some View {
		VStack(spacing: 6) {
			Text("Time for a break")
				.font(.headline)
			Text("\(model.remaining)")
				.font(.system(size: 64, weight: .bold, design: .rounded))
				.monospacedDigit()
				.lineLimit(1)
				.fixedSize()
				.frame(minWidth: 150)
		}
		.foregroundStyle(.white)
		.padding(.horizontal, 36)
		.padding(.vertical, 20)
		.background(RoundedRectangle(cornerRadius: 22).fill(.black.opacity(0.82)))
		.padding(12)
	}
}

@MainActor
final class OverlayController {
	private var panel: NSPanel?
	private var host: NSHostingView<CountdownView>?
	private let model = CountdownModel()

	func show(remaining: Int) {
		model.remaining = remaining
		if panel == nil {
			let p = NSPanel(contentRect: .zero,
							styleMask: [.borderless, .nonactivatingPanel],
							backing: .buffered, defer: false)
			p.level = .screenSaver
			p.isOpaque = false
			p.backgroundColor = .clear
			p.hasShadow = false
			p.ignoresMouseEvents = true
			p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
			let host = NSHostingView(rootView: CountdownView(model: model))
			p.contentView = host
			self.host = host
			panel = p
		}
		if let p = panel, let host, let screen = NSScreen.main {
			p.setContentSize(host.fittingSize)
			let f = screen.visibleFrame
			let s = p.frame.size
			p.setFrameOrigin(NSPoint(x: f.midX - s.width / 2, y: f.maxY - s.height - 24))
			p.orderFrontRegardless()
		}
	}

	func update(remaining: Int) { model.remaining = remaining }

	func hide() { panel?.orderOut(nil) }
}
