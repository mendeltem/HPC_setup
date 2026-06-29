#!/bin/bash
# =============================================================================
# check_env.sh — Diagnose the HPC environment
# Checks whether conda, SPM, FSL, FreeSurfer, MATLAB are set up cleanly for THE
# CURRENT USER. Catches the classic "works for me but not for you" pitfalls.
#
# Usage:  bash "${ENV_DIR}/check_env.sh"   (paths come from the central .env)
# =============================================================================

# ----- Load central config (.env) --------------------------------------------
_THIS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${_THIS_DIR}/.env" ]]; then
    set -a; source "${_THIS_DIR}/.env"; set +a
else
    echo "[FATAL] .env not found at ${_THIS_DIR}/.env"; exit 1
fi

# Derived paths (from .env)
CONDA_ENVS="${CONDA_ENVS_DIRS}"
STARTUP_DIR="${MATLAB_STARTUP_DIR}"

PASS=0
FAIL=0
WARN=0

ok()   { echo "  ✅ $1"; PASS=$((PASS+1)); }
bad()  { echo "  ❌ $1"; FAIL=$((FAIL+1)); }
warn() { echo "  ⚠️  $1"; WARN=$((WARN+1)); }
hdr()  { echo ""; echo "── $1 ──────────────────────────────────"; }

echo "============================================================"
echo "  HPC ENVIRONMENT CHECK  —  User: $USER  @  $(hostname)"
echo "============================================================"

# ---------------------------------------------------------------------------
hdr "0. Central .env"
# ---------------------------------------------------------------------------
ok ".env loaded from ${_THIS_DIR}/.env"

# ---------------------------------------------------------------------------
hdr "1. Node type"
# ---------------------------------------------------------------------------
host=$(hostname)
case "$host" in
    s-sc-gpu*)      NODE="gpu";      ok "GPU node detected ($host)";;
    s-sc-node*)     NODE="cpu";      ok "CPU node detected ($host)";;
    s-sc-frontend*) NODE="frontend"; warn "Frontend node ($host) — modules.sh is NOT loaded here (no SPM/FSL/MATLAB)";;
    *)              NODE="unknown";  warn "Unknown node type ($host)";;
esac

# ---------------------------------------------------------------------------
hdr "2. User's .bashrc"
# ---------------------------------------------------------------------------
if grep -q "ENV/init.sh" ~/.bashrc 2>/dev/null; then
    ok ".bashrc sources init.sh"
else
    bad ".bashrc does NOT source init.sh — please add the block from bashrc.txt"
fi
# Look for leftovers that could override the shared path
if grep -qE "export MATLABPATH" ~/.bashrc 2>/dev/null; then
    bad "Own MATLABPATH line found in ~/.bashrc — overrides the project setup! Remove this line:"
    grep -nE "export MATLABPATH" ~/.bashrc | sed 's/^/        /'
else
    ok "No interfering MATLABPATH line in ~/.bashrc"
fi
if grep -qE "spm12($|[^-])" ~/.bashrc 2>/dev/null; then
    warn "~/.bashrc mentions 'spm12' — please check whether it is an old leftover"
fi

# ---------------------------------------------------------------------------
hdr "3. Conda environments"
# ---------------------------------------------------------------------------
if command -v conda &>/dev/null; then
    ok "conda found ($(conda --version 2>/dev/null))"
    if [ -d "$CONDA_ENVS" ]; then
        if [ -r "$CONDA_ENVS" ]; then
            ok "Project env directory is readable"
        else
            bad "No read permission on $CONDA_ENVS (group/ACL issue)"
        fi
    else
        bad "Env directory missing: $CONDA_ENVS"
    fi
    # Do the important envs show up?
    envs=$(conda env list 2>/dev/null)
    for e in master truenet microbleednet; do
        if echo "$envs" | grep -qw "$e"; then
            ok "Env '$e' visible"
        else
            warn "Env '$e' NOT in 'conda env list' — check CONDA_ENVS_DIRS"
        fi
    done
else
    bad "conda not in PATH — conda.sh was not loaded"
