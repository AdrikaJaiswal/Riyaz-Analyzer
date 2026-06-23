import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'tanpura_suppressor.dart'; // Import our updated DSP engine

class AudioPipelineConfig {
  static const int sampleRate = 44100; 
  static const int numChannels = 1;    
  static const int bitsPerSample = 16; 
  static const int windowSizeSamples = 2048; 
  static const int bytesPerSample = 2; 
  static const int windowSizeBytes = windowSizeSamples * bytesPerSample; 
}

class AudioIntakePipeline {
  final AudioRecorder _recorder;
  final TanpuraSuppressor _suppressor; // Suppressor Reference
  StreamSubscription<Uint8List>? _audioStreamSubscription;
  final BytesBuilder _fifoBuffer = BytesBuilder(copy: false);
  
  // StreamController to emit the clean, filtered DSP Float64List arrays
  final StreamController<Float64List> _dspStreamController = StreamController<Float64List>.broadcast();
  bool _isProcessing = false;

  // Default Constructor initializing default Hindustani base C#3 (138.59 Hz)
  AudioIntakePipeline() 
      : _recorder = AudioRecorder(),
        _suppressor = TanpuraSuppressor(baseSaHz: 138.59, sampleRate: 44100.0);

  /// Exposes an entry point to route real-time scale shifts straight down into the DSP filter arrays.
  void setScaleConfig(double newBaseSaHz) {
    _suppressor.updateScaleFrequencies(newBaseSaHz);
  }

  /// Downstream entities listen to clean, processed float data streams.
  Stream<Float64List> get onFilteredWindowReady => _dspStreamController.stream;
  bool get isRecording => _isProcessing;

  Future<bool> startAsync() async {
    if (_isProcessing) return true;
    try {
      if (!await _recorder.hasPermission()) {
        debugPrint("AudioIntakePipeline: Permission Denied.");
        return false;
      }

      // Flush stale noise profiles from historical registers before starting capture
      _suppressor.flushFilters();

      const RecordConfig config = RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: AudioPipelineConfig.sampleRate,
        numChannels: AudioPipelineConfig.numChannels,
        autoGain: false,          
        echoCancel: false,     
        noiseSuppress: false,     
      );

      final Stream<Uint8List> rawByteStream = await _recorder.startStream(config);
      _isProcessing = true;
      _fifoBuffer.clear();

      _audioStreamSubscription = rawByteStream.listen(
        _handleIncomingBytes,
        onError: (Object error, StackTrace stack) {
          debugPrint("Pipeline Stream Error: $error");
          _handlePipelineFailure();
        },
        onDone: () => stopAsync(),
        cancelOnError: false,
      );
      return true;
    } catch (e) {
      _isProcessing = false;
      return false;
    }
  }

  void _handleIncomingBytes(Uint8List chunk) {
    if (!_isProcessing) return;
    _fifoBuffer.add(chunk);

    while (_fifoBuffer.length >= AudioPipelineConfig.windowSizeBytes) {
      final Uint8List linearBytes = _fifoBuffer.takeBytes();
      final Uint8List windowBytes = Uint8List.sublistView(linearBytes, 0, AudioPipelineConfig.windowSizeBytes);

      if (linearBytes.length > AudioPipelineConfig.windowSizeBytes) {
        final Uint8List remainderBytes = Uint8List.sublistView(linearBytes, AudioPipelineConfig.windowSizeBytes);
        _fifoBuffer.add(remainderBytes);
      }

      final Int16List int16Samples = Int16List.view(
        windowBytes.buffer, 
        windowBytes.offsetInBytes, 
        AudioPipelineConfig.windowSizeSamples
      );

      // CRITICAL DSP STEP: Pass raw int samples through the suppressor cascade to get isolated vocal arrays
      final Float64List filteredFloatWindow = _suppressor.processWindow(int16Samples);

      if (_dspStreamController.hasListener && !_dspStreamController.isClosed) {
        _dspStreamController.add(filteredFloatWindow);
      }
    }
  }

  Future<void> stopAsync() async {
    if (!_isProcessing) return;
    _isProcessing = false;
    try {
      await _audioStreamSubscription?.cancel();
      _audioStreamSubscription = null;
      await _recorder.stop();
      _fifoBuffer.clear();
      _suppressor.flushFilters();
    } catch (e) {
      debugPrint("Error stopping intake: $e");
    }
  }

  Future<void> disposeAsync() async {
    await stopAsync();
    await _dspStreamController.close();
    await _recorder.dispose();
  }

  void _handlePipelineFailure() {
    _isProcessing = false;
    _audioStreamSubscription?.cancel();
    _fifoBuffer.clear();
    _suppressor.flushFilters();
  }
}