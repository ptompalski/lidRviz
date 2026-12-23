#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>

#include <algorithm>
#include <cmath>
#include <limits>
#include <numeric>
#include <vector>

namespace {

struct Tri {
    int a, b, c;
    long double cx, cy, r2;
    bool alive;
};

struct Edge {
    int u, v;
};

inline bool compute_circumcircle(long double ax, long double ay,
                                 long double bx, long double by,
                                 long double cx, long double cy,
                                 long double& ox, long double& oy,
                                 long double& r2) {
    const long double d = 2.0L * (ax * (by - cy) + bx * (cy - ay) + cx * (ay - by));
    if (std::fabsl(d) < 1e-24L) {
        ox = 0.0L;
        oy = 0.0L;
        r2 = -1.0L;
        return false;
    }
    const long double a2 = ax * ax + ay * ay;
    const long double b2 = bx * bx + by * by;
    const long double c2 = cx * cx + cy * cy;
    ox = (a2 * (by - cy) + b2 * (cy - ay) + c2 * (ay - by)) / d;
    oy = (a2 * (cx - bx) + b2 * (ax - cx) + c2 * (bx - ax)) / d;
    const long double dx = ax - ox;
    const long double dy = ay - oy;
    r2 = dx * dx + dy * dy;
    return true;
}

inline long double orient2d(long double ax, long double ay,
                            long double bx, long double by,
                            long double cx, long double cy) {
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
}

void gaussian_blur_2d(const std::vector<double>& src, std::vector<double>& dst,
                      int nr, int nc, double sigma) {
    const int rad = std::max(1, static_cast<int>(std::ceil(3.0 * sigma)));
    std::vector<double> kern(2 * rad + 1);
    double ksum = 0.0;
    for (int i = -rad; i <= rad; ++i) {
        const double w = std::exp(-0.5 * (i / sigma) * (i / sigma));
        kern[i + rad] = w;
        ksum += w;
    }
    for (double& w : kern) w /= ksum;

    std::vector<double> tmp(static_cast<size_t>(nr) * nc, 0.0);
    // Horizontal pass (column-major: col * nr + row)
    for (int c = 0; c < nc; ++c) {
        for (int k = -rad; k <= rad; ++k) {
            const int cc = std::min(std::max(c + k, 0), nc - 1);
            const double w = kern[k + rad];
            const double* s_col = &src[static_cast<size_t>(cc) * nr];
            double* t_col = &tmp[static_cast<size_t>(c) * nr];
            for (int r = 0; r < nr; ++r) {
                t_col[r] += w * s_col[r];
            }
        }
    }
    // Vertical pass
    dst.assign(static_cast<size_t>(nr) * nc, 0.0);
    for (int c = 0; c < nc; ++c) {
        const double* t_col = &tmp[static_cast<size_t>(c) * nr];
        double* d_col = &dst[static_cast<size_t>(c) * nr];
        for (int r = 0; r < nr; ++r) {
            double acc = 0.0;
            for (int k = -rad; k <= rad; ++k) {
                const int rr = std::min(std::max(r + k, 0), nr - 1);
                acc += kern[k + rad] * t_col[rr];
            }
            d_col[r] = acc;
        }
    }
}

void masked_gaussian_blur(const double* src, std::vector<double>& dst,
                          int nr, int nc, double sigma) {
    const int rad = std::max(1, static_cast<int>(std::ceil(3.0 * sigma)));
    std::vector<double> kern(2 * rad + 1);
    for (int i = -rad; i <= rad; ++i) {
        kern[i + rad] = std::exp(-0.5 * (i / sigma) * (i / sigma));
    }

    const size_t total = static_cast<size_t>(nr) * nc;
    std::vector<double> tmp_val(total, 0.0);
    std::vector<double> tmp_wt(total, 0.0);

    for (int c = 0; c < nc; ++c) {
        for (int k = -rad; k <= rad; ++k) {
            const int cc = c + k;
            if (cc < 0 || cc >= nc) continue;
            const double w = kern[k + rad];
            const double* s_col = &src[static_cast<size_t>(cc) * nr];
            double* tv = &tmp_val[static_cast<size_t>(c) * nr];
            double* tw = &tmp_wt[static_cast<size_t>(c) * nr];
            for (int r = 0; r < nr; ++r) {
                const double v = s_col[r];
                if (R_FINITE(v)) {
                    tv[r] += w * v;
                    tw[r] += w;
                }
            }
        }
    }

    dst.assign(total, NA_REAL);
    for (int c = 0; c < nc; ++c) {
        const double* s_col = &src[static_cast<size_t>(c) * nr];
        const double* tv = &tmp_val[static_cast<size_t>(c) * nr];
        const double* tw = &tmp_wt[static_cast<size_t>(c) * nr];
        double* d_col = &dst[static_cast<size_t>(c) * nr];
        for (int r = 0; r < nr; ++r) {
            if (!R_FINITE(s_col[r])) continue;
            double v_acc = 0.0;
            double w_acc = 0.0;
            for (int k = -rad; k <= rad; ++k) {
                const int rr = r + k;
                if (rr < 0 || rr >= nr) continue;
                const double w = kern[k + rad];
                v_acc += w * tv[rr];
                w_acc += w * tw[rr];
            }
            d_col[r] = (w_acc > 0.0) ? (v_acc / w_acc) : s_col[r];
        }
    }
}

} // namespace

