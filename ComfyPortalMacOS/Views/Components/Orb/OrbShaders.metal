//
//  OrbShaders.metal
//  IconRenderingTestClaude
//
//  Raymarched glass "pillow" logo that can morph into a swirling orb.
//  Everything is a signed distance field so the logo and the orb can blend.
//

#include <metal_stdlib>
using namespace metal;

/// Must match `OrbUniforms` in OrbRenderer.swift field for field.
struct OrbUniforms {
    float4x4 objectFromWorld;
    float2 resolution;
    float time;
    float morph;      // 0 = pillow logo, 1 = round orb
    float thinking;   // 0 = calm clear glass, 1 = busy colored interior
    float padding0;
    float padding1;
    float padding2;
    float4 colorA;
    float4 colorB;
    float4 colorC;
};

struct OrbVertexOut {
    float4 position [[position]];
    float2 ndc;
};

/// One oversized triangle that covers the whole view.
vertex OrbVertexOut orbVertex(uint vertexID [[vertex_id]]) {
    const float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    OrbVertexOut out;
    out.position = float4(positions[vertexID], 0, 1);
    out.ndc = positions[vertexID];
    return out;
}

// MARK: - Noise

float hash31(float3 p) {
    p = fract(p * 0.3183099 + 0.1);
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float valueNoise(float3 x) {
    float3 i = floor(x);
    float3 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash31(i + float3(0, 0, 0)), hash31(i + float3(1, 0, 0)), f.x),
                   mix(hash31(i + float3(0, 1, 0)), hash31(i + float3(1, 1, 0)), f.x), f.y),
               mix(mix(hash31(i + float3(0, 0, 1)), hash31(i + float3(1, 0, 1)), f.x),
                   mix(hash31(i + float3(0, 1, 1)), hash31(i + float3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(float3 p) {
    float amplitude = 0.5;
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        sum += amplitude * valueNoise(p);
        p = p * 2.02 + float3(1.7, 9.2, 3.1);
        amplitude *= 0.5;
    }
    return sum;
}

// MARK: - Distance Field Primitives

float smoothMin(float a, float b, float k) {
    float h = saturate(0.5 + 0.5 * (b - a) / k);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float sdCapsule(float3 p, float3 a, float3 b, float r) {
    float3 pa = p - a;
    float3 ba = b - a;
    float h = saturate(dot(pa, ba) / dot(ba, ba));
    return length(pa - ba * h) - r;
}

/// Arc of a torus in the XY plane, symmetric around +Y.
/// `sc` is (sin, cos) of the half opening angle measured from +Y.
float sdCappedTorus(float3 p, float2 sc, float ra, float rb) {
    p.x = abs(p.x);
    float k = (sc.y * p.x > sc.x * p.y) ? dot(p.xy, sc) : length(p.xy);
    return sqrt(max(dot(p, p) + ra * ra - 2.0 * ra * k, 0.0)) - rb;
}

/// Rounded cylinder whose axis runs along X.
float sdRoundCylinderX(float3 p, float radius, float halfLength, float rounding) {
    float2 d = float2(length(p.yz) - radius + rounding, abs(p.x) - halfLength + rounding);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - rounding;
}

// MARK: - Pillow Logo

/// Puffy pillow lying in the XY plane, thickness along Z.
/// Flat-ish faces crimp to a seam at the edges, and the sides bow inward
/// so the corners poke out like a real pillow.
float sdPillowBody(float3 p) {
    float2 q = p.xy / float2(0.92, 0.8);
    float2 bowed = q * (1.0 + 0.13 * (1.0 - q.yx * q.yx));
    float2 a = abs(bowed);
    float seamRadius = pow(pow(a.x, 6.0) + pow(a.y, 6.0), 1.0 / 6.0);
    float puff = saturate((1.0 - a.x * a.x) * (1.0 - a.y * a.y));
    float halfThickness = 0.05 + 0.44 * pow(puff, 0.7);
    float seamDistance = (seamRadius - 1.0) * 0.8;
    float faceDistance = abs(p.z) - halfThickness;
    return max(seamDistance, faceDistance) - 0.035;
}

/// Little tassels hanging off each corner.
float sdTassels(float3 p) {
    float3 corner = float3(0.79, 0.69, 0.0);
    float3 m = float3(abs(p.x), abs(p.y), p.z);
    float3 outward = normalize(float3(corner.x, corner.y * 0.9, 0.0));
    float cord = sdCapsule(m, corner, corner + outward * 0.08, 0.03);
    // Teardrop tuft: a small knot that flares into a rounder end.
    float knot = length(m - (corner + outward * 0.10)) - 0.045;
    float tuft = length(m - (corner + outward * 0.20)) - 0.085;
    return smoothMin(smoothMin(cord, knot, 0.03), tuft, 0.05);
}

/// Headband arcing over the top with a cup on each side.
float sdHeadphones(float3 p) {
    float3 c = p - float3(0.0, -0.02, 0.06);
    const float halfOpening = 1.80;
    float band = sdCappedTorus(c, float2(sin(halfOpening), cos(halfOpening)), 1.08, 0.085);
    float3 cupPoint = float3(abs(c.x) - 1.04, c.y + 0.18, c.z);
    float cup = sdRoundCylinderX(cupPoint, 0.34, 0.14, 0.08);
    float3 capPoint = float3(abs(c.x) - 1.19, c.y + 0.18, c.z);
    float cap = sdRoundCylinderX(capPoint, 0.24, 0.05, 0.04);
    return smoothMin(smoothMin(band, cup, 0.07), cap, 0.04);
}

float sdPillowLogo(float3 p) {
    float pillow = smoothMin(sdPillowBody(p), sdTassels(p), 0.05);
    return smoothMin(pillow, sdHeadphones(p), 0.03);
}

// MARK: - Scene

float sceneDistance(float3 p, constant OrbUniforms &u) {
    const float logoScale = 0.74;
    float logo = sdPillowLogo(p / logoScale) * logoScale;

    float t = u.time;
    float wobble = sin(p.x * 3.1 + t * 1.7) * sin(p.y * 2.7 - t * 1.3) * sin(p.z * 3.3 + t * 1.1);
    float orb = length(p) - 0.9 + 0.03 * u.thinking * wobble;

    float morph = smoothstep(0.0, 1.0, u.morph);
    float d = mix(logo, orb, morph);
    // Mid-morph bulge so the transition reads as liquid instead of a crossfade.
    d += 0.07 * sin(3.14159 * morph) * wobble;
    // Slow breathing while the logo is thinking.
    d -= 0.012 * u.thinking * (1.0 - morph) * sin(t * 2.4);
    return d;
}

float3 sceneNormal(float3 p, constant OrbUniforms &u) {
    const float2 k = float2(1, -1);
    const float e = 0.0015;
    return normalize(k.xyy * sceneDistance(p + k.xyy * e, u) +
                     k.yyx * sceneDistance(p + k.yyx * e, u) +
                     k.yxy * sceneDistance(p + k.yxy * e, u) +
                     k.xxx * sceneDistance(p + k.xxx * e, u));
}

/// Colored smoke inside the glass. Returns color and density.
float4 interiorSwirl(float3 p, constant OrbUniforms &u) {
    float t = u.time;
    float3 q = p * 1.7;
    float3 warp = float3(fbm(q + float3(0.0, 0.0, t * 0.25)),
                         fbm(q + float3(5.2, 1.3, 2.8) - t * 0.2),
                         fbm(q + float3(2.1, 7.7, 4.4) + t * 0.15));
    float v = fbm(q + 2.2 * warp + t * 0.1);
    float3 color = mix(u.colorA.rgb, u.colorB.rgb, smoothstep(0.35, 0.65, v));
    color = mix(color, u.colorC.rgb, smoothstep(0.45, 0.8, warp.y));
    float activity = max(u.morph, u.thinking * 0.55);
    float density = mix(0.08, 0.95, activity) * smoothstep(0.25, 0.6, v + 0.25 * activity);
    return float4(color, density);
}

// MARK: - Shading

/// Shades the glass at an object-space surface point. Output is premultiplied.
float4 shadeGlass(float3 p, float3 rd, float3x3 worldFromObject, constant OrbUniforms &u) {
    float3 n = sceneNormal(p, u);
    float3 nWorld = worldFromObject * n;
    float3 rdWorld = worldFromObject * rd;

    float facing = saturate(dot(nWorld, -rdWorld));
    float fresnel = pow(1.0 - facing, 2.2);

    // Walk through the inside along the refracted ray to find thickness and the back wall.
    float3 rdInside = refract(rd, n, 1.0 / 1.25);
    if (length_squared(rdInside) < 0.5) { rdInside = rd; }
    float3 entry = p - n * 0.01;
    float travel = 0.0;
    for (int i = 0; i < 40; i++) {
        float d = -sceneDistance(entry + rdInside * travel, u);
        if (d < 0.002 || travel > 3.0) { break; }
        travel += max(d * 0.8, 0.008);
    }
    float3 exitNormal = sceneNormal(entry + rdInside * travel, u);
    float backRim = pow(1.0 - saturate(dot(exitNormal, rdInside)), 2.0);

    float3 swirlColor = float3(0.0);
    float swirlAlpha = 0.0;
    const int swirlSamples = 6;
    for (int i = 0; i < swirlSamples; i++) {
        float3 samplePoint = entry + rdInside * travel * ((float(i) + 0.5) / float(swirlSamples));
        float4 s = interiorSwirl(samplePoint, u);
        swirlColor += s.rgb * s.a;
        swirlAlpha += s.a;
    }
    swirlColor /= float(swirlSamples);
    swirlAlpha /= float(swirlSamples);

    float3 color = swirlColor;
    float alpha = swirlAlpha;

    // Faint body tint that gets stronger where the glass is thicker.
    float3 bodyTint = mix(mix(u.colorA.rgb, u.colorB.rgb, 0.6), float3(1.0), 0.3);
    float bodyAlpha = 0.10 + 0.16 * saturate(travel * 0.5);
    color += bodyTint * bodyAlpha * (1.0 - alpha);
    alpha += bodyAlpha * (1.0 - alpha);

    // Thin-film style rim that drifts through the palette.
    float3 film = 0.5 + 0.5 * cos(6.28318 * (fresnel * 1.2 + u.time * 0.03 + float3(0.0, 0.33, 0.67)));
    float3 rimColor = mix(mix(u.colorA.rgb, u.colorB.rgb, film.x), u.colorC.rgb, film.z * 0.5);
    rimColor = mix(rimColor, float3(1.0), 0.15);
    float rimAlpha = saturate(fresnel * 1.0 + backRim * 0.45);
    color = color * (1.0 - rimAlpha) + rimColor * rimAlpha;
    alpha += rimAlpha * (1.0 - alpha);

    // Studio light highlight plus a soft sky reflection, both fixed in world space.
    float3 lightDir = normalize(float3(-0.5, 0.8, 0.6));
    float3 halfVector = normalize(lightDir - rdWorld);
    float specular = pow(saturate(dot(nWorld, halfVector)), 60.0) * 0.8;
    float3 reflected = reflect(rdWorld, nWorld);
    float sky = smoothstep(0.0, 1.0, reflected.y) * 0.3 * (0.3 + fresnel);
    color += specular + sky;
    alpha = saturate(alpha + specular + sky * 0.5);

    return float4(min(color, float3(1.0)), alpha);
}

fragment float4 orbFragment(OrbVertexOut in [[stage_in]], constant OrbUniforms &u [[buffer(0)]]) {
    float minSide = min(u.resolution.x, u.resolution.y);
    float2 uv = in.ndc * u.resolution / minSide;

    const float cameraDistance = 4.2;
    const float lensScale = 0.36;
    float3 rayOriginWorld = float3(0.0, 0.0, cameraDistance);
    float3 rayDirWorld = normalize(float3(uv * lensScale, -1.0));

    float3x3 objectFromWorld = float3x3(u.objectFromWorld[0].xyz, u.objectFromWorld[1].xyz, u.objectFromWorld[2].xyz);
    float3x3 worldFromObject = transpose(objectFromWorld);
    float3 ro = objectFromWorld * rayOriginWorld;
    float3 rd = objectFromWorld * rayDirWorld;

    // Only march inside a bounding sphere around the logo.
    const float boundsRadius = 1.4;
    float b = dot(ro, rd);
    float c = dot(ro, ro) - boundsRadius * boundsRadius;
    float h = b * b - c;
    if (h < 0.0) { return float4(0.0); }
    float t = max(-b - sqrt(h), 0.0);
    float tMax = -b + sqrt(h);

    // Pixel footprint in world units, used to soften the silhouette.
    float pixelAngle = 2.0 * lensScale / minSide;
    float closest = 1e5;
    float closestT = t;

    for (int i = 0; i < 110; i++) {
        float d = sceneDistance(ro + rd * t, u);
        if (d < closest) { closest = d; closestT = t; }
        if (d < 0.001) {
            return shadeGlass(ro + rd * t, rd, worldFromObject, u);
        }
        t += d * 0.6;
        if (t > tMax) { break; }
    }

    // Near miss: draw a partial-coverage edge so the outline is antialiased.
    float footprint = pixelAngle * closestT;
    if (closest < footprint) {
        float coverage = 1.0 - closest / footprint;
        return shadeGlass(ro + rd * closestT, rd, worldFromObject, u) * coverage;
    }
    return float4(0.0);
}
