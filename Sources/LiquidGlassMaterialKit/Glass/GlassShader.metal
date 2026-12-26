// A port of MaterialGlass's AGSL shader (GlassShader.kt) to a SwiftUI layer
// effect. Everything is in points instead of pixels, all the batches of a
// scope are drawn in one pass, and the backdrop blur happens in here, because
// a SwiftUI layer effect can't be chained behind a separate blur.

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

namespace materialglass {

// Per shape: center.xy, halfSize.xy, radii (tl, tr, br, bl), tint rgba,
// mergeRadius, 3 unused. Keep in step with GlassUniforms.
constant int SHAPE_STRIDE = 16;
// Per batch: start, count, bounds (minX, minY, maxX, maxY), bevelWidth,
// extrusion, strength, aberration, blurSigma, outline.
constant int BATCH_STRIDE = 12;

// The rim is lit evenly all the way around. Lit from one side, a small corner
// looks rounder or sharper than the one across from it.
constant float RIM_STRENGTH = 0.5;
constant float OUTLINE_WIDTH = 1.0;
// The original's 2 px sampling step, at its 420 dpi.
constant float EPS = 0.762;

// Positive inside, 0 at the edge, negative outside. Each quadrant uses its
// own corner's radius (y points down, so p.y > 0 is the bottom half).
static float sdRoundedRect(float2 p, float2 halfSize, float4 radii) {
    float2 side = p.x > 0.0 ? float2(radii.y, radii.z) : float2(radii.x, radii.w);
    float corner = p.y > 0.0 ? side.y : side.x;
    corner = clamp(corner, 0.0, min(halfSize.x, halfSize.y));
    float2 q = abs(p) - halfSize + corner;
    return -(length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner);
}

// The merged distance field of one batch. Each shape joins the union with the
// larger of its own merge radius and that of the shape nearest this point so
// far, so a pair blobs within whichever of the two reaches further.
//
// `tint` blends with the same weights as the distances, so the tint's seam
// tracks the shape's.
static float sceneSDF(float2 point, device const float *shapes, int start, int count, thread float4 *tint) {
    float d = -1.0e5;
    float nearest = -1.0e5;
    float nearestMerge = 0.0;
    float4 mixed = float4(0.0);
    for (int i = 0; i < count; i++) {
        device const float *s = shapes + (start + i) * SHAPE_STRIDE;
        float di = sdRoundedRect(point - float2(s[0], s[1]), float2(s[2], s[3]), float4(s[4], s[5], s[6], s[7]));
        float merge = s[12];
        float k = max(merge, nearestMerge);
        float h = k <= 0.0
            ? (d > di ? 1.0 : 0.0)
            : clamp(0.5 + 0.5 * (d - di) / k, 0.0, 1.0);
        mixed = mix(float4(s[8], s[9], s[10], s[11]), mixed, h);
        d = k <= 0.0 ? max(d, di) : mix(di, d, h) + k * h * (1.0 - h);
        if (di > nearest) {
            nearest = di;
            nearestMerge = merge;
        }
    }
    *tint = mixed;
    return d;
}

static float surfaceHeight(float2 point, device const float *shapes, int start, int count, float bevel, float extrusion) {
    float4 unused;
    float t = clamp(sceneSDF(point, shapes, start, count, &unused) / bevel, 0.0, 1.0);
    return extrusion * sqrt(1.0 - (1.0 - t) * (1.0 - t));
}

// The backdrop at `point`, blurred, with each channel read from its own
// offset. 13 taps on two rings stand in for the Gaussian.
static float3 sampleBackdrop(SwiftUI::Layer layer, float2 point, float2 offset, float2 fringe, float sigma) {
    float2 r = point + offset + fringe;
    float2 g = point + offset;
    float2 b = point + offset - fringe;
    bool split = dot(fringe, fringe) > 1.0e-4;
    if (sigma <= 0.0) {
        half4 center = layer.sample(g);
        if (!split) { return float3(center.rgb); }
        return float3(layer.sample(r).r, center.g, layer.sample(b).b);
    }
    float3 sum = float3(0.0);
    float total = 0.0;
    for (int i = 0; i < 13; i++) {
        bool inner = i < 5;
        float radius = i == 0 ? 0.0 : (inner ? 0.9 : 1.8);
        float angle = inner ? float(i) * 1.5707963 : (float(i) + 0.5) * 0.7853982;
        float weight = exp(-0.5 * radius * radius);
        float2 tap = float2(cos(angle), sin(angle)) * radius * sigma;
        half4 center = layer.sample(g + tap);
        float3 seen = split
            ? float3(layer.sample(r + tap).r, center.g, layer.sample(b + tap).b)
            : float3(center.rgb);
        sum += seen * weight;
        total += weight;
    }
    return sum / total;
}

} // namespace materialglass