// Bowyer-Watson 2D Delaunay triangulation returning an ntri x 3 1-based integer matrix.
SEXP delaunay_triangulate(SEXP x_sexp, SEXP y_sexp) {
    const int n = Rf_length(x_sexp);
    if (n < 3 || Rf_length(y_sexp) != n) {
        return Rf_allocMatrix(INTSXP, 0, 3);
    }
    const double* x_in = REAL(x_sexp);
    const double* y_in = REAL(y_sexp);

    double xmin = x_in[0], xmax = x_in[0];
    double ymin = y_in[0], ymax = y_in[0];
    for (int i = 1; i < n; ++i) {
        if (x_in[i] < xmin) xmin = x_in[i];
        if (x_in[i] > xmax) xmax = x_in[i];
        if (y_in[i] < ymin) ymin = y_in[i];
        if (y_in[i] > ymax) ymax = y_in[i];
    }
    const double span = std::max(xmax - xmin, ymax - ymin);
    if (!(span > 0.0)) {
        return Rf_allocMatrix(INTSXP, 0, 3);
    }
    const double cx0 = 0.5 * (xmin + xmax);
    const double cy0 = 0.5 * (ymin + ymax);
    const double inv_span = 2.0 / span;

    std::vector<long double> px(n + 3), py(n + 3);
    for (int i = 0; i < n; ++i) {
        px[i] = static_cast<long double>((x_in[i] - cx0) * inv_span);
        py[i] = static_cast<long double>((y_in[i] - cy0) * inv_span);
    }
    // Generous CCW super-triangle enclosing [-1, 1]^2
    px[n]     = -25.0L; py[n]     = -25.0L;
    px[n + 1] =  25.0L; py[n + 1] = -25.0L;
    px[n + 2] =   0.0L; py[n + 2] =  35.0L;

    // Sort insertion order spatially by X then Y for better locality
    std::vector<int> order(n);
    std::iota(order.begin(), order.end(), 0);
    std::sort(order.begin(), order.end(), [&](int i, int j) {
        if (px[i] != px[j]) return px[i] < px[j];
        return py[i] < py[j];
    });

    std::vector<Tri> tris;
    tris.reserve(static_cast<size_t>(2 * n + 8));
    Tri super_tri{n, n + 1, n + 2, 0.0L, 0.0L, 0.0L, true};
    compute_circumcircle(px[n], py[n], px[n + 1], py[n + 1], px[n + 2], py[n + 2],
                         super_tri.cx, super_tri.cy, super_tri.r2);
    tris.push_back(super_tri);

    std::vector<int> bad;
    std::vector<Edge> edges;
    std::vector<int> free_slots;

    for (int step = 0; step < n; ++step) {
        if ((step & 1023) == 0) R_CheckUserInterrupt();
        const int p = order[step];
        const long double x = px[p];
        const long double y = py[p];

        bad.clear();
        const int nt = static_cast<int>(tris.size());
        for (int t = 0; t < nt; ++t) {
            const Tri& tr = tris[t];
            if (!tr.alive) continue;
            const long double dx = x - tr.cx;
            const long double dy = y - tr.cy;
            const long double d2 = dx * dx + dy * dy;
            const long double eps = 1e-12L * std::max(1.0L, tr.r2);
            if (d2 <= tr.r2 + eps) {
                bad.push_back(t);
            }
        }
        if (bad.empty()) continue;

        edges.clear();
        edges.reserve(bad.size() * 3);
        for (int t : bad) {
            const Tri& tr = tris[t];
            edges.push_back(Edge{tr.a, tr.b});
            edges.push_back(Edge{tr.b, tr.c});
            edges.push_back(Edge{tr.c, tr.a});
            tris[t].alive = false;
            free_slots.push_back(t);
        }

        const size_t ne = edges.size();
        for (size_t i = 0; i < ne; ++i) {
            const int u = edges[i].u;
            const int v = edges[i].v;
            bool shared = false;
            for (size_t j = 0; j < ne; ++j) {
                if (i == j) continue;
                if ((edges[j].u == v && edges[j].v == u) ||
                    (edges[j].u == u && edges[j].v == v)) {
                    shared = true;
                    break;
                }
            }
            if (shared) continue;

            int a = u, b = v, c = p;
            if (orient2d(px[a], py[a], px[b], py[b], px[c], py[c]) < 0.0L) {
                std::swap(a, b);
            }
            Tri nt_new{a, b, c, 0.0L, 0.0L, 0.0L, true};
            if (!compute_circumcircle(px[a], py[a], px[b], py[b], px[c], py[c],
                                      nt_new.cx, nt_new.cy, nt_new.r2)) {
                continue;
            }
            if (!free_slots.empty()) {
                const int slot = free_slots.back();
                free_slots.pop_back();
                tris[slot] = nt_new;
            } else {
                tris.push_back(nt_new);
            }
        }
    }

    std::vector<int> keep;
    keep.reserve(tris.size());
    for (int t = 0; t < static_cast<int>(tris.size()); ++t) {
        const Tri& tr = tris[t];
        if (!tr.alive) continue;
        if (tr.a >= n || tr.b >= n || tr.c >= n) continue;
        const long double area2 = orient2d(px[tr.a], py[tr.a],
                                           px[tr.b], py[tr.b],
                                           px[tr.c], py[tr.c]);
        if (std::fabsl(area2) <= 1e-15L) continue;
        keep.push_back(t);
    }

    const int n_out = static_cast<int>(keep.size());
    SEXP out = PROTECT(Rf_allocMatrix(INTSXP, n_out, 3));
    int* out_p = INTEGER(out);
    for (int i = 0; i < n_out; ++i) {
        const Tri& tr = tris[keep[i]];
        int a = tr.a, b = tr.b, c = tr.c;
        if (orient2d(px[a], py[a], px[b], py[b], px[c], py[c]) < 0.0L) {
            std::swap(b, c);
        }
        out_p[i]             = a + 1;
        out_p[i + n_out]     = b + 1;
        out_p[i + 2 * n_out] = c + 1;
    }
    UNPROTECT(1);
    return out;
}

