// ============================================
// Color Tools - Conversion & Interpolation
// ============================================


// --------------------------------------------
// RGB to HSV
// --------------------------------------------
// Converts RGB (red, green, blue) to HSV (hue, saturation, value).
//
// Input:  vec3 RGB, each component 0-1
// Output: vec3 HSV
//   .x = Hue (0-1, wraps around: 0=red, 0.33=green, 0.67=blue, 1=red)
//   .y = Saturation (0=gray, 1=vivid)
//   .z = Value/Brightness (0=black, 1=full brightness)

vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));

    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10; // Prevents division by zero

    return vec3(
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
// Input:  vec3 HSV (see above for ranges)
// Output: vec3 RGB, each component 0-1

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}


// --------------------------------------------
// Shortest Path HSV Lerp
// --------------------------------------------
// Interpolates in HSV space, taking the shortest route around the hue wheel.
// Example: Red (0) to Cyan (0.5) goes through yellow/green (short way)
//          Red (0) to Blue (0.67) goes through magenta (short way)
//
// Input:  vec3 rgbA, vec3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
// Output: vec3 RGB (interpolated color)

vec3 hsvLerpShort(vec3 rgbA, vec3 rgbB, float alpha) {
    vec3 hsvA = rgb2hsv(rgbA);
    vec3 hsvB = rgb2hsv(rgbB);

    float hueA = hsvA.x;
    float hueB = hsvB.x;

    float hueDiff = hueB - hueA;
    hueA += step(0.5, hueDiff);
    hueB += step(hueDiff, -0.5);

    float h = fract(mix(hueA, hueB, alpha));
    float s = mix(hsvA.y, hsvB.y, alpha);
    float v = mix(hsvA.z, hsvB.z, alpha);

    return hsv2rgb(vec3(h, s, v));
}


// --------------------------------------------
// Directional HSV Lerp
// --------------------------------------------
// Interpolates in HSV space, traveling around the hue wheel in a specified direction.
//   clockwise = 1.0: decreasing hue (Red -> Magenta -> Blue -> Cyan -> Green)
//   clockwise = 0.0: counter-clockwise, increasing hue (Red -> Yellow -> Green)
//
// Input:  vec3 rgbA, vec3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
//         float clockwise (direction bit: 1.0 = clockwise, 0.0 = counter-clockwise)
// Output: vec3 RGB (interpolated color)

vec3 hsvLerp(vec3 rgbA, vec3 rgbB, float alpha, float clockwise) {
    vec3 hsvA = rgb2hsv(rgbA);
    vec3 hsvB = rgb2hsv(rgbB);

    float hueA = hsvA.x;
    float hueB = hsvB.x;

    float aLessB = step(hueA, hueB);
    hueA += clockwise * aLessB;
    hueB += (1.0 - clockwise) * (1.0 - aLessB);

    float h = fract(mix(hueA, hueB, alpha));
    float s = mix(hsvA.y, hsvB.y, alpha);
    float v = mix(hsvA.z, hsvB.z, alpha);

    return hsv2rgb(vec3(h, s, v));
}


// --------------------------------------------
// HSV Spiral Lerp with Revolutions (returns HSV)
// --------------------------------------------
// Interpolates in HSV space with optional extra revolutions around the hue wheel.
//   clockwise = 1.0: decreasing hue (Red -> Magenta -> Blue -> Cyan -> Green)
//   clockwise = 0.0: counter-clockwise, increasing hue (Red -> Yellow -> Green)
//   revolutions = number of extra full rotations around the hue wheel
//
// Input:  vec3 rgbA, vec3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
//         float clockwise (direction bit: 1.0 = clockwise, 0.0 = counter-clockwise)
//         float revolutions (extra full rotations, 0 = direct path)
// Output: vec3 HSV (interpolated color in HSV space)

const float TAU = 6.283185307179586;

vec3 hsvLerpSpiralHSV(vec3 rgbA, vec3 rgbB, float alpha, float clockwise, float revolutions) {
    vec3 hsvA = rgb2hsv(rgbA);
    vec3 hsvB = rgb2hsv(rgbB);

    // Direction: CCW = +1, CW = -1
    float dir = mix(1.0, -1.0, clockwise);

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
    float h = fract(theta / TAU);
    float s = mix(hsvA.y, hsvB.y, alpha);
    float v = mix(hsvA.z, hsvB.z, alpha);

    return vec3(h, clamp(s, 0.0, 1.0), v);
}


// --------------------------------------------
// HSV Spiral Lerp with Revolutions (returns RGB)
// --------------------------------------------
// Same as hsvLerpSpiralHSV but returns RGB directly.
//
// Input:  vec3 rgbA, vec3 rgbB (RGB colors, 0-1 range)
//         float alpha (interpolation factor, 0-1)
//         float clockwise (direction bit: 1.0 = clockwise, 0.0 = counter-clockwise)
//         float revolutions (extra full rotations, 0 = direct path)
// Output: vec3 RGB (interpolated color)

vec3 hsvLerpSpiral(vec3 rgbA, vec3 rgbB, float alpha, float clockwise, float revolutions) {
    return hsv2rgb(hsvLerpSpiralHSV(rgbA, rgbB, alpha, clockwise, revolutions));
}
