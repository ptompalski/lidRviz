#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>

#include <algorithm>
#include <vector>

namespace {

struct LayerHit {
    double posz;
    int order;
    double r;
    double g;
    double b;
    double a;
};

} // namespace

SEXP composite_layers(SEXP r_list, SEXP g_list, SEXP b_list, SEXP a_list, SEXP posz_list) {
    const int k = Rf_length(r_list);
    if (k < 1) Rf_error("Expected at least one layer to composite.");

    SEXP first = VECTOR_ELT(r_list, 0);
    SEXP dims = Rf_getAttrib(first, R_DimSymbol);
    if (Rf_isNull(dims) || Rf_length(dims) != 2) {
        Rf_error("Layer buffers must be 2D matrices.");
    }
    const int nr = INTEGER(dims)[0];
    const int nc = INTEGER(dims)[1];
    const R_xlen_t total = static_cast<R_xlen_t>(nr) * static_cast<R_xlen_t>(nc);

    std::vector<const double*> rs(k), gs(k), bs(k), as(k), zs(k);
    for (int l = 0; l < k; ++l) {
        SEXP rl = VECTOR_ELT(r_list, l);
        SEXP gl = VECTOR_ELT(g_list, l);
        SEXP bl = VECTOR_ELT(b_list, l);
        SEXP al = VECTOR_ELT(a_list, l);
        SEXP zl = VECTOR_ELT(posz_list, l);
        if (XLENGTH(rl) != total || XLENGTH(gl) != total || XLENGTH(bl) != total ||
            XLENGTH(al) != total || XLENGTH(zl) != total) {
            Rf_error("All layer buffers must have identical dimensions.");
        }
        rs[l] = REAL(rl);
        gs[l] = REAL(gl);
        bs[l] = REAL(bl);
        as[l] = REAL(al);
        zs[l] = REAL(zl);
    }

    SEXP out_r_sexp = PROTECT(Rf_allocMatrix(REALSXP, nr, nc));
    SEXP out_g_sexp = PROTECT(Rf_allocMatrix(REALSXP, nr, nc));
    SEXP out_b_sexp = PROTECT(Rf_allocMatrix(REALSXP, nr, nc));
    SEXP out_a_sexp = PROTECT(Rf_allocMatrix(REALSXP, nr, nc));

    double* out_r = REAL(out_r_sexp);
    double* out_g = REAL(out_g_sexp);
    double* out_b = REAL(out_b_sexp);
    double* out_a = REAL(out_a_sexp);

    std::vector<LayerHit> hits(k);

    for (R_xlen_t i = 0; i < total; ++i) {
        if ((i & ((1 << 20) - 1)) == 0) R_CheckUserInterrupt();
        int n_hits = 0;
        for (int l = 0; l < k; ++l) {
            const double alpha = as[l][i];
            if (alpha > 0.0) {
                const double posz = zs[l][i];
                if (R_FINITE(posz)) {
                    hits[n_hits++] = LayerHit{posz, l, rs[l][i], gs[l][i], bs[l][i], alpha};
                }
            }
        }
        if (n_hits == 0) {
            out_r[i] = 0.0;
            out_g[i] = 0.0;
            out_b[i] = 0.0;
            out_a[i] = 0.0;
        } else if (n_hits == 1) {
            const double ak = hits[0].a;
            out_r[i] = ak * hits[0].r;
            out_g[i] = ak * hits[0].g;
            out_b[i] = ak * hits[0].b;
            out_a[i] = ak;
        } else {
            // Sort front-to-back: larger camera-space positionz is closer to the camera;
            // exact depth ties favour later-added layers.
            for (int a = 1; a < n_hits; ++a) {
                LayerHit key = hits[a];
                int b = a - 1;
                while (b >= 0 && (key.posz > hits[b].posz ||
                                  (key.posz == hits[b].posz && key.order > hits[b].order))) {
                    hits[b + 1] = hits[b];
                    --b;
                }
                hits[b + 1] = key;
            }
            double pr = 0.0, pg = 0.0, pb = 0.0, pa = 0.0;
            for (int h = 0; h < n_hits; ++h) {
                const double w = (1.0 - pa) * hits[h].a;
                pr += w * hits[h].r;
                pg += w * hits[h].g;
                pb += w * hits[h].b;
                pa += w;
                if (pa >= 1.0 - 1e-12) {
                    pa = 1.0;
                    break;
                }
            }
            out_r[i] = pr;
            out_g[i] = pg;
            out_b[i] = pb;
            out_a[i] = pa;
        }
    }

    SEXP result = PROTECT(Rf_allocVector(VECSXP, 4));
    SEXP names = PROTECT(Rf_allocVector(STRSXP, 4));
    SET_VECTOR_ELT(result, 0, out_r_sexp);
    SET_VECTOR_ELT(result, 1, out_g_sexp);
    SET_VECTOR_ELT(result, 2, out_b_sexp);
    SET_VECTOR_ELT(result, 3, out_a_sexp);
    SET_STRING_ELT(names, 0, Rf_mkChar("r"));
    SET_STRING_ELT(names, 1, Rf_mkChar("g"));
    SET_STRING_ELT(names, 2, Rf_mkChar("b"));
    SET_STRING_ELT(names, 3, Rf_mkChar("a"));
    Rf_setAttrib(result, R_NamesSymbol, names);
    UNPROTECT(6);
    return result;
}
