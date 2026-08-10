import AVFoundation

class IOSAudioPlayer: NSObject {
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var equalizer: AVAudioUnitEQ?

    override init() {
        super.init()
        setupAudioEngine()
    }

    private func setupAudioEngine() {
        engine.attach(playerNode)

        equalizer = AVAudioUnitEQ(numberOfBands: 10)
        engine.attach(equalizer!)

        engine.connect(playerNode, to: equalizer!, format: nil)
        engine.connect(equalizer!, to: engine.mainMixerNode, format: nil)

        do {
            try engine.start()
        } catch {
            print("Failed to start audio engine: \(error)")
        }
    }

    func play(url: URL) {
        guard let file = try? AVAudioFile(forReading: url) else { return }
        playerNode.scheduleFile(file, at: nil)
        playerNode.play()
    }

    func pause() {
        playerNode.pause()
    }

    func stop() {
        playerNode.stop()
    }

    func setVolume(_ volume: Float) {
        engine.mainMixerNode.outputVolume = volume
    }

    func setEqualizerBands(for genre: String) {
        guard let eq = equalizer else { return }

        eq.bands.forEach { band in
            band.filterType = .parametric
            band.bypass = true
        }

        let presets: [String: [AVAudioUnitEQFilterParameters]] = [
            "electronic": [
                .init(filterType: .lowShelf, frequency: 60, gain: 3, bandwidth: 0.5),
                .init(filterType: .parametric, frequency: 10000, gain: 4, bandwidth: 1.0),
            ],
            "classical": [
                .init(filterType: .parametric, frequency: 3000, gain: 2, bandwidth: 0.5),
                .init(filterType: .highShelf, frequency: 8000, gain: 3, bandwidth: 0.5),
            ],
            "rock": [
                .init(filterType: .lowShelf, frequency: 100, gain: 4, bandwidth: 0.5),
                .init(filterType: .highShelf, frequency: 5000, gain: 3, bandwidth: 0.5),
            ],
            "jazz": [
                .init(filterType: .parametric, frequency: 500, gain: 2, bandwidth: 0.5),
                .init(filterType: .parametric, frequency: 2000, gain: -1, bandwidth: 0.5),
                .init(filterType: .highShelf, frequency: 8000, gain: 2, bandwidth: 0.5),
            ],
            "hip-hop": [
                .init(filterType: .lowShelf, frequency: 80, gain: 6, bandwidth: 0.5),
                .init(filterType: .parametric, frequency: 3000, gain: -2, bandwidth: 0.5),
            ],
            "pop": [
                .init(filterType: .lowShelf, frequency: 100, gain: 2, bandwidth: 0.5),
                .init(filterType: .highShelf, frequency: 10000, gain: 3, bandwidth: 0.5),
            ],
        ]

        if let settings = presets[genre.lowercased()] {
            for (index, setting) in settings.enumerated() {
                guard index < eq.bands.count else { break }
                let band = eq.bands[index]
                band.filterType = setting.filterType
                band.frequency = setting.frequency
                band.gain = setting.gain
                band.bandwidth = setting.bandwidth
                band.bypass = false
            }
        }
    }

    func setEqualizer(bands: [AVAudioUnitEQFilterParameters]) {
        guard let eq = equalizer else { return }
        
        eq.bands.forEach { band in
            band.filterType = .parametric
            band.bypass = true
        }

        for (index, setting) in bands.enumerated() {
            guard index < eq.bands.count else { break }
            let band = eq.bands[index]
            band.filterType = setting.filterType
            band.frequency = setting.frequency
            band.gain = setting.gain
            band.bandwidth = setting.bandwidth
            band.bypass = false
        }
    }
}