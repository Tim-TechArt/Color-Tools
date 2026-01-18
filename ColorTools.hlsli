// ============================================
// Color Tools - Conversion & Interpolation
// ============================================


// --------------------------------------------
// RGB to HSV
// --------------------------------------------
// Converts RGB (red, green, blue) to HSV (hue, saturation, value).
//
// Input:  float3 RGB, each component 0-1
// Output: float3 HSV
//   .x = Hue (0-1, wraps around: 0=red, 0.33=green, 0.67=blue, 1=red)
//   .y = Saturation (0=gray, 1=vivid)
//   .z = Value/Brightness (0=black, 1=full brightness)

float3 rgb2hsv(float3 c) {
    float4 K = float4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    float4 p = lerp(float4(c.bg, K.wz), float4(c.gb, K.xy), step(c.b, c.g));
    float4 q = lerp(float4(p.xyw, c.r), float4(c.r, p.yzx), step(p.x, c.r));

    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10; // Prevents division by zero

    return float3(
        abs(q.z + (q.w - q.y) / (6.0 * d + e)), // Hue
        d / (q.x + e),                           // Saturation
        q.x                                      // Value
    );
}


// --------------------------------------------
// HSV to RGB
// --------------------------------------------
// Converts HSV back to RGB.
//
// Input:  float3 HSV (see above for ranges)
// Output: float3 RGB, each component 0-1

float3 hsv2rgb(float3 c) {
    float4 K = float4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    float3 p = abs(frac(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * lerp(K.xxx, saturate(p - K.xxx), c.y);
}


// --------------------------------------------
// Shortest Path HSV Lerp
// --------------------------------------------
// Interpolates in HSV space, taking the shortest route around the hue wheel.
// Example: Red (0) to Cyan (0.5) goes through yellow/green (short way)
//          Red (0) to Blue (0.67) goes through magenta (short way)
//
// Input:  float3 rgbA, float3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
// Output: float3 RGB (interpolated color)

float3 hsvLerpShort(float3 rgbA, float3 rgbB, float alpha) {
    float3 hsvA = rgb2hsv(rgbA);
    float3 hsvB = rgb2hsv(rgbB);

    float hueA = hsvA.x;
    float hueB = hsvB.x;

    float hueDiff = hueB - hueA;
    hueA += step(0.5, hueDiff);
    hueB += step(hueDiff, -0.5);

    float h = frac(lerp(hueA, hueB, alpha));
    float s = lerp(hsvA.y, hsvB.y, alpha);
    float v = lerp(hsvA.z, hsvB.z, alpha);

    return hsv2rgb(float3(h, s, v));
}


// --------------------------------------------
// Directional HSV Lerp
// --------------------------------------------
// Interpolates in HSV space, traveling around the hue wheel in a specified direction.
//   clockwise = 1.0: decreasing hue (Red -> Magenta -> Blue -> Cyan -> Green)
//   clockwise = 0.0: counter-clockwise, increasing hue (Red -> Yellow -> Green)
//
// Input:  float3 rgbA, float3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
//         float clockwise (direction bit: 1.0 = clockwise, 0.0 = counter-clockwise)
// Output: float3 RGB (interpolated color)

float3 hsvLerp(float3 rgbA, float3 rgbB, float alpha, float clockwise) {
    float3 hsvA = rgb2hsv(rgbA);
    float3 hsvB = rgb2hsv(rgbB);

    float hueA = hsvA.x;
    float hueB = hsvB.x;

    float aLessB = step(hueA, hueB);
    hueA += clockwise * aLessB;
    hueB += (1.0 - clockwise) * (1.0 - aLessB);

    float h = frac(lerp(hueA, hueB, alpha));
    float s = lerp(hsvA.y, hsvB.y, alpha);
    float v = lerp(hsvA.z, hsvB.z, alpha);

    return hsv2rgb(float3(h, s, v));
}


// --------------------------------------------
// HSV Lerp with Revolutions (returns HSV)
// --------------------------------------------
// Interpolates in HSV space with optional extra revolutions around the hue wheel.
//   clockwise = 1.0: decreasing hue (Red -> Magenta -> Blue -> Cyan -> Green)
//   clockwise = 0.0: counter-clockwise, increasing hue (Red -> Yellow -> Green)
//   revolutions = number of extra full rotations around the hue wheel
//
// Input:  float3 rgbA, float3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
//         float clockwise (direction bit: 1.0 = clockwise, 0.0 = counter-clockwise)
//         float revolutions (extra full rotations, 0 = direct path)
// Output: float3 HSV (interpolated color in HSV space)

static const float TAU = 6.283185307179586;

float3 hsvLerpSpiralHSV(float3 rgbA, float3 rgbB, float alpha, float clockwise, float revolutions) {
    float3 hsvA = rgb2hsv(rgbA);
    float3 hsvB = rgb2hsv(rgbB);

    // Direction: CCW = +1, CW = -1
    float dir = lerp(1.0, -1.0, clockwise);

    // Hue as continuous angle
    float thetaA = hsvA.x * TAU;
    float thetaB = hsvB.x * TAU;

    // Raw angular delta
    float dTheta = thetaB - thetaA;

    // Directional wrapping
    float wrapCCW = step(0.0, dir) * step(dTheta, 0.0);
    float wrapCW  = step(dir, 0.0) * step(0.0, dTheta);
    dTheta += TAU * (wrapCCW - wrapCW);

    // Extra revolutions
    dTheta += dir * revolutions * TAU;

    // Current angle
    float theta = thetaA + dTheta * alpha;

    // Final HSV
    float h = frac(theta / TAU);
    float s = lerp(hsvA.y, hsvB.y, alpha);
    float v = lerp(hsvA.z, hsvB.z, alpha);

    return float3(h, saturate(s), v);
}


// --------------------------------------------
// HSV Lerp with Revolutions (returns RGB)
// --------------------------------------------
// Same as hsvLerpSpiralHSV but returns RGB directly.
//
// Input:  float3 rgbA, float3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
//         float clockwise (direction bit: 1.0 = clockwise, 0.0 = counter-clockwise)
//         float revolutions (extra full rotations, 0 = direct path)
// Output: float3 RGB (interpolated color)

float3 hsvLerpSpiral(float3 rgbA, float3 rgbB, float alpha, float clockwise, float revolutions) {
    return hsv2rgb(hsvLerpSpiralHSV(rgbA, rgbB, alpha, clockwise, revolutions));
}
