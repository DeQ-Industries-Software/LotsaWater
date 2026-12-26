#include <metal_stdlib>
using namespace metal;

struct Vertex {
    packed_float2 position;
    packed_float2 uv;
    uchar4 color;
    packed_float3 normal;
};
struct Output {
    float4 position [[position]];
    float2 uv;
    float2 reflection;
    float3 color;
};

vertex Output waterVertex(uint id [[vertex_id]], const device Vertex *vertices [[buffer(0)]],
    constant float4 &geometry [[buffer(1)]])
{
    Vertex input = vertices[id];
    float2 unit = input.position;
    float2 surface = (unit * float2(2, -2) + float2(-1, 1)) * geometry.zw;
    float3 eye = normalize(float3(surface, -5));
    float3 normal = normalize(float3(float3(input.normal).xy / (geometry.zw * float2(2,-2)),
                                    float3(input.normal).z / 10));
    float3 reflected = reflect(eye, normal);
    float sphere = max(2 * length(reflected + float3(0,0,1)), 0.00001);
    return {float4(surface * geometry.xy, 0, 1), input.uv,
            reflected.xy / sphere + 0.5, float3(input.color.xyz)/255};
}

fragment float4 waterFragment(Output in [[stage_in]], texture2d<float> background [[texture(0)]],
                             texture2d<float> reflection [[texture(1)]])
{
    constexpr sampler imageSampler(coord::normalized, address::clamp_to_edge, filter::linear);
    return float4(saturate(background.sample(imageSampler,in.uv).rgb * in.color
                        + reflection.sample(imageSampler,in.reflection).rgb),1);
}
