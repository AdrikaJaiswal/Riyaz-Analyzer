import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'audio/audio_intake_pipeline.dart';
import 'audio/pitch_detector.dart';
import 'audio/swara_mapper.dart';

void main() {
  runApp(const MaterialApp(
    home: RiyazDashboardHUD(),
    debugShowCheckedModeBanner: false,
  ));
}

class HarmoniumScaleEntry {
  final String westernName;
  final double frequencyHz;

  const HarmoniumScaleEntry({
    required this.westernName,
    required this.frequencyHz,
  });
}

class RiyazDashboardHUD extends StatefulWidget {
  const RiyazDashboardHUD({super.key});

  @override
  State<RiyazDashboardHUD> createState() => _RiyazDashboardHUDState();
}

class _RiyazDashboardHUDState extends State<RiyazDashboardHUD> {
  late final AudioIntakePipeline _audioPipeline;
  late final PitchDetector _pitchDetector;
  late SwaraMapper _swaraMapper;
  StreamSubscription<Float64List>? _pipelineSubscription;

  String _liveSwara = "--";
  int _liveCents = 0;
  double _liveHz = 0.0;
  bool _isRecording = false;

  static const List<HarmoniumScaleEntry> scaleDirectory = [
    HarmoniumScaleEntry(westernName: "G",   frequencyHz: 98.00),
    HarmoniumScaleEntry(westernName: "G#",  frequencyHz: 103.83),
    HarmoniumScaleEntry(westernName: "A",   frequencyHz: 110.00),
    HarmoniumScaleEntry(westernName: "A#",  frequencyHz: 116.54),
    HarmoniumScaleEntry(westernName: "B",   frequencyHz: 123.47),
    HarmoniumScaleEntry(westernName: "C",   frequencyHz: 130.81),
    HarmoniumScaleEntry(westernName: "C#",  frequencyHz: 138.59),
    HarmoniumScaleEntry(westernName: "D",   frequencyHz: 146.83),
    HarmoniumScaleEntry(westernName: "D#",  frequencyHz: 155.56),
    HarmoniumScaleEntry(westernName: "E",   frequencyHz: 164.81),
    HarmoniumScaleEntry(westernName: "F",   frequencyHz: 174.61),
    HarmoniumScaleEntry(westernName: "F#",  frequencyHz: 185.00),

    HarmoniumScaleEntry(westernName: "G",   frequencyHz: 196.00),
    HarmoniumScaleEntry(westernName: "G#",  frequencyHz: 207.65),
    HarmoniumScaleEntry(westernName: "A",   frequencyHz: 220.00),
    HarmoniumScaleEntry(westernName: "A#",  frequencyHz: 233.08),
    HarmoniumScaleEntry(westernName: "B",   frequencyHz: 246.94),
    HarmoniumScaleEntry(westernName: "C",   frequencyHz: 261.63), 
    HarmoniumScaleEntry(westernName: "C#",  frequencyHz: 277.18),
    HarmoniumScaleEntry(westernName: "D",   frequencyHz: 293.66),
    HarmoniumScaleEntry(westernName: "D#",  frequencyHz: 311.13),
    HarmoniumScaleEntry(westernName: "E",   frequencyHz: 329.63),
    HarmoniumScaleEntry(westernName: "F",   frequencyHz: 349.23),
    HarmoniumScaleEntry(westernName: "F#",  frequencyHz: 369.99),
  ];

  HarmoniumScaleEntry _selectedScale = scaleDirectory[6];

  final List<int> _centsHistoryCache = [];
  static const int maxHistoryPoints = 100;

  @override
  void initState() {
    super.initState();
    _audioPipeline = AudioIntakePipeline();
    _pitchDetector = PitchDetector(sampleRate: 44100.0, rmsThreshold: 0.015);
    _swaraMapper = SwaraMapper(baseSaHz: _selectedScale.frequencyHz);
  }

