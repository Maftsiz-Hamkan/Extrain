//
//  RestTimerSound.swift
//  Extrain
//

import AVFoundation

enum RestTimerSound {
    static func playCompletion() {
        RestChimePlayer.shared.play()
    }
}

private final class RestChimePlayer: @unchecked Sendable {
    static let shared = RestChimePlayer()

    private let lock = NSLock()
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?

    func play() {
        lock.lock()
        defer { lock.unlock() }

        stopEngine()

        let engine = AVAudioEngine()
        let node = AVAudioPlayerNode()
        engine.attach(node)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.65

        guard let buffer = Self.makeChimeBuffer(format: format) else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            try engine.start()
        } catch { return }

        self.engine = engine
        self.playerNode = node

        node.scheduleBuffer(buffer) { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self?.stopEngine()
            }
        }
        node.play()
    }

    private func stopEngine() {
        playerNode?.stop()
        engine?.stop()
        playerNode = nil
        engine = nil
    }

    /// Soft three-note chime (~1.1s) — gentle, not alarming.
    private static func makeChimeBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let notes: [(frequency: Double, start: Double, duration: Double, gain: Float)] = [
            (523.25, 0.00, 0.50, 0.32), // C5
            (659.25, 0.10, 0.55, 0.26), // E5
            (783.99, 0.22, 0.75, 0.20), // G5
        ]
        let totalDuration = 1.1
        let frameCount = AVAudioFrameCount(sampleRate * totalDuration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let samples = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount

        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            var value: Float = 0
            for note in notes {
                let elapsed = time - note.start
                guard elapsed >= 0, elapsed < note.duration else { continue }
                let envelope = Float(exp(-elapsed * 5.2))
                let wave = sin(2 * .pi * note.frequency * elapsed)
                value += Float(wave) * note.gain * envelope
            }
            samples[frame] = value
        }

        return buffer
    }
}
