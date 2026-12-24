#include <metal_stdlib>
using namespace metal;

// BC7 mode 6: one line through colour space per 4x4 block, 7-bit endpoints with a shared low bit, 16 steps.

constant float stepWeights[16] = { 0, 4, 9, 13, 17, 21, 26, 30, 34, 38, 43, 47, 51, 55, 60, 64 };

struct Endpoint {
    uint3 bits;
    uint lowBit;
    float3 color;
};

struct Fit {
    Endpoint from, to;
    uint steps[16];
    float error;
};

static Endpoint quantized(float3 color) {
    color = clamp(color, 0.0, 255.0);
    Endpoint best;
    float bestError = INFINITY;
    for (uint lowBit = 0; lowBit < 2; lowBit++) {
        uint3 bits = uint3(clamp(round((color - float(lowBit)) * 0.5), 0.0, 127.0));
        float3 result = float3(bits * 2 + lowBit);
        float error = length_squared(result - color);
        if (error < bestError) {
            bestError = error;
            best = { bits, lowBit, result };
        }
    }
    return best;
}

static Fit fitted(thread const float3 *pixels, float3 from, float3 to) {
    Fit fit = { quantized(from), quantized(to) };
    float3 line = fit.to.color - fit.from.color;
    float scale = 15 / max(length_squared(line), 1e-4);
    fit.error = 0;
    for (int i = 0; i < 16; i++) {
        uint step = uint(clamp(round(dot(pixels[i] - fit.from.color, line) * scale), 0.0, 15.0));
        fit.steps[i] = step;
        fit.error += length_squared(fit.from.color + line * (stepWeights[step] / 64) - pixels[i]);
    }
    return fit;
}

static float3 principalAxis(thread const float3 *pixels, float3 mean, float3 extent) {
    float3 xRow = 0, yzRow = 0;
    for (int i = 0; i < 16; i++) {
        float3 d = pixels[i] - mean;
        xRow += d * d.x;
        yzRow += float3(d.y * d.y, d.y * d.z, d.z * d.z);
    }
    float3x3 covariance = float3x3(xRow, float3(xRow.y, yzRow.xy), float3(xRow.z, yzRow.yz));
    float3 axis = extent * float3(1, xRow.y < 0 ? -1 : 1, xRow.z < 0 ? -1 : 1) + 1e-3;
    for (int i = 0; i < 4; i++) {
        axis = covariance * axis;
        axis /= max(max3(abs(axis.x), abs(axis.y), abs(axis.z)), 1e-6);
    }
    return axis / max(length(axis), 1e-6);
}

/// Least-squares endpoints for the steps already chosen.
static Fit refined(Fit fit, thread const float3 *pixels) {
    float fromFrom = 0, fromTo = 0, toTo = 0;
    float3 fromSum = 0, toSum = 0;
    for (int i = 0; i < 16; i++) {
        float to = stepWeights[fit.steps[i]] / 64, from = 1 - to;
        fromFrom += from * from;
        fromTo += from * to;
        toTo += to * to;
        fromSum += pixels[i] * from;
        toSum += pixels[i] * to;
    }
    float determinant = fromFrom * toTo - fromTo * fromTo;
    if (abs(determinant) < 1e-4) { return fit; }
    Fit better = fitted(pixels,
                        (fromSum * toTo - toSum * fromTo) / determinant,
                        (toSum * fromFrom - fromSum * fromTo) / determinant);
    return better.error < fit.error ? better : fit;
}

static ulong2 packed(Fit fit) {
    if (fit.steps[0] > 7) {
        Endpoint from = fit.from;
        fit.from = fit.to;
        fit.to = from;
        for (int i = 0; i < 16; i++) { fit.steps[i] = 15 - fit.steps[i]; }
    }
    ulong low = 1 << 6;
    for (int channel = 0; channel < 3; channel++) {
        low |= ulong(fit.from.bits[channel]) << (7 + channel * 14);
        low |= ulong(fit.to.bits[channel]) << (14 + channel * 14);
    }
    low |= ulong(0x3FFF) << 49 | ulong(fit.from.lowBit) << 63;
    ulong high = ulong(fit.to.lowBit) | ulong(fit.steps[0]) << 1;
    for (int i = 1; i < 16; i++) { high |= ulong(fit.steps[i]) << (4 * i); }
    return ulong2(low, high);
}

/// `area` is the origin and size to encode, in blocks.
kernel void encodeBlocks(texture2d<float, access::read> source [[texture(0)]],
                         device ulong2 *blocks [[buffer(0)]],
                         constant uint4 &area [[buffer(1)]],
                         uint2 position [[thread_position_in_grid]]) {
    uint2 origin = (area.xy + position) * 4;
    uint2 limit = uint2(source.get_width(), source.get_height()) - 1;
    float3 pixels[16];
    float3 mean = 0, lowest = 255, highest = 0;
    for (uint i = 0; i < 16; i++) {
        pixels[i] = source.read(min(origin + uint2(i & 3, i >> 2), limit)).rgb * 255;
        mean += pixels[i] / 16;
        lowest = min(lowest, pixels[i]);
        highest = max(highest, pixels[i]);
    }
    float3 axis = principalAxis(pixels, mean, highest - lowest);
    float start = INFINITY, end = -INFINITY;
    for (int i = 0; i < 16; i++) {
        float distance = dot(pixels[i] - mean, axis);
        start = min(start, distance);
        end = max(end, distance);
    }
    Fit fit = refined(fitted(pixels, mean + axis * start, mean + axis * end), pixels);
    blocks[position.y * area.z + position.x] = packed(fit);
}
