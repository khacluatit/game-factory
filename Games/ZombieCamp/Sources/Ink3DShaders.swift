/// Bút chì 3D: tô gạch chéo, viền đậm, bóng gạch, lửa. Biên dịch lúc chạy nên không cần bộ công cụ Metal của Xcode.
enum Ink3DShaders {
    static let source = """
#include <metal_stdlib>
using namespace metal;

struct Vtx { packed_float3 p; packed_float3 n; packed_float3 r; uchar4 c; uchar4 k; };
struct Uni { float4x4 vp; float4 cam; float4 fire; float4 shake; float4 misc; };
// cam.w = đêm, fire.w = sức lửa, misc = (giờ, tỉ lệ ngang, tỉ lệ dọc, bề rộng viền)
struct Ins { float4x4 j[10]; float4 fx; float4 mood; };
// fx = (gió, loé trắng, bóng, tối bớt), mood = màu ám và độ ám

struct VO { float4 pos [[position]]; float3 c; float3 n; float3 w; float3 l; float3 ln; float kind; float4 mood [[flat]]; float4 fx [[flat]]; };

static float3 unsrgb(float3 c) { return pow(max(c, 0.0f), float3(2.2f)); }

static float4 project(constant Uni& u, float3 w) {
    float4 q = u.vp * float4(w, 1.0f);
    q.xy = q.xy * u.shake.xy + u.shake.zw * q.w;
    return q;
}

static float3 sway(float3 p, float k, float gust, float t) {
    if (k > 2.5f && k < 3.5f) {
        float d = max(0.0f, 0.5f - p.y);
        p.z -= d * d * (gust * 0.55f + 0.05f * sin(t * 5.0f + p.y * 5.0f + p.x * 4.0f)) + d * gust * 0.1f * (1.0f + sin(t * 13.0f + p.y * 6.0f));
        p.x += d * d * 0.05f * sin(t * 3.0f + p.y * 4.0f);
    }
    return p;
}

static float3 lit(constant Uni& u, float3 base, float3 n, float3 p, float h) {
    float k = h - 0.5f, night = u.cam.w;
    float sun = smoothstep(-0.08f, 0.1f, dot(n, normalize(float3(-0.45f, 0.8f, 0.5f))) - 0.12f + k * 0.55f);
    float3 day = base * mix(float3(0.74f, 0.75f, 0.82f), float3(1.12f, 1.10f, 1.04f), sun);
    float3 to = u.fire.xyz - p;
    float d = max(length(to), 0.01f), a = pow(max(0.0f, 1.0f - d / 14.0f), 1.6f) * u.fire.w;
    float f = smoothstep(-0.05f, 0.18f, dot(n, to / d) + k * 0.6f);
    float3 dark = base * float3(0.27f, 0.33f, 0.56f) * (0.85f + 0.35f * smoothstep(0.0f, 0.2f, n.y + k * 0.5f));
    dark += base * float3(1.35f, 0.86f, 0.46f) * a * (f * 0.95f + 0.12f);
    return mix(day, dark, night);
}

vertex VO paintV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Vtx* v [[buffer(0)]], const device Ins* s [[buffer(1)]], constant Uni& u [[buffer(2)]]) {
    const device Vtx& q = v[vid];
    const device Ins& i = s[iid];
    float4x4 m = i.j[q.k.z];
    float3 p = sway(float3(q.p), float(q.k.y), i.fx.x, u.misc.x);
    float3 nn = float3(q.n);
    float4 w = m * float4(p, 1.0f);
    VO o;
    o.pos = project(u, w.xyz);
    o.c = unsrgb(float3(q.c.rgb) / 255.0f);
    o.n = (m * float4(nn, 0.0f)).xyz;
    o.w = w.xyz;
    o.l = float3(q.p);
    o.ln = nn;
    o.kind = float(q.k.y);
    o.mood = i.mood;
    o.fx = i.fx;
    return o;
}

fragment float4 paintF(VO in [[stage_in]], bool front [[front_facing]], constant Uni& u [[buffer(2)]], texture2d<float> hatch [[texture(0)]], sampler sm [[sampler(0)]]) {
    float3 b = pow(abs(normalize(in.ln)) + 0.001f, float3(6.0f));
    b /= (b.x + b.y + b.z);
    float3 q = in.l * 0.7f;
    float h = hatch.sample(sm, q.zy).r * b.x + hatch.sample(sm, q.xz).r * b.y + hatch.sample(sm, q.xy).r * b.z;
    float3 c = in.c;
    float k = in.kind, night = u.cam.w;
    if (k > 0.5f && k < 1.5f) {
        float a = floor(atan2(in.l.x, in.l.z) * 5.5f), e = floor(in.l.y * 13.0f);
        float m = (a - 2.0f * floor(a / 2.0f)) + (e - 2.0f * floor(e / 2.0f));
        c = m < 0.5f ? float3(0.93f) : m < 1.5f ? float3(0.5f) : float3(0.13f);
    }
    if (k > 3.5f && k < 4.5f) { c = fract((in.l.z + in.l.x * 0.6f) * 2.6f) < 0.5f ? float3(0.62f, 0.045f, 0.03f) : float3(0.86f, 0.82f, 0.72f); }
    c = c * (1.0f + (h - 0.5f) * 0.55f) + max(0.0f, h - 0.62f) * 0.32f;
    float3 n = normalize(in.n);
    if (!front) { n = -n; }
    float3 o = lit(u, c, n, in.w, h);
    if (k > 1.5f && k < 2.5f) { o = c * mix(1.0f, 0.95f, night); }
    if (k > 2.5f && k < 3.5f) { o = mix(o, in.c * 1.25f, smoothstep(0.10f, 0.30f, in.c.g) * (0.35f + 0.65f * night) * (0.85f + 0.15f * sin(u.misc.x * 7.0f + in.l.x * 9.0f))); }
    if (k > 4.5f) {
        float3 vv = normalize(u.cam.xyz - in.w);
        float3 ll = normalize(mix(float3(-0.45f, 0.8f, 0.5f), normalize(u.fire.xyz - in.w), night));
        float s = pow(max(0.0f, dot(n, normalize(vv + ll))), 14.0f);
        o = mix(o, float3(1.0f, 0.93f, 0.62f), smoothstep(0.42f, 0.55f, s + (h - 0.5f) * 0.5f) * 0.9f);
        o *= mix(0.72f, 1.0f, smoothstep(-0.35f, 0.15f, n.y + (h - 0.5f) * 0.4f));
    }
    o *= 1.0f - in.fx.w;
    o = mix(o, in.mood.rgb, in.mood.a);
    o = mix(o, float3(1.0f), in.fx.y);
    return float4(o, 1.0f);
}

struct IO { float4 pos [[position]]; float3 w; };
vertex IO inkV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Vtx* v [[buffer(0)]], const device Ins* s [[buffer(1)]], constant Uni& u [[buffer(2)]]) {
    const device Vtx& q = v[vid];
    const device Ins& i = s[iid];
    IO o;
    float line = float(q.k.x) / 200.0f;
    if (line < 0.01f) { o.pos = float4(2.0f, 2.0f, 2.0f, 1.0f); o.w = float3(0.0f); return o; }
    float4x4 m = i.j[q.k.z];
    float3 p = float3(q.p);
    float wide = line * u.misc.w * (1.0f + 0.25f * sin(p.x * 23.0f + p.y * 31.0f + p.z * 19.0f));
    float3 w = (m * float4(sway(p, float(q.k.y), i.fx.x, u.misc.x), 1.0f)).xyz;
    float3 r = (m * float4(float3(q.r), 0.0f)).xyz;
    w += r / max(length(r), 0.0001f) * wide;
    o.pos = project(u, w);
    o.w = w;
    return o;
}
fragment float4 inkF(IO in [[stage_in]], constant Uni& u [[buffer(2)]]) {
    float a = pow(max(0.0f, 1.0f - length(u.fire.xyz - in.w) / 9.0f), 2.0f) * u.fire.w * u.cam.w;
    float3 c = mix(float3(0.018f, 0.02f, 0.026f), float3(0.004f, 0.006f, 0.014f), u.cam.w) + float3(0.05f, 0.022f, 0.008f) * a;
    return float4(c, 1.0f);
}

struct SO { float4 pos [[position]]; float3 w; float dim; };
/// Bóng là chính khối đó ép xuống đất: ban ngày xiên theo nắng, ban đêm tỏa ra từ lửa.
vertex SO shadeV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Vtx* v [[buffer(0)]], const device Ins* s [[buffer(1)]], constant Uni& u [[buffer(2)]]) {
    const device Vtx& q = v[vid];
    const device Ins& i = s[iid];
    float3 w = (i.j[q.k.z] * float4(sway(float3(q.p), float(q.k.y), i.fx.x, u.misc.x), 1.0f)).xyz;
    float y = max(w.y, 0.0f);
    float2 d = w.xz - u.fire.xz;
    float2 off = u.cam.w > 0.5f ? d / max(length(d), 0.01f) * 0.95f : float2(0.45f, -0.5f);
    SO o;
    o.w = float3(w.x + off.x * y, 0.02f, w.z + off.y * y);
    o.pos = project(u, o.w);
    o.dim = i.fx.z;
    return o;
}
fragment float4 shadeF(SO in [[stage_in]], constant Uni& u [[buffer(2)]], texture2d<float> hatch [[texture(0)]], sampler sm [[sampler(0)]]) {
    float h = hatch.sample(sm, in.w.xz * 0.45f).r;
    float a = 0.62f * (1.0f - 0.75f * smoothstep(0.5f, 0.95f, h)) * in.dim;
    if (u.cam.w > 0.5f) { a *= min(1.0f, u.fire.w) * max(0.0f, 1.0f - length(in.w - u.fire.xyz) / 12.0f); }
    if (a < 0.01f) { discard_fragment(); }
    return float4(0.012f, 0.012f, 0.02f, a);
}

struct FO { float4 pos [[position]]; float3 n; float3 view; float3 l; };
vertex FO flameV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Vtx* v [[buffer(0)]], const device Ins* s [[buffer(1)]], constant Uni& u [[buffer(2)]]) {
    const device Vtx& q = v[vid];
    const device Ins& i = s[iid];
    float t = u.misc.x, seed = float(q.c.r) / 255.0f * 9.0f;
    float3 p = float3(q.p);
    float k = max(0.0f, p.y);
    p.x += sin(t * 6.0f + k * 3.4f + seed) * 0.05f * k * k;
    p.z += cos(t * 5.0f + k * 3.0f + seed * 2.0f) * 0.035f * k * k;
    p.y *= 1.0f + 0.09f * sin(t * 8.0f + seed);
    float4 w = i.j[0] * float4(p, 1.0f);
    FO o;
    o.pos = project(u, w.xyz);
    o.n = (i.j[0] * float4(float3(q.n), 0.0f)).xyz;
    o.view = u.cam.xyz - w.xyz;
    o.l = p;
    return o;
}
fragment float4 flameF(FO in [[stage_in]], texture2d<float> hatch [[texture(0)]], sampler sm [[sampler(0)]]) {
    float f = abs(dot(normalize(in.n), normalize(in.view)));
    float h = hatch.sample(sm, in.l.xy * 0.8f + in.l.zy * 0.3f).r;
    float e = f + (h - 0.5f) * 0.16f - in.l.y * 0.16f;
    float3 c = e > 0.74f ? float3(1.0f, 0.80f, 0.06f) : e > 0.36f ? float3(1.0f, 0.36f, 0.02f) : float3(0.86f, 0.09f, 0.008f);
    return float4(c * (1.0f + (h - 0.5f) * 0.35f), 1.0f);
}

struct QIn { packed_float3 p; packed_float2 uv; };
struct QO { float4 pos [[position]]; float4 flat0; float3 w; float2 uv; };
vertex QO quadV(uint vid [[vertex_id]], const device QIn* v [[buffer(0)]], constant Uni& u [[buffer(2)]]) {
    QO o;
    float3 w = float3(v[vid].p);
    o.pos = project(u, w);
    o.flat0 = u.vp * float4(w, 1.0f);
    o.w = w;
    o.uv = float2(v[vid].uv);
    return o;
}
static float3 ground(constant Uni& u, float3 c, float3 w, float h) {
    float a = pow(max(0.0f, 1.0f - length(w - u.fire.xyz) / 13.0f), 1.9f) * u.fire.w * (0.85f + 0.3f * step(0.5f, h));
    float3 n = c * float3(0.13f, 0.17f, 0.34f) + c * float3(1.35f, 0.82f, 0.40f) * a;
    return mix(c, n, u.cam.w);
}
/// Mặt đất: tranh nền cũ, đặt đúng chỗ như bản 2D.
fragment float4 groundF(QO in [[stage_in]], constant Uni& u [[buffer(2)]], constant float4& tint [[buffer(3)]], texture2d<float> t [[texture(0)]], texture2d<float> hatch [[texture(1)]], sampler sm [[sampler(0)]], sampler edge [[sampler(1)]]) {
    float2 n = in.flat0.xy / in.flat0.w;
    float2 uv = float2(n.x * 0.5f + 0.5f, 0.5f - n.y * 0.5f);
    float3 c = t.sample(edge, uv).rgb;
    return float4(ground(u, c * tint.rgb, in.w, hatch.sample(sm, in.w.xz * 0.35f).r), 1.0f);
}
/// Tranh đặt nằm trên đất hoặc dựng đứng. tint.a là độ đục.
fragment float4 pictureF(QO in [[stage_in]], constant Uni& u [[buffer(2)]], constant float4& tint [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler edge [[sampler(1)]]) {
    float4 c = t.sample(edge, in.uv);
    if (c.a < 0.35f) { discard_fragment(); }
    return float4(ground(u, c.rgb / max(c.a, 0.01f) * tint.rgb, in.w, 0.4f), tint.a);
}
fragment float4 glowF(QO in [[stage_in]], constant float4& tint [[buffer(3)]]) {
    float r = length(in.uv - 0.5f) * 2.0f, a = max(0.0f, 1.0f - r);
    return float4(tint.rgb * a * a * tint.a, 1.0f);
}
fragment float4 blobF(QO in [[stage_in]], constant float4& tint [[buffer(3)]]) {
    float r = length(in.uv - 0.5f) * 2.0f;
    return float4(tint.rgb, tint.a * (1.0f - smoothstep(0.75f, 1.0f, r)));
}
"""
}