[[ stitchable ]] half4 materialGlass(
    float2 position,
    SwiftUI::Layer layer,
    device const float *shapes, int shapesLength,
    device const float *batches, int batchesLength,
    float pixelsPerPoint
) {
    using namespace materialglass;

    half4 result = layer.sample(position);

    for (int offset = 0; offset + BATCH_STRIDE <= batchesLength; offset += BATCH_STRIDE) {
        device const float *batch = batches + offset;
        // Nearly every pixel of the screen stops here.
        if (position.x < batch[2] || position.y < batch[3] || position.x > batch[4] || position.y > batch[5]) {
            continue;
        }
        int start = int(batch[0]);
        int count = int(batch[1]);
        if ((start + count) * SHAPE_STRIDE > shapesLength) { continue; }
        float bevel = batch[6];
        float extrusion = batch[7];
        float strength = batch[8];
        float aberration = batch[9];
        float sigma = batch[10];
        float outline = batch[11];

        float4 tint;
        float d = sceneSDF(position, shapes, start, count, &tint);
        float aa = 1.0 / pixelsPerPoint;
        float mask = smoothstep(-aa, aa, d);
        if (mask <= 0.0) { continue; }

        float3 lit;
        if (d > bevel + EPS) {
            // Past the bevel the surface is flat: no refraction, fringing or
            // rim. That's most of a big button, and it skips four SDF passes.
            float3 seen = sampleBackdrop(layer, position, float2(0.0), float2(0.0), sigma);
            lit = mix(seen, tint.rgb, tint.a);
        } else {
            float left = surfaceHeight(position - float2(EPS, 0.0), shapes, start, count, bevel, extrusion);
            float right = surfaceHeight(position + float2(EPS, 0.0), shapes, start, count, bevel, extrusion);
            float above = surfaceHeight(position - float2(0.0, EPS), shapes, start, count, bevel, extrusion);
            float below = surfaceHeight(position + float2(0.0, EPS), shapes, start, count, bevel, extrusion);
            float3 n = normalize(float3(left - right, above - below, 2.0 * EPS));

            // refract((0, 0, 1), n, 1 / 1.5), written out: its xy is all
            // that's needed.
            float eta = 1.0 / 1.5;
            float cosine = n.z;
            float k = 1.0 - eta * eta * (1.0 - cosine * cosine);
            float2 bend = -(eta * cosine + sqrt(max(k, 0.0))) * n.xy;
            float3 seen = sampleBackdrop(layer, position, bend * strength, bend * aberration, sigma);
            float3 tinted = mix(seen, tint.rgb, tint.a);

            float rim = (1.0 - cosine) * RIM_STRENGTH;
            lit = clamp(tinted + rim, 0.0, 1.0);
        }
        if (outline != 0.0) {
            float3 line = float3(outline > 0.0 ? 0.0 : 1.0);
            lit = mix(line, lit, smoothstep(OUTLINE_WIDTH - aa, OUTLINE_WIDTH + aa, d));
        }
        result = mix(result, half4(half3(lit), 1.0h), half(mask));
    }
    return result;
}
