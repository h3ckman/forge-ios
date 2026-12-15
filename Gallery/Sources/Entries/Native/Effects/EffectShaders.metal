// SPDX-License-Identifier: AGPL-3.0-only
// The shaders behind the Gallery's `native.shaders` entry (Effects.swift): one each for
// SwiftUI's `distortionEffect`, `colorEffect` and `layerEffect`.
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Hot air over a nozzle: pixels near `tip` sway sideways in waves that rise over time.
/// Strongest at the tip, fading over `radius`, and biased upward, where the hot air goes.
[[ stitchable ]] float2 heatShimmer(float2 position, float time, float2 tip, float radius, float strength) {
    float2 delta = position - tip;
    float above = delta.y < 0 ? 1.0 : 0.35;
    float falloff = exp(-length(delta) / max(radius, 1.0)) * above;
    float wave = sin(position.y * 0.11 + time * 7.0) * 0.6 + sin(position.y * 0.27 + position.x * 0.04 + time * 11.0) * 0.4;
    float rise = sin(position.x * 0.09 - time * 5.0);
    return position + float2(wave, rise * 0.35) * strength * falloff;
}

/// Printed layer lines: each band of `height` points is a rounded bead, brightest in its middle
/// and darker at the seams between layers.
[[ stitchable ]] half4 layerLines(float2 position, half4 color, float height, float strength) {
    float within = fmod(position.y, max(height, 1.0)) / max(height, 1.0);
    float seam = pow(abs(within - 0.5) * 2.0, 3.0);
    half shade = half(1.0 - strength * seam);
    return half4(color.rgb * shade, color.a);
}

/// Layer wobble (Z-banding): each layer shifts sideways by a little, as a wobbly Z axis prints.
[[ stitchable ]] float2 layerWobble(float2 position, float height, float amount, float time) {
    float layer = floor(position.y / max(height, 1.0));
    return float2(position.x + sin(layer * 0.7 + time * 2.0) * amount, position.y);
}

/// A ripple from `origin`: a ring travels out at `speed` points a second, and each point it has
/// passed swings along the ring's direction, dying away with time and with distance behind
/// the ring. The crests catch a little light.
[[ stitchable ]] half4 ripple(float2 position, SwiftUI::Layer layer, float2 origin, float elapsed,
                              float amplitude, float wavelength, float speed, float decay) {
    float2 delta = position - origin;
    float distance = length(delta);
    float behind = elapsed * speed - distance;
    if (behind <= 0 || amplitude <= 0) {
        return layer.sample(position);
    }
    float envelope = exp(-decay * elapsed) * exp(-behind / (wavelength * 3.0));
    float wave = sin(behind / max(wavelength, 1.0) * 6.2831853) * envelope;
    float2 direction = distance > 0.001 ? delta / distance : float2(0.0);
    half4 color = layer.sample(position - direction * wave * amplitude);
    color.rgb += half3(half(wave * 0.12) * color.a);
    return color;
}