  void _changeActiveScale(HarmoniumScaleEntry profile) {
    setState(() {
      _selectedScale = profile;
      _swaraMapper = SwaraMapper(baseSaHz: profile.frequencyHz);
      _audioPipeline.setScaleConfig(profile.frequencyHz);
      _centsHistoryCache.clear(); 
    });
  }

  Future<void> _togglePipeline() async {
    if (_isRecording) {
      await _audioPipeline.stopAsync();
      await _pipelineSubscription?.cancel();
      _pipelineSubscription = null;
      setState(() {
        _isRecording = false;
        _liveSwara = "--";
        _liveCents = 0;
        _liveHz = 0.0;
        _centsHistoryCache.clear();
      });
    } else {
      _pipelineSubscription = _audioPipeline.onFilteredWindowReady.listen((Float64List windowFrame) {
        final double detectedHz = _pitchDetector.detectPitch(windowFrame);
        final SwaraState swaraMapping = _swaraMapper.mapHzToSwara(detectedHz);

        if (detectedHz > 0.0) {
          _centsHistoryCache.add(swaraMapping.centsDeviation);
        } else {
          _centsHistoryCache.add(-999); 
        }

        if (_centsHistoryCache.length > maxHistoryPoints) {
          _centsHistoryCache.removeAt(0);
        }

        setState(() {
          _liveHz = detectedHz;
          _liveSwara = swaraMapping.swaraLabel;
          _liveCents = swaraMapping.centsDeviation;
        });
      });

      final bool success = await _audioPipeline.startAsync();
      setState(() {
        _isRecording = success;
      });
    }
  }