// Rasterize TIN triangles onto an nr x nc height matrix (row 0 = ymax, col 0 = xmin).
SEXP rasterize_tin_heights(SEXP vx_sexp, SEXP vy_sexp, SEXP vz_sexp,
                           SEXP tri_sexp, SEXP xmin_sexp, SEXP xmax_sexp,
                           SEXP ymin_sexp, SEXP ymax_sexp,
                           SEXP nr_sexp, SEXP nc_sexp) {
    const double* vx = REAL(vx_sexp);
    const double* vy = REAL(vy_sexp);
    const double* vz = REAL(vz_sexp);
    const int* tri = INTEGER(tri_sexp);
    SEXP tdims = Rf_getAttrib(tri_sexp, R_DimSymbol);
    const int ntri = INTEGER(tdims)[0];

    const double xmin = Rf_asReal(xmin_sexp);
    const double xmax = Rf_asReal(xmax_sexp);
    const double ymin = Rf_asReal(ymin_sexp);
    const double ymax = Rf_asReal(ymax_sexp);
    const int nr = Rf_asInteger(nr_sexp);
    const int nc = Rf_asInteger(nc_sexp);

    SEXP out = PROTECT(Rf_allocMatrix(REALSXP, nr, nc));
    double* h = REAL(out);
    const size_t total = static_cast<size_t>(nr) * nc;
    std::fill_n(h, total, NA_REAL);

    const double dx = (nc > 1) ? (xmax - xmin) / (nc - 1) : 1.0;
    const double dy = (nr > 1) ? (ymax - ymin) / (nr - 1) : 1.0;
    const double inv_dx = (dx > 0.0) ? 1.0 / dx : 0.0;
    const double inv_dy = (dy > 0.0) ? 1.0 / dy : 0.0;

    for (int t = 0; t < ntri; ++t) {
        const int i1 = tri[t] - 1;
        const int i2 = tri[t + ntri] - 1;
        const int i3 = tri[t + 2 * ntri] - 1;

        const double x1 = vx[i1], y1 = vy[i1], z1 = vz[i1];
        const double x2 = vx[i2], y2 = vy[i2], z2 = vz[i2];
        const double x3 = vx[i3], y3 = vy[i3], z3 = vz[i3];

        const double det = (y2 - y3) * (x1 - x3) + (x3 - x2) * (y1 - y3);
        if (std::fabs(det) < 1e-18) continue;
        const double inv_det = 1.0 / det;

        const double txmin = std::min({x1, x2, x3});
        const double txmax = std::max({x1, x2, x3});
        const double tymin = std::min({y1, y2, y3});
        const double tymax = std::max({y1, y2, y3});

        const int c0 = std::max(0, static_cast<int>(std::floor((txmin - xmin) * inv_dx)));
        const int c1 = std::min(nc - 1, static_cast<int>(std::ceil((txmax - xmin) * inv_dx)));
        const int r0 = std::max(0, static_cast<int>(std::floor((ymax - tymax) * inv_dy)));
        const int r1 = std::min(nr - 1, static_cast<int>(std::ceil((ymax - tymin) * inv_dy)));

        const double eps = -1e-6;
        for (int c = c0; c <= c1; ++c) {
            const double px = xmin + c * dx;
            double* h_col = &h[static_cast<size_t>(c) * nr];
            for (int r = r0; r <= r1; ++r) {
                const double py = ymax - r * dy;
                const double w1 = ((y2 - y3) * (px - x3) + (x3 - x2) * (py - y3)) * inv_det;
                if (w1 < eps) continue;
                const double w2 = ((y3 - y1) * (px - x3) + (x1 - x3) * (py - y3)) * inv_det;
                if (w2 < eps) continue;
                const double w3 = 1.0 - w1 - w2;
                if (w3 < eps) continue;
                const double zval = w1 * z1 + w2 * z2 + w3 * z3;
                if (!R_FINITE(h_col[r]) || zval > h_col[r]) {
                    h_col[r] = zval;
                }
            }
        }
    }

    UNPROTECT(1);
    return out;
}

