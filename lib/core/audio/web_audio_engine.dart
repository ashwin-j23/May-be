class WebAudioEngine {
  AudioContext? _audioContext;
  AudioBufferSourceNode? _source;
  GainNode? _gainNode;
  AnalyserNode? _analyser;
  final List<BiquadFilterNode> _equalizer = [];

  WebAudioEngine() {
    _initAudioContext();
  }

  Future<void> _initAudioContext() async {
    _audioContext = AudioContext();
    _gainNode = _audioContext!.createGain();
    _analyser = _audioContext!.createAnalyser();
    _analyser!.fftSize = 256;

    // Create 10-band parametric equalizer
    for (int i = 0; i < 10; i++) {
      final filter = _audioContext!.createBiquadFilter();
      filter.type = 'peaking';
      _equalizer.add(filter);
    }

    // Connect nodes: source -> eq chain -> gain -> analyser -> destination
    AudioNode? lastNode = _gainNode;
    for (final filter in _equalizer.reversed) {
      filter.connect(lastNode!);
      lastNode = filter;
    }
    _analyser!.connect(_audioContext!.destination);
  }

  Future<void> play(String url) async {
    if (_audioContext == null) await _initAudioContext();

    try {
      final response = await HttpRequest.request(url, responseType: 'arraybuffer');
      final arrayBuffer = response.response as ByteBuffer;
      final audioBuffer = await _audioContext!.decodeAudioData(arrayBuffer);

      _source = _audioContext!.createBufferSource();
      _source!.buffer = audioBuffer;
      
      // Connect through EQ chain
      _source!.connect(_equalizer.first);
      _source!.start();
    } catch (e) {
      print('Web audio playback error: $e');
    }
  }

  void pause() {
    _source?.stop();
  }

  void stop() {
    _source?.stop();
    _source = null;
  }

  void setVolume(double volume) {
    _gainNode?.gain.value = volume.clamp(0.0, 1.0);
  }

  void setEqualizerBands(List<double> gains) {
    final frequencies = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
    
    for (int i = 0; i < _equalizer.length && i < gains.length; i++) {
      final filter = _equalizer[i];
      filter.frequency.value = frequencies[i].toDouble();
      filter.gain.value = gains[i].clamp(-12.0, 12.0);
      filter.Q.value = 1.0;
    }
  }

  Uint8List getFrequencyData() {
    if (_analyser == null) return Uint8List(0);
    
    final dataArray = Uint8List(_analyser!.frequencyBinCount);
    _analyser!.getByteFrequencyData(dataArray);
    return dataArray;
  }

  double get currentTime {
    if (_source == null || _audioContext == null) return 0;
    return _audioContext!.currentTime - (_source!.buffer?.duration ?? 0);
  }

  void dispose() {
    _source?.stop();
    _source = null;
    _audioContext?.close();
    _audioContext = null;
  }
}