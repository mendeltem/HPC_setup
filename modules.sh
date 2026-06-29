#!/bin/bash
# FreeSurfer, FSL, MATLAB, SPM setup for compute nodes

# ----- Load central config (.env) if not already loaded ----------------------
_THIS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -z "${SPM_DIR:-}" && -f "${_THIS_DIR}/.env" ]] && { set -a; source "${_THIS_DIR}/.env"; set +a; }

# FreeSurfer (loads FSL automatically) — FREESURFER_HOME from .env
source "$FREESURFER_HOME/SetUpFreeSurfer.sh"

# FSL module — version from .env
module load "$FSL_MODULE"

# Clean PATH (avoid old FSL bin overwriting Conda python) — path from .env
PATH=$(echo "$PATH" | sed -E "s|^${FSL_OLD_BIN}:||")

# MATLAB — version from .env
module load "$MATLAB_MODULE"

# MATLAB path: SPM + shared startup (SPM_DIR, MATLAB_STARTUP_DIR from .env)
export MATLABPATH="${SPM_DIR}:${MATLAB_STARTUP_DIR}"

# ---------------------------------------------------------------
# Summary: which tool is installed where, and what version
# ---------------------------------------------------------------
echo ""
echo "================ Loaded environment ================"

# FreeSurfer
if [ -n "$FREESURFER_HOME" ]; then
    fs_ver=$(cat "$FREESURFER_HOME/build-stamp.txt" 2>/dev/null || echo "unknown")
    echo "FreeSurfer : $FREESURFER_HOME"
    echo "             version: $fs_ver"
fi

# FSL
if command -v flirt >/dev/null 2>&1; then
    echo "FSL        : $(which flirt | sed 's|/bin/flirt||')"
    echo "             version: $(cat "$FSLDIR/etc/fslversion" 2>/dev/null || echo unknown)"
fi

# MATLAB
# NOTE: do NOT run `matlab -batch` here — it boots the full MATLAB engine and
# can take minutes (looks like a freeze). Read the version from the path/module instead.
if command -v matlab >/dev/null 2>&1; then
    matlab_bin=$(which matlab)
    matlab_ver=$(echo "$matlab_bin" | grep -oE 'R[0-9]{4}[ab]' | head -1)
    echo "MATLAB     : $matlab_bin"
    echo "             version: ${matlab_ver:-unknown}"
fi

# SPM
if [ -r "$SPM_DIR/Contents.m" ]; then
    spm_ver=$(grep -m1 -i "Version" "$SPM_DIR/Contents.m" | sed 's/^%[[:space:]]*//')
    echo "SPM        : $SPM_DIR"
    echo "             version: ${spm_ver:-unknown}"
else
    echo "SPM        : $SPM_DIR"
fi

# Python
if command -v python >/dev/null 2>&1; then
    echo "Python     : $(which python)"
    echo "             version: $(python --version 2>&1)"
fi

echo "===================================================="