  void _showScaleSelectorModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (BuildContext ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "SELECT TARGET SCALE REFERENCE",
                style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.0),
              ),
              const Divider(color: Colors.white12, height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: scaleDirectory.length,
                  itemBuilder: (context, index) {
                    final item = scaleDirectory[index];
                    final bool isCurrent = item.frequencyHz == _selectedScale.frequencyHz;
                    return ListTile(
                      dense: true,
                      leading: Icon(Icons.music_note, color: isCurrent ? Colors.amberAccent : Colors.white30),
                      title: Text(
                        item.westernName, 
                        style: TextStyle(
                          color: isCurrent ? Colors.amberAccent : Colors.white, 
                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal
                        ),
                      ),
                      trailing: Text("${item.frequencyHz.toStringAsFixed(2)} Hz", style: const TextStyle(color: Colors.white24, fontFamily: 'Courier')),
                      selected: isCurrent,
                      onTap: () {
                        _changeActiveScale(item);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _pipelineSubscription?.cancel();
    _audioPipeline.disposeAsync();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F14),
      appBar: AppBar(
        title: const Text("Riyaz Analyzer Pro", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF161622),
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: _showScaleSelectorModal,
            icon: const Icon(Icons.tune, color: Colors.amberAccent, size: 18),
            label: Text(
              _selectedScale.westernName,
              style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ================= TOP HUD PANEL =================
              Card(
                color: const Color(0xFF161622),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                  child: Column(
                    children: [
                      Text(
                        _liveHz > 0.0 ? "SCALE: ${_selectedScale.westernName}" : "AWAITING KEY TARGET INPUT",
                        style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _liveSwara,
                        style: const TextStyle(color: Colors.amberAccent, fontSize: 96, fontWeight: FontWeight.w900, height: 1.1),
                      ),
                      const SizedBox(height: 24),
                      
                      // GIANT HIGH-VISIBILITYAccessible DEVIATION GAUGE
                      _buildHypermetropiaFriendlyGauge(_liveCents, _liveHz > 0.0),
                      
                      const SizedBox(height: 24),
                      Text(
                        _liveHz > 0.0 ? "${_liveHz.toStringAsFixed(1)} Hz  |  $_liveCents Cents" : "--- Hz",
                        style: const TextStyle(color: Colors.white60, fontFamily: 'Courier', fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ================= BOTTOM HISTORICAL GRAPH (DOWNSCALED) =================
              Expanded(
                flex: 1, 
                child: Card(
                  color: const Color(0xFF09090F),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "PITCH STABILITY GRAPH TRACKER",
                          style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: ClipRRect(
                            child: CustomPaint(
                              painter: RollingPitchHistoryPainter(history: _centsHistoryCache),
                              child: Container(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              ElevatedButton(
                onPressed: _togglePipeline,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isRecording ? const Color(0xFFE53935) : const Color.fromARGB(255, 28, 158, 33),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  _isRecording ? "STOP" : "START",
                  style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Generates a massive, heavy-duty visual block meter tailored for far-distance viewing without glasses.
  Widget _buildHypermetropiaFriendlyGauge(int cents, bool isActive) {
    final double alignmentOffset = isActive ? (cents / 50.0).clamp(-1.0, 1.0) : 0.0;
    
    // Bright neon high-contrast accessibility colors
    Color indicatorColor = const Color(0xFF00E676); // High-Vis Neon Green
    if (cents.abs() > 5) indicatorColor = const Color(0xFFFF9100); // High-Vis Deep Orange
    if (cents.abs() > 20) indicatorColor = const Color(0xFFFF1744); // High-Vis Bright Red

    return Container(
      height: 50, // Massive track height block
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0F), 
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10, width: 2)
      ),
      child: Stack(
        children: [
          // Center Reference Line (0 Cents Target Lock Anchor Notch)
          Align(
            alignment: Alignment.center,
            child: Container(
              width: 4,
              height: double.infinity,
              color: Colors.white30,
            ),
          ),
          
          // Giant Sliding Block Cursor Panel
          FractionalTranslation(
            translation: Offset(alignmentOffset * 0.43, 0.0),
            child: Align(
              alignment: Alignment.center,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 40),
                width: 55, // Massive wide sliding capsule cursor block
                height: 42, // Fills out the vertical highway block cleanly
                decoration: BoxDecoration(
                  color: isActive ? indicatorColor : Colors.white12, 
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: isActive ? [
                    BoxShadow(
                      color: indicatorColor.withAlpha(200),
                      blurRadius: 16,
                      spreadRadius: 4,
                    )
                  ] : null,
                ),
                child: Center(
                  child: Container(
                    width: 4,
                    height: 20,
                    color: Colors.black38, // Internal cursor crosshair notch for absolute alignment tracking
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RollingPitchHistoryPainter extends CustomPainter {
  final List<int> history;
  RollingPitchHistoryPainter({required this.history});

  @override
  void paint(Canvas canvas, Size size) {
    final double midY = size.height / 2;
    final Paint referencePaint = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.0;

    referencePaint.color = Colors.greenAccent.withAlpha(26);
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), referencePaint);

    referencePaint.color = Colors.white.withAlpha(13);
    final double warningOffset = (20.0 / 50.0) * (size.height / 2);
    canvas.drawLine(Offset(0, midY - warningOffset), Offset(size.width, midY - warningOffset), referencePaint);
    canvas.drawLine(Offset(0, midY + warningOffset), Offset(size.width, midY + warningOffset), referencePaint);

    if (history.isEmpty) return;

    final Paint linePaint = Paint()
      ..color = Colors.amberAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final Path path = Path();
    final double stepX = size.width / (_RiyazDashboardHUDState.maxHistoryPoints - 1);
    bool isFirstPoint = true;

    for (int i = 0; i < history.length; i++) {
      final int cents = history[i];
      final double x = i * stepX;

      if (cents == -999) { isFirstPoint = true; continue; }

      final double normalizedCents = cents.clamp(-50, 50) / 50.0;
      final double y = midY - (normalizedCents * (size.height / 2));

      if (isFirstPoint) { path.moveTo(x, y); isFirstPoint = false; } else { path.lineTo(x, y); }
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant RollingPitchHistoryPainter oldDelegate) => true;
}