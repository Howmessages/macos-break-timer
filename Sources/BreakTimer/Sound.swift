import AVFoundation

/// The happy three-note sound played when the rest time ends.
/// It is synthesized in code, so no audio file is needed.
@MainActor
enum DoneSound {
	private static var player: AVAudioPlayer?

	// C5, E5, G5: a rising major arpeggio. (frequency in Hz, start in seconds, length in seconds)
	private static let notes: [(freq: Double, start: Double, length: Double)] = [
		(523.25, 0.00, 0.30),
		(659.25, 0.14, 0.30),
		(783.99, 0.28, 0.70),
	]

	static func play() {
		player = try? AVAudioPlayer(data: wav())
		player?.play()
	}

	private static func wav() -> Data {
		let rate = 44100.0
		let total = notes.map { $0.start + $0.length }.max() ?? 0
		var samples = [Double](repeating: 0, count: Int(total * rate))
		for note in notes {
			let first = Int(note.start * rate)
			let count = Int(note.length * rate)
			for i in 0..<count where first + i < samples.count {
				let t = Double(i) / rate
				let envelope = min(1, t / 0.005) * exp(-t * 5)   // quick attack, soft decay
				let tone = sin(2 * .pi * note.freq * t) + 0.3 * sin(4 * .pi * note.freq * t)
				samples[first + i] += tone * envelope * 0.3
			}
		}

		var pcm = Data()
		for s in samples {
			var v = Int16(max(-1, min(1, s)) * Double(Int16.max)).littleEndian
			withUnsafeBytes(of: &v) { pcm.append(contentsOf: $0) }
		}

		func u32(_ x: Int) -> Data { withUnsafeBytes(of: UInt32(x).littleEndian) { Data($0) } }
		func u16(_ x: Int) -> Data { withUnsafeBytes(of: UInt16(x).littleEndian) { Data($0) } }
		var wav = Data("RIFF".utf8)
		wav += u32(36 + pcm.count) + Data("WAVEfmt ".utf8) + u32(16) + u16(1) + u16(1)
		wav += u32(Int(rate)) + u32(Int(rate) * 2) + u16(2) + u16(16)
		wav += Data("data".utf8) + u32(pcm.count) + pcm
		return wav
	}
}
