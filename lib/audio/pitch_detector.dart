import 'dart:math' as math;
import 'dart:typed_data';

/// High-performance time-domain Autocorrelation Pitch Detection Engine
/// optimized for Hindustani Classical vocal boundaries.
class PitchDetector {
  final double sampleRate;
  final double rmsThreshold;

  // Vocal tracking limits translated to sample window offsets (lags)
  late final int minLag;
  late final int maxLag;

  PitchDetector({
    this.sampleRate = 44100.0,
    this.rmsThreshold = 0.015, // Absolute signal amplitude gate threshold
  }) {
    // 44100 / 500 Hz = ~88 samples lag
    minLag = (sampleRate / 500.0).floor();
    // 44100 / 60 Hz = ~735 samples lag
    maxLag = (sampleRate / 60.0).ceil();
  }

  /// Analyzes a filtered mathematical window frame to extract raw fundamental frequency (f0).
  double detectPitch(Float64List signal) {
    final int N = signal.length;

    // Step 1: Compute Root Mean Square (RMS) to enforce a strict noise gate
    double sumSquares = 0.0;
    for (int i = 0; i < N; i++) {
      sumSquares += signal[i] * signal[i];
    }
    final double rms = math.sqrt(sumSquares / N);

    // If signal power drops below the threshold, treat it as complete silence (0.0 Hz)
    if (rms < rmsThreshold) {
      return 0.0;
    }

    // Step 2: Run sliding center-wave autocorrelation over the constrained vocal bounds
    int bestLag = -1;
    double maxCorrelation = -double.infinity;
    
    // Allocate buffer for storing correlation coefficients across the valid search spectrum
    final int searchRange = maxLag - minLag + 1;
    final Float64List r = Float64List(searchRange);

    for (int lag = minLag; lag <= maxLag; lag++) {
      double correlationSum = 0.0;
      
      // Compute inner dot product for shifting timeline window
      for (int n = 0; n < N - lag; n++) {
        correlationSum += signal[n] * signal[n + lag];
      }

      final int rIndex = lag - minLag;
      r[rIndex] = correlationSum;

      // Track the absolute maximal peak correlation coefficient
      if (correlationSum > maxCorrelation) {
        maxCorrelation = correlationSum;
        bestLag = lag;
      }
    }

    // Step 3: Sanity check the tracking state boundaries
    if (bestLag == -1 || bestLag == maxLag || bestLag == minLag) {
      return 0.0; // Inconclusive or out-of-bounds frame tracking
    }

    // Step 4: Parabolic Interpolation for sub-sample microtonal accuracy
    // Fits a parabola across the maximum peak and its two immediate adjacent neighbors
    final int peakIdx = bestLag - minLag;
    final double alpha = r[peakIdx - 1];
    final double beta = r[peakIdx];
    final double gamma = r[peakIdx + 1];

    // Compute the true mathematical peak offset position
    final double denominator = 2.0 * (alpha - 2.0 * beta + gamma);
    double exactLag = bestLag.toDouble();
    if (denominator.abs() > 1e-5) {
      final double p = (alpha - gamma) / denominator;
      exactLag += p;
    }

    // Translate the optimized mathematical lag offset into frequency Hertz
    final double f0 = sampleRate / exactLag;

    // Safety clamp double check for vocal tracking boundaries
    if (f0 >= 60.0 && f0 <= 500.0) {
      return f0;
    }

    return 0.0;
  }
}