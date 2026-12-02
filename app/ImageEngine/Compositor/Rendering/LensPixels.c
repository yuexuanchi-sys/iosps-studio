#include "LensPixels.h"
#include <math.h>

static void sample(const uint8_t *source, size_t width, size_t height, size_t stride, double sx, double sy, double sums[4]) {
    double fx0 = floor(sx), fy0 = floor(sy);
    double fx = sx - fx0, fy = sy - fy0;
    long x0 = (long)fx0, y0 = (long)fy0;
    for (int j = 0; j < 2; ++j) {
        long row = y0 + j;
        if (row < 0 || row >= (long)height) continue;
        double wy = j ? fy : 1 - fy;
        if (wy == 0) continue;
        const uint8_t *line = source + (size_t)row * stride;
        for (int i = 0; i < 2; ++i) {
            long column = x0 + i;
            if (column < 0 || column >= (long)width) continue;
            double weight = wy * (i ? fx : 1 - fx);
            if (weight == 0) continue;
            const uint8_t *p = line + (size_t)column * 4;
            for (int c = 0; c < 4; ++c) sums[c] += weight * p[c];
        }
    }
}

void lens_correct(const uint8_t *source, uint8_t *destination, size_t width, size_t height, size_t stride,
                  double distortion, double red, double blue) {
    double cx = width * 0.5, cy = height * 0.5;
    double halfDiagonal2 = cx * cx + cy * cy;
    for (size_t y = 0; y < height; ++y) {
        double dy = y + 0.5 - cy;
        uint8_t *out = destination + y * stride;
        for (size_t x = 0; x < width; ++x) {
            double dx = x + 0.5 - cx;
            double scale = 1.0 - distortion * (dx * dx + dy * dy) / halfDiagonal2;
            // Source position in pixel-center coordinates.
            double sx = cx + dx * scale - 0.5, sy = cy + dy * scale - 0.5;
            double sums[4] = {0, 0, 0, 0};
            sample(source, width, height, stride, sx, sy, sums);
            // Keep the geometric coverage when moving a color channel across a transparent edge.
            if (sums[3] > 0 && (red != 0 || blue != 0)) {
                for (int channel = 0; channel <= 2; channel += 2) {
                    double shift = channel == 0 ? red : blue;
                    if (shift == 0) continue;
                    double shifted[4] = {0, 0, 0, 0};
                    sample(source, width, height, stride, sx + dx * shift, sy + dy * shift, shifted);
                    if (shifted[3] > 0) sums[channel] = shifted[channel] / shifted[3] * sums[3];
                }
            }
            for (int c = 0; c < 4; ++c) out[x * 4 + c] = (uint8_t)lround(sums[c]);
        }
    }
}

void lens_distort(const uint8_t *source, uint8_t *destination, size_t width, size_t height, size_t stride, double k) {
    lens_correct(source, destination, width, height, stride, k, 0, 0);
}