fi

# ---------------------------------------------------------------------------
hdr "4. MATLABPATH / SPM"
# ---------------------------------------------------------------------------
if [ "$NODE" = "cpu" ] || [ "$NODE" = "gpu" ]; then
    if [ -z "$MATLABPATH" ]; then
        bad "MATLABPATH is empty — modules.sh was not loaded"
    elif echo "$MATLABPATH" | grep -q "spm12-main"; then
        ok "MATLABPATH points to spm12-main"
    elif echo "$MATLABPATH" | grep -qE "spm12($|[^-])"; then
        bad "MATLABPATH points to the OLD spm12 (not -main): $MATLABPATH"
    else
        warn "MATLABPATH set, but without spm12-main: $MATLABPATH"
    fi

    if [ -r "$SPM_DIR/Contents.m" ]; then
        ver=$(grep -m1 -i "Version" "$SPM_DIR/Contents.m" | sed 's/^%[[:space:]]*//')
        ok "SPM present: ${ver:-unknown}"
    else
        bad "SPM not readable at $SPM_DIR"
    fi

    # hMRI
    if [ -d "$HMRI_DIR" ]; then
        ok "hMRI present: $HMRI_DIR"
    else
        bad "hMRI not found at $HMRI_DIR (check path in .env)"
    fi

    # SMPM pipeline
    if [ -r "$SMPM_DIR/run_qsmpm.m" ]; then
        ok "SMPM pipeline present: $SMPM_DIR"
    else
        bad "run_qsmpm.m not found at $SMPM_DIR (check path in .env)"
    fi

    # shared startup.m
    if [ -r "$STARTUP_DIR/startup.m" ]; then
        ok "Shared startup.m present"
    else
        warn "Shared startup.m missing at $STARTUP_DIR"
    fi
else
    warn "Skipped (not a CPU/GPU node) — MATLAB setup is not loaded here"
fi

# Own startup.m in home that could pull in the old spm12
if grep -qE "spm12($|[^-])" ~/matlab/startup.m 2>/dev/null; then
    bad "~/matlab/startup.m contains an old 'spm12' addpath — please remove/rename:"
    grep -nE "spm12" ~/matlab/startup.m | sed 's/^/        /'
else
    ok "No interfering ~/matlab/startup.m (or without old spm12)"
fi

# ---------------------------------------------------------------------------
hdr "5. FSL / FreeSurfer"
# ---------------------------------------------------------------------------
if [ "$NODE" = "cpu" ] || [ "$NODE" = "gpu" ]; then
    command -v flirt &>/dev/null && ok "FSL (flirt) in PATH" || warn "FSL not in PATH"
    [ -n "$FREESURFER_HOME" ] && ok "FREESURFER_HOME set" || warn "FREESURFER_HOME not set"
fi

# ---------------------------------------------------------------------------
hdr "6. MPM pipeline drop folder"
# ---------------------------------------------------------------------------
[ -d "$DICOM_DIR" ]   && ok "DICOM folder: $DICOM_DIR"     || warn "DICOM folder missing: $DICOM_DIR"
[ -d "$RESULTS_DIR" ] && ok "Results folder: $RESULTS_DIR" || warn "Results folder missing: $RESULTS_DIR"

# ---------------------------------------------------------------------------
hdr "RESULT"
# ---------------------------------------------------------------------------
echo "  ✅ $PASS ok   ⚠️  $WARN warnings   ❌ $FAIL errors"
echo ""
if [ "$FAIL" -gt 0 ]; then
    echo "  → There are errors. See ❌ above. Most common causes:"
    echo "     • fresh shell? -> log in again, do NOT reuse an old session"
    echo "     • start MATLAB from exactly the shell where 'echo \$MATLABPATH' is correct"
    echo "     • remove your own leftovers in ~/.bashrc or ~/matlab/startup.m"
    echo "     • check the paths in the central .env"
elif [ "$WARN" -gt 0 ]; then
    echo "  → Base setup ok, a few warnings to check."
else
    echo "  → All clean. 🎉"
fi
echo "============================================================"
