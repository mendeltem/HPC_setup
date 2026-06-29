#!/bin/bash
# Conda initialization

# ----- Load central config (.env) if not already loaded ----------------------
_THIS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -z "${CONDA_ROOT:-}" && -f "${_THIS_DIR}/.env" ]] && { set -a; source "${_THIS_DIR}/.env"; set +a; }
: "${CONDA_ROOT:=/opt/miniforge}"   # fallback if .env missing

__conda_setup="$("${CONDA_ROOT}/bin/conda" 'shell.bash' 'hook' 2>/dev/null)"
if [ $? -eq 0 ]; then
    eval "$__conda_setup"
else
    if [ -f "${CONDA_ROOT}/etc/profile.d/conda.sh" ]; then
        . "${CONDA_ROOT}/etc/profile.d/conda.sh"
    else
        export PATH="${CONDA_ROOT}/bin:$PATH"
    fi
fi
unset __conda_setup

# CONDA_ENVS_DIRS comes from .env; keep a fallback for safety
export CONDA_ENVS_DIRS="${CONDA_ENVS_DIRS:-${SOFTWARE_DIR}/miniconda3/envs}"
