#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uSeed;
    float uChaos;
    float uGrain;
    float uTime;
    float uColorCount;
    vec2 uResolution;
    vec4 uColor0;
    vec4 uColor1;
    vec4 uColor2;
    vec4 uColor3;
    vec4 uColor4;
    vec4 uColor5;
};

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

vec2 hash21(float p) {
    vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float hash21v(vec2 p) {
    vec3 p3 = fract(p.xyx * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 grad2(vec2 p) {
    float a = hash21v(p) * 6.28318530718;
    return vec2(cos(a), sin(a));
}

// Smooth 2D gradient noise in [-1, 1]
float gnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    float a = dot(grad2(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
    float b = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
    float c = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
    float d = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));

    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
    float val = 0.0;
    float amp = 0.55;
    mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
    for (int i = 0; i < 3; i++) {
        val += amp * gnoise(p);
        p = rot * p * 2.02 + vec2(13.7, 7.3);
        amp *= 0.5;
    }
    return val;
}

vec3 getColor(int idx) {
    if (idx == 0) return uColor0.rgb;
    if (idx == 1) return uColor1.rgb;
    if (idx == 2) return uColor2.rgb;
    if (idx == 3) return uColor3.rgb;
    if (idx == 4) return uColor4.rgb;
    return uColor5.rgb;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 res = max(uResolution, vec2(1.0));
    float aspect = res.x / res.y;

    // Gentle ultrawide normalization so compositions breathe nicely on 16:9 and 21:9
    float effAspect = mix(1.0, aspect, 0.55);
    vec2 p = (uv - 0.5) * vec2(effAspect, 1.0);

    float chaos = clamp(uChaos, 0.0, 1.0);
    float grain = clamp(uGrain, 0.0, 1.0);
    int count = int(clamp(uColorCount + 0.5, 2.0, 6.0));

    vec2 seedOffA = (hash21(uSeed * 1.37 + 11.1) - 0.5) * 40.0;
    vec2 seedOffB = (hash21(uSeed * 2.71 + 29.7) - 0.5) * 40.0;

    // Slow organic drift when animated
    float t = uTime;
    vec2 drift1 = vec2(sin(t * 0.21 + 0.7), cos(t * 0.17 + 1.4)) * 0.18;
    vec2 drift2 = vec2(cos(t * 0.15 + 2.3), sin(t * 0.19 + 0.4)) * 0.16;

    // 2-stage domain warping scaled by chaos
    float warpScale = mix(1.05, 2.65, chaos);
    float warpAmt1 = mix(0.06, 0.56, chaos);
    float warpAmt2 = mix(0.02, 0.36, chaos * chaos);

    vec2 q = vec2(
        fbm(p * warpScale + seedOffA + drift1),
        fbm(p * warpScale + seedOffB + drift2)
    );

    vec2 r = vec2(
        fbm(p * (warpScale * 1.4) + q * (1.1 + chaos * 1.5) + seedOffB * 0.5 - drift2 * 0.7),
        fbm(p * (warpScale * 1.4) + q * (1.1 + chaos * 1.5) + seedOffA * 0.5 + drift1 * 0.7)
    );

    vec2 warped = p + q * warpAmt1 + r * warpAmt2;

    // Rich directional base canvas using first and last palette colors
    float baseAngle = hash11(uSeed * 0.73 + 3.1) * 6.28318530718;
    vec2 baseDir = vec2(cos(baseAngle), sin(baseAngle));
    float baseGrad = clamp(dot(warped, baseDir) * 0.85 + 0.5, 0.0, 1.0);
    vec3 col = mix(getColor(count - 1), getColor(0), smoothstep(0.05, 0.95, baseGrad));

    // Painter's layered organic blobs: each palette color claims a bold, luminous
    // region without getting muddied into grey by distant complementary colors.
    int totalLayers = count + 3;
    for (int i = 0; i < 9; i++) {
        if (i >= totalLayers) break;

        int cIdx = (i >= count) ? (i - count) : i;
        bool isAccent = (i >= count);

        float fi = float(i);
        vec2 rnd = hash21(uSeed * 17.13 + fi * 31.7 + 5.3);
        vec2 rnd2 = hash21(uSeed * 43.29 + fi * 19.3 + 17.9);

        // Spread anchors around the canvas + corners so every color shines distinctly
        float angle = baseAngle + (fi / float(totalLayers)) * 6.28318530718
                    + (rnd.x - 0.5) * mix(0.45, 1.85, chaos);
        float distFromCenter = mix(0.18, 0.58, rnd.y) * (isAccent ? 0.95 : 1.08);

        vec2 center = vec2(
            cos(angle) * distFromCenter * effAspect * 0.92,
            sin(angle) * distFromCenter * 0.92
        );

        // Smooth orbital motion when live animation is on
        float orbitPhase = rnd2.x * 6.28318530718;
        float orbitSpeed = 0.14 + rnd2.y * 0.14;
        center += vec2(
            cos(t * orbitSpeed + orbitPhase),
            sin(t * orbitSpeed * 0.81 + orbitPhase + 1.3)
        ) * vec2(0.12 * effAspect, 0.11);

        // Anisotropic organic swooshes / stretched ellipses
        float blobRot = rnd2.x * 6.28318530718 + t * (0.04 * (rnd2.y - 0.5));
        float cs = cos(blobRot);
        float sn = sin(blobRot);
        vec2 delta = warped - center;
        vec2 local = vec2(cs * delta.x - sn * delta.y, sn * delta.x + cs * delta.y);

        float stretch = mix(1.15, 2.25, rnd2.y * (0.45 + 0.55 * chaos));
        local.x /= stretch;
        local.y *= mix(1.0, 1.35, chaos * 0.5);

        float d = length(local);
        float radius = mix(0.36, 0.72, rnd.x) * (isAccent ? 0.76 : 1.0);

        // Soft-edged yet saturated paint stroke falloff (higher chaos = crisper organic folds)
        float feather = mix(0.85, 0.42, chaos * 0.65);
        float mask = 1.0 - smoothstep(radius * (1.0 - feather), radius * (1.0 + feather * 0.55), d);
        mask = pow(clamp(mask, 0.0, 1.0), mix(1.35, 1.05, chaos));

        float strength = isAccent ? mix(0.62, 0.88, chaos) : mix(0.84, 0.96, rnd.y);
        col = mix(col, getColor(cIdx), clamp(mask * strength, 0.0, 1.0));
    }

    // Gentle silky highlight/shadow modulation from the warp field
    float silk = (q.x * 0.55 + r.y * 0.45) * mix(0.03, 0.10, chaos);
    col = clamp(col * (1.0 + silk), 0.0, 1.0);

    // High-frequency analog film grain in physical pixel coordinates (anchored during animation)
    vec2 px = floor(uv * res);
    float n1 = hash21v(px + vec2(uSeed * 13.7, 1.0));
    float n2 = hash21v(px + vec2(71.3, uSeed * 29.1));
    float triNoise = (n1 + n2) - 1.0;

    float nR = hash21v(px + vec2(17.1, 3.7)) - 0.5;
    float nB = hash21v(px + vec2(5.9, 41.3)) - 0.5;
    vec3 grainVec = vec3(triNoise + nR * 0.12, triNoise, triNoise + nB * 0.12);

    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    float midWeight = 0.48 + 0.52 * (1.0 - abs(lum * 2.0 - 1.0));

    float grainAmp = pow(grain, 1.15) * 0.155 * midWeight;
    float dither = triNoise * (0.75 / 255.0);
    col = clamp(col + grainVec * grainAmp + dither, 0.0, 1.0);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
