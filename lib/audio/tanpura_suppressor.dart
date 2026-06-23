import 'dart:math' as math;
import 'dart:typed_data';

/// Encapsulates the mathematical coefficients and historical memory states of a single Biquad filter instance.
class BiquadNode {
  final double targetFrequency;
  final double qFactor;

  // Normalized Filter Coefficients
  late double b0, b1, b2, a1, a2;

  // Internal Delay Line Memory Registers (History States)
  double x1 = 0.0, x2 = 0.0; // Input history
  double y1 = 0.0, y2 = 0.0; // Output history

  BiquadNode({required this.targetFrequency, this.qFactor = 30.0, double sampleRate = 44100.0}) {
    _calculateNotchCoefficients(sampleRate);
  }

  /// Calculates digital biquad notch coefficients using standard audio DSP equations.
  void _calculateNotchCoefficients(double fs) {
    final double omega = 2.0 * math.pi * targetFrequency / fs;
    final double alpha = math.sin(omega) / (2.0 * qFactor);
    final double cosOmega = math.cos(omega);

    // Raw Direct Form I coefficients
    final double rawB0 = 1.0;
    final double rawB1 = -2.0 * cosOmega;
    final double rawB2 = 1.0;
    final double rawA0 = 1.0 + alpha;
    final double rawA1 = -2.0 * cosOmega;
    final double rawA2 = 1.0 - alpha;

    // Normalize everything by dividing by a0 to speed up calculation loops
    b0 = rawB0 / rawA0;
    b1 = rawB1 / rawA0;
    b2 = rawB2 / rawA0;
    a1 = rawA1 / rawA0;
    a2 = rawA2 / rawA0;
  }

  /// Resets internal history registers to prevent distortion artifacts when toggled.
  void clearMemory() {
    x1 = 0.0;
    x2 = 0.0;
    y1 = 0.0;
    y2 = 0.0;
  }
}

/// Cascaded digital signal processing engine designed to suppress complex Tanpura drone harmonics.
class TanpuraSuppressor {
  final List<BiquadNode> _cascadeNodes = [];
  final double sampleRate;

  /// Constructor configures the suppressor chain.
  TanpuraSuppressor({double baseSaHz = 138.59, this.sampleRate = 44100.0}) {
    updateScaleFrequencies(baseSaHz);
  }

  /// Dynamically updates and recalculates biquad coefficients for a new scale selection.
  void updateScaleFrequencies(double newBaseSaHz) {
  _cascadeNodes.clear();
  _cascadeNodes.add(BiquadNode(targetFrequency: newBaseSaHz, qFactor: 30.0, sampleRate: sampleRate));
  _cascadeNodes.add(BiquadNode(targetFrequency: newBaseSaHz * 1.5, qFactor: 30.0, sampleRate: sampleRate)); 
  _cascadeNodes.add(BiquadNode(targetFrequency: newBaseSaHz * 2.0, qFactor: 30.0, sampleRate: sampleRate)); 
  flushFilters();
}

  /// Transforms raw 16-bit signed integer PCM data into clean, normalized floating-point signals [-1.0, 1.0]
  Float64List processWindow(Int16List rawSamples) {
    final int numSamples = rawSamples.length;
    final Float64List processedBuffer = Float64List(numSamples);

    // Step 1: Normalize input Int16 data into linear floating-point workspace [-1.0, 1.0]
    for (int i = 0; i < numSamples; i++) {
      processedBuffer[i] = rawSamples[i] / 32768.0;
    }

    // Step 2: Pass the signal sample-by-sample through the cascaded chain of filters
    for (final node in _cascadeNodes) {
      for (int n = 0; n < numSamples; n++) {
        final double xn = processedBuffer[n];
        
        // Direct Form I Difference Equation execution
        final double yn = (node.b0 * xn) + 
                          (node.b1 * node.x1) + 
                          (node.b2 * node.x2) - 
                          (node.a1 * node.y1) - 
                          (node.a2 * node.y2);

        // Update node history states for next iteration step
        node.x2 = node.x1;
        node.x1 = xn;
        node.y2 = node.y1;
        node.y1 = yn;

        // Overwrite calculation buffer index with filtered node output
        processedBuffer[n] = yn;
      }
    }

    return processedBuffer;
  }

  /// Clear out entire cascade memory lines
  void flushFilters() {
    for (final node in _cascadeNodes) {
      node.clearMemory();
    }
  }
}