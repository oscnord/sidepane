#include <metal_stdlib>
using namespace metal;

struct PointerVertex {
    float4 position [[position]];
    float2 coordinate;
};

vertex float4 pictureVertex(uint id [[vertex_id]]) {
    return float4(id == 1 ? 3 : -1, id == 2 ? 3 : -1, 0, 1);
}

fragment float4 pictureFragment(float4 position [[position]], texture2d<float, access::read> picture [[texture(0)]]) {
    return float4(picture.read(uint2(position.xy)).rgb, 1);
}

/// `frame` is the pointer's origin and size as fractions of the screen, from the top left.
vertex PointerVertex pointerVertex(uint id [[vertex_id]], constant float4 &frame [[buffer(0)]]) {
    float2 corner = float2(id & 1, id >> 1);
    float2 point = frame.xy + corner * frame.zw;
    return { float4(point.x * 2 - 1, 1 - point.y * 2, 0, 1), corner };
}

fragment float4 pointerFragment(PointerVertex in [[stage_in]], texture2d<float> image [[texture(0)]]) {
    return image.sample(sampler(filter::linear), in.coordinate);
}
