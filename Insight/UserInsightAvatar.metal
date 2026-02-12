#include <metal_stdlib>
using namespace metal;

struct Uniforms {
    float time;
    float2 resolution;
    float insightType; // 0 = Sleep, 1 = Hormones, 2 = Stress  (Hormones/Stress swapped)
    float strength;    // 0..1 (recommended 1)
};

struct VertexOut { float4 position [[position]]; };

// Fullscreen triangle
vertex VertexOut vertex_main(uint vid [[vertex_id]]) {
    float2 pos[6] = {
        {-1,-1},{ 1,-1},{-1, 1},
        {-1, 1},{ 1,-1},{ 1, 1}
    };
    VertexOut o; o.position = float4(pos[vid], 0, 1);
    return o;
}

// ---------------- Noise ----------------
float hash(float2 p){ return fract(sin(dot(p,float2(127.1,311.7))) * 43758.5453123); }

float noise(float2 p){
    float2 i = floor(p), f = fract(p);
    float a = hash(i), b = hash(i+float2(1,0)), c = hash(i+float2(0,1)), d = hash(i+float2(1,1));
    float2 u = f*f*(3.0-2.0*f);
    return mix(a,b,u.x) + (c-a)*u.y*(1.0-u.x) + (d-b)*u.x*u.y;
}

float fbm(float2 p){
    float f = 0.0;
    float a = 0.5;
    for(int i=0;i<4;i++){
        f += a * noise(p);
        p = p*2.02 + float2(11.3, 7.7);
        a *= 0.5;
    }
    return f;
}




// ---------------- Palette ----------------
float3 inkSleep(){    return float3(0.513, 0.584, 0.671); } // #8395AB
float3 inkStress(){   return float3(0.290, 0.157, 0.153); } // #4A2827
float3 inkHormones(){ return float3(0.816, 0.620, 0.624); } // #D09E9F
float3 inkSage(){ return float3(0.769, 0.808, 0.769); } // #C4CEC4
float3 glowLavender(){ return float3(0.659, 0.635, 0.961); } // #A8A2F5


// Swapped mapping: 0 Sleep, 1 Hormones, 2 Stress
float3 pickInk(float type){
    if (type < 0.5) return inkSleep();
    if (type < 1.5) return inkHormones();
    return inkSage();
}

// ---------------- Signatures (3 distinct looks) ----------------
float sleepCenterWave(float2 p, float t) {
    // A single, crisp sine curve centered at y=0
    float y = 0.081 * sin(p.x * 10.0 + t * 0.75);   // amplitude + speed
    float d = abs(p.y - y);

    // very thin line; tweak 0.010 -> thinner, 0.016 -> thicker
    float line = smoothstep(0.012, 0.0, d);

    // keep it mostly in the center band (optional, makes it feel intentional)
    float centerFade = smoothstep(0.30, 0.0, abs(p.y)); // fades out away from center
    return clamp(line * centerFade, 0.0, 1.0);
}

// Sleep: slow layered ribbons (calm, thick)
float sleepSignature(float2 p, float t){
    float flow = fbm(p*2.2 + float2(0.0, t*0.10));
    float bend = 0.18 * sin(p.y*3.0 + t*0.22) + 0.10 * sin(p.y*1.4 - t*0.15);
    float x = p.x + bend + (flow - 0.5)*0.20;

    float f1 = sin(x*7.0 + t*0.30);
    float f2 = sin(x*10.0 - t*0.22 + 1.6);

    float bands = 0.0;
    bands += smoothstep(0.075, 0.0, abs(p.y - f1*0.042));
    bands += smoothstep(0.075, 0.0, abs(p.y - f2*0.034));

    float breathe = 0.82 + 0.18 * sin(t*0.35);

    // crisp center wave (dominant, but still classy)
    float wave = sleepCenterWave(p, t);

    // combine: keep ribbons soft, wave crisp
    float outv = bands * 0.35 * breathe + wave * 0.85;

    return clamp(outv, 0.0, 1.0);

}

// Stress: vertical scanning lines + tense micro jitter (vertical motion)
float stressSignature(float2 p, float t){

    // subtle jitter to feel "tense" but still premium
    float jx = (noise(p*8.0 + t*0.85) - 0.5) * 0.10;
    float2 q = p;
    q.x += jx;

    // We want vertical lines: lines are functions of x (constant along y)
    // Add slight y-driven warping so they aren't perfect stripes
    float warp = 0.10 * sin(q.y * 3.0 + t * 0.55) + (fbm(q*2.5 + t*0.08) - 0.5) * 0.10;

    float x = q.x + warp;

    // Two line families at slightly different frequencies
    float l1 = sin(x * 18.0 + t * 1.10);
    float l2 = sin(x * 24.0 - t * 0.95 + 1.7);

    // Convert to thin crisp vertical lines centered around the sine curves
    float lines = 0.0;

    // The abs(q.y - ...) pattern is horizontal; for vertical we use abs(x - ...)
    // But since l1/l2 are already -1..1, we use them to shift "centers" slightly
    float c1 = l1 * 0.04;
    float c2 = l2 * 0.03;

    lines += smoothstep(0.030, 0.0, abs((q.x) - c1));
    lines += smoothstep(0.028, 0.0, abs((q.x) - c2));

    // Add a subtle "scan pulse" moving downward (vertical travel)
    float scan = smoothstep(0.25, 0.0, abs(fract((q.y + t*0.35) * 2.2) - 0.5));
    scan *= 0.30;

    // Combine and keep controlled
    float outv = lines * 0.85 + scan * 0.35;

    return clamp(outv, 0.0, 1.0);
}


