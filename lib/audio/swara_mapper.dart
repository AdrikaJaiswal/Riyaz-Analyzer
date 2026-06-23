import 'dart:math' as math;

/// Holds the output translation state of a microtonal conversion frame.
class SwaraState {
  final String swaraLabel;
  final int centsDeviation;
  final int rawSemitoneIndex;

  SwaraState({
    required this.swaraLabel,
    required this.centsDeviation,
    required this.rawSemitoneIndex,
  });

  /// Factory constructor representing complete silence or out-of-bounds inputs.
  factory SwaraState.silent() {
    return SwaraState(swaraLabel: "--", centsDeviation: 0, rawSemitoneIndex: -1);
  }
}

/// Computes Hindustani Classical Swara boundaries and microtonal deviation metrics
class SwaraMapper {
  final double baseSaHz;

  // Canonical Hindustani Swara Nomenclature Layout mapping directly to 12 Semitones
  static const List<String> _swaraLabels = [
    "Sa", // 0: Root Fundamental
    "re", // 1: Komal Rishabh
    "Re", // 2: Shuddh Rishabh
    "ga", // 3: Komal Gandhar
    "Ga", // 4: Shuddh Gandhar
    "ma", // 5: Shuddh Madhyam
    "Ma", // 6: Tivra Madhyam
    "Pa", // 7: Perfect Fifth
    "dha",// 8: Komal Dhaivat
    "Dha",// 9: Shuddh Dhaivat
    "ni", // 10: Komal Nishad
    "Ni"  // 11: Shuddh Nishad
  ];

  SwaraMapper({this.baseSaHz = 138.59}); // Default configuration anchored on C#3

  /// Transforms a linear frequency parameter into an isolated, rich SwaraState profile.
  SwaraState mapHzToSwara(double currentHz) {
    // Immediate return fallback gate if pitch processing is silent or invalid
    if (currentHz <= 0.0) {
      return SwaraState.silent();
    }

    // Mathematical Core: log2 ratio calculation to find exact fractional semitones
    final double totalFractionalSemitones = 12.0 * (math.log(currentHz / baseSaHz) / math.log(2.0));
    
    // Round to the closest whole integer to determine our target note center
    final int nearestSemitoneOffset = totalFractionalSemitones.round();
    
    // Extract microtonal precision variance scaled up to cents (-50 to +50 boundary bounds)
    final double exactCentsFraction = (totalFractionalSemitones - nearestSemitoneOffset) * 100.0;
    final int cents = exactCentsFraction.round();

    // Map the semitone offset back safely within our 12-note chromatic index spectrum via modulo operations
    int swaraIndex = nearestSemitoneOffset % 12;
    if (swaraIndex < 0) {
      swaraIndex += 12; // Handle octave dips under the configured Sa base chord comfortably
    }

    return SwaraState(
      swaraLabel: _swaraLabels[swaraIndex],
      centsDeviation: cents,
      rawSemitoneIndex: nearestSemitoneOffset,
    );
  }
}