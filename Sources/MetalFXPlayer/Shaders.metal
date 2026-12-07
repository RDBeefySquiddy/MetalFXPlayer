#include <metal_stdlib>
using namespace metal;
struct VertexOutput { float4 position [[position]]; float2 uv; };
vertex VertexOutput videoVertex(uint id [[vertex_id]], constant float4 &crop [[buffer(0)]]) {
    const float2 points[] = {float2(-1, -1), float2(3, -1), float2(-1, 3)};
    float2 p = points[id];
    float2 uv = float2((p.x + 1) * 0.5, (1 - p.y) * 0.5);
    return {float4(p, 0, 1), crop.xy + uv * crop.zw};
}
fragment float4 videoFragment(VertexOutput in [[stage_in]], texture2d<float> image [[texture(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    return float4(image.sample(s, in.uv).rgb, 1);
}