// Hormones: concentric pulsing rings (cyclical, not perfectly circular)
float hormonesSignature(float2 p, float t){
    // Faster phase (you wanted faster rings)
    float phase = t * 0.85;

    // Slight center drift (a bit quicker too, but subtle)
    float2 c = float2(0.02*sin(t*0.28), 0.02*cos(t*0.24));

    // Organic "oval breathing": subtly morph space into an ellipse
    float oval = 1.0 + 0.08 * sin(phase * 0.55);
    float2 pp = p - c;
    pp.x *= oval;
    pp.y *= (2.0 - oval);

    float d = length(pp);

    // Traveling angular coordinate (used to make wobble move around ring)
    float ang = atan2(pp.y, pp.x);

    // A smooth wobble field that varies around the ring and evolves over time
    float wobField =
        (fbm(pp * 3.0 + float2(cos(ang), sin(ang)) * 1.2 + t * 0.10) - 0.5);

    // Make wobble strongest near the mid ring region
    float wobAmp = 0.018; // subtle organic edge variation

    // Ring radii (same sizes, animated)
    float r1 = 0.13 + 0.025*sin(phase);
    float r2 = 0.20 + 0.025*sin(phase + 1.7);
    float r3 = 0.28 + 0.025*sin(phase + 3.1);

    // Apply different wobble per ring (slightly different phase)
    float w1 = wobField * wobAmp * (0.7 + 0.3*sin(phase + 0.4));
    float w2 = wobField * wobAmp * (0.9 + 0.3*sin(phase + 1.2));
    float w3 = wobField * wobAmp * (0.8 + 0.3*sin(phase + 2.0));

    // Slightly varying thickness per ring (organic feel)
    float th1 = 0.022 + 0.003 * sin(phase + 0.2);
    float th2 = 0.020 + 0.003 * sin(phase + 1.1);
    float th3 = 0.018 + 0.003 * sin(phase + 2.2);

    float ring1 = smoothstep(th1, 0.0, abs((d + w1) - r1));
    float ring2 = smoothstep(th2, 0.0, abs((d + w2) - r2));
    float ring3 = smoothstep(th3, 0.0, abs((d + w3) - r3));

    // Cyclical strength
    float cyc = 0.75 + 0.25*sin(phase + 0.6);

    // Blend
    float outv = ring1*0.70 + ring2*0.65 + ring3*0.50;

    return clamp(outv * cyc, 0.0, 1.0);
}


// Swapped mapping: 0 Sleep, 1 Hormones, 2 Stress
float pickSignature(float2 p, float t, float type){
    if (type < 0.5) return sleepSignature(p, t);
    if (type < 1.5) return hormonesSignature(p, t);
    return stressSignature(p, t);
}

// ---------------- Non-circular morphing silhouette (window) ----------------





// ---------------- Fragment ----------------
fragment float4 fragment_main(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 frag = in.position.xy;      // pixels
    float2 uv01 = frag / u.resolution; // 0..1
    float2 uv = uv01 - 0.5;
    uv.x *= (u.resolution.x / u.resolution.y);
    
   


    float t = u.time;
    float type = u.insightType;
    float strength = clamp(u.strength, 0.0, 1.0);

    // Avatar boundary (bigger)
    float radius = 0.48;
    float dist = length(uv);
   
    float aa = max(1.0 / min(u.resolution.x, u.resolution.y), 0.0015);
    float feather = max(aa * 2.0, radius * 0.10);
    float mask = smoothstep(radius, radius - feather, dist);


    // Background: soft warm-to-neutral field
    float2 warp = float2(
        noise(uv * 2.0 + t * 0.07),
        noise(uv * 2.0 - t * 0.05)
    );
    warp = (warp - 0.5) * 0.08;

    float2 p = (uv + warp) * 0.6;


    float3 center = float3(0.92, 0.86, 0.84);   // warmer & brighter
    float3 edge   = float3(0.97, 0.97, 0.965);  // almost white, cleaner


    float glow = smoothstep(radius, 0.0, length(p - float2(0.05*sin(t*0.13), 0.04*cos(t*0.11))));
    float3 bg = mix(edge, center, glow);
    // --- Sleep gets a slightly bluer base (subtle, premium) ---
    if (type < 0.5) {
        float3 sleepBlue = inkSleep();               // #8395AB
        bg = mix(bg, sleepBlue, 0.14);               // increase to 0.22 if you want more blue
    }
    // --- Hormones gets a slightly pinker base (subtle, premium) ---
    if (type >= 0.5 && type < 1.5) {
        float3 hormonePink = inkHormones();   // #D09E9F
        bg = mix(bg, hormonePink, 0.13);      // try 0.18 if you want more pink
    }
    // --- Stress (3rd) gets a slightly sage base tint ---
    if (type >= 1.5) {
        bg = mix(bg, inkSage(), 0.16); // try 0.20 if you want more visible tint
    }

   

    // Signature overlay (bigger + more visible)
    float3 ink = pickInk(type);
    float sig = pickSignature(p, t, type);

    float sigAmt = 0.36 + 0.16 * strength;

    bg = mix(bg, ink, sig * sigAmt);

    // Fine grain
    float grain = (noise(uv * u.resolution * 1.5 + t * 0.10) - 0.5) * 0.010;
    bg = clamp(bg + grain, 0.0, 1.0);

    return float4(bg, mask);


}
