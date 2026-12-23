#define R_NO_REMAP
#include <R.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Visibility.h>
#include <Rinternals.h>

#include <algorithm>
#include <climits>

SEXP composite_layers(SEXP r_list, SEXP g_list, SEXP b_list, SEXP a_list, SEXP posz_list);
SEXP delaunay_triangulate(SEXP x_sexp, SEXP y_sexp);
SEXP rasterize_tin_heights(SEXP vx_sexp, SEXP vy_sexp, SEXP vz_sexp,
                           SEXP tri_sexp, SEXP xmin_sexp, SEXP xmax_sexp,
                           SEXP ymin_sexp, SEXP ymax_sexp,
                           SEXP nr_sexp, SEXP nc_sexp);
SEXP base_plane_shadow(SEXP height_sexp, SEXP dx_sexp, SEXP dy_sexp);

namespace {

class Coordinate {
public:
    explicit Coordinate(SEXP x) : data(x), real(TYPEOF(x) == REALSXP),
        values(DATAPTR_OR_NULL(x)) {}

    double operator[](R_xlen_t i) const {
        if (real) return values ? static_cast<const double*>(values)[i] : REAL_ELT(data, i);
        return values ? static_cast<const int*>(values)[i] : INTEGER_ELT(data, i);
    }

private:
    SEXP data;
    bool real;
    const void* values;
};

SEXP view_bin_rows(SEXP x, SEXP y, SEXP z, SEXP origin, SEXP view, SEXP side,
                   SEXP distance, SEXP perspective, SEXP bins, SEXP candidates,
                   SEXP z_scale) {
    if (XLENGTH(x) > INT_MAX) Rf_error("View thinning supports at most %d points.", INT_MAX);
    const int* indices = Rf_isNull(candidates) ? nullptr : INTEGER(candidates);
    const R_xlen_t count = indices ? XLENGTH(candidates) : XLENGTH(x);

    const Coordinate xs(x), ys(y), zs(z);
    const double* center = REAL(origin);
    const double* basis = REAL(view);
    const int width = Rf_asInteger(bins);
    const int cells = width * width;
    const double eye = Rf_asReal(distance);
    const bool project_perspective = Rf_asLogical(perspective);
    const double zscale = Rf_asReal(z_scale);
    const double scale = (project_perspective ? eye : 1.0) / Rf_asReal(side);
    auto* rows = reinterpret_cast<int*>(R_alloc(cells, sizeof(int)));
    auto* depths = reinterpret_cast<double*>(R_alloc(cells, sizeof(double)));
    std::fill_n(rows, cells, 0);

    int occupied = 0;
    for (R_xlen_t j = 0; j < count; ++j) {
        if ((j & ((1 << 20) - 1)) == 0) R_CheckUserInterrupt();
        const R_xlen_t i = indices ? indices[j] - 1 : j;
        const double east = xs[i] - center[0];
        const double up = (zs[i] - center[2]) * zscale;
        const double south = center[1] - ys[i];
        const double depth = eye - (basis[2] * east + basis[5] * up + basis[8] * south);
        const double zoom = project_perspective ? scale / depth : scale;
        const double u = (basis[0] * east + basis[3] * up + basis[6] * south) * zoom + 0.5;
        const double v = (basis[1] * east + basis[4] * up + basis[7] * south) * zoom + 0.5;
        if (!(depth > 0.0 && R_FINITE(depth) && u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0)) {
            Rf_error("A point could not be projected inside the fitted view.");
        }
        const int col = std::min(static_cast<int>(u * width), width - 1);
        const int row = std::min(static_cast<int>(v * width), width - 1);
        const int cell = row * width + col;
        if (!rows[cell] || depth < depths[cell]) {
            if (!rows[cell]) ++occupied;
            rows[cell] = static_cast<int>(i + 1);
            depths[cell] = depth;
        }
    }

    SEXP result = PROTECT(Rf_allocVector(INTSXP, occupied));
    int* chosen = INTEGER(result);
    for (int i = 0; i < cells; ++i) {
        if (rows[i]) *chosen++ = rows[i];
    }
    UNPROTECT(1);
    return result;
}

const R_CallMethodDef call_entries[] = {
    {"C_view_bin_rows", reinterpret_cast<DL_FUNC>(&view_bin_rows), 11},
    {"C_composite_layers", reinterpret_cast<DL_FUNC>(&composite_layers), 5},
    {"C_delaunay_triangulate", reinterpret_cast<DL_FUNC>(&delaunay_triangulate), 2},
    {"C_rasterize_tin_heights", reinterpret_cast<DL_FUNC>(&rasterize_tin_heights), 10},
    {"C_base_plane_shadow", reinterpret_cast<DL_FUNC>(&base_plane_shadow), 3},
    {nullptr, nullptr, 0}
};

}

extern "C" attribute_visible void R_init_lidRviz(DllInfo* dll) {
    R_registerRoutines(dll, nullptr, call_entries, nullptr, nullptr);
    R_useDynamicSymbols(dll, FALSE);
    R_forceSymbols(dll, TRUE);
}