// Smooth hemispherical under-surface ambient occlusion shadow on a base plane.
// `height_mat`: nr x nc numeric matrix of height above the base plane (scaled by z_scale);
// NA cells indicate open sky (no surface overhead).
SEXP base_plane_shadow(SEXP height_sexp, SEXP dx_sexp, SEXP dy_sexp) {
    SEXP dims = Rf_getAttrib(height_sexp, R_DimSymbol);
    const int nr = INTEGER(dims)[0];
    const int nc = INTEGER(dims)[1];
    const double dx = Rf_asReal(dx_sexp);
    const double dy = Rf_asReal(dy_sexp);
    const double* h_raw = REAL(height_sexp);
    const size_t total = static_cast<size_t>(nr) * nc;

    // Gentle masked smoothing of the heightfield so isolated pits do not streak
    const double h_sigma = 1.6 * std::max(nr, nc) / 160.0;
    std::vector<double> h_sm;
    masked_gaussian_blur(h_raw, h_sm, nr, nc, std::max(0.8, h_sigma));

    const int n_az = 36;
    const double pi2 = 2.0 * M_PI;
    const int max_dim = std::max(nr, nc);
    const double max_s = max_dim * 1.15;

    std::vector<int> steps;
    steps.reserve(32);
    int prev_s = -1;
    for (int i = 0; i < 28; ++i) {
        const double frac = static_cast<double>(i) / 27.0;
        const int s = std::max(1, static_cast<int>(std::lround(std::exp(frac * std::log(std::max(2.0, max_s))))));
        if (s != prev_s) {
            steps.push_back(s);
            prev_s = s;
        }
    }

    std::vector<double> vis_sum(total, 0.0);
    std::vector<double> cos_az(n_az), sin_az(n_az), step_unit(n_az);
    for (int a = 0; a < n_az; ++a) {
        const double az = pi2 * a / n_az;
        cos_az[a] = std::cos(az);
        sin_az[a] = std::sin(az);
        step_unit[a] = std::sqrt((cos_az[a] * dx) * (cos_az[a] * dx) +
                                 (sin_az[a] * dy) * (sin_az[a] * dy));
    }

    const int n_steps = static_cast<int>(steps.size());
    for (int c = 0; c < nc; ++c) {
        if ((c & 15) == 0) R_CheckUserInterrupt();
        for (int r = 0; r < nr; ++r) {
            const size_t idx = static_cast<size_t>(c) * nr + r;
            const double h0 = h_sm[idx];
            const bool under_sheet = R_FINITE(h0);
            const double contact = under_sheet
                ? (0.25 + 0.75 * std::min(std::max(h0, 0.0) / 4.0, 1.0))
                : 1.0;

            double acc = 0.0;
            for (int a = 0; a < n_az; ++a) {
                const double dc = cos_az[a];
                const double dr = -sin_az[a];
                const double unit_m = step_unit[a];
                double min_tan = std::numeric_limits<double>::infinity();

                for (int si = 0; si < n_steps; ++si) {
                    const int s = steps[si];
                    const int rr = static_cast<int>(std::lround(r + s * dr));
                    const int cc = static_cast<int>(std::lround(c + s * dc));
                    if (rr < 0 || rr >= nr || cc < 0 || cc >= nc) break;
                    const double hs = h_sm[static_cast<size_t>(cc) * nr + rr];
                    if (R_FINITE(hs)) {
                        const double cand = std::max(hs, 0.0) / (s * unit_m);
                        if (cand < min_tan) min_tan = cand;
                    }
                }

                double escape = 1.0;
                if (std::isfinite(min_tan)) {
                    const double t2 = min_tan * min_tan;
                    const double frac = t2 / (1.0 + t2);
                    escape = under_sheet ? (frac * contact) : (0.65 + 0.35 * frac);
                } else if (under_sheet) {
                    escape = contact;
                }
                acc += escape;
            }
            vis_sum[idx] = acc / n_az;
        }
    }

    const double out_sigma = std::max(1.5, 4.2 * max_dim / 160.0);
    std::vector<double> ao_sm;
    gaussian_blur_2d(vis_sum, ao_sm, nr, nc, out_sigma);

    SEXP out = PROTECT(Rf_allocMatrix(REALSXP, nr, nc));
    double* out_p = REAL(out);
    for (size_t i = 0; i < total; ++i) {
        const double v = std::max(0.0, ao_sm[i]);
        const double s = 0.14 + 0.92 * std::pow(v, 0.78);
        out_p[i] = std::min(std::max(s, 0.12), 1.0);
    }
    UNPROTECT(1);
    return out;
}
