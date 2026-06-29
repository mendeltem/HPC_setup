#!/bin/bash
# =============================================================================
# HPC Environment Initialization — Charité CSB Neuroimaging
# =============================================================================

# ----- Load central config (.env) -------------------------------------------
_THIS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${_THIS_DIR}/.env" ]]; then
    set -a; source "${_THIS_DIR}/.env"; set +a
else
    echo "[FATAL] Missing config: ${_THIS_DIR}/.env" >&2
    return 1 2>/dev/null || exit 1
fi
# HPC_CONFIG_DIR kept for backward compatibility (== ENV_DIR from .env)
export HPC_CONFIG_DIR="${ENV_DIR}"

# ----- Helper ----------------------------------------------------------------
_source_if_exists() {
    local file="$1"
    if [[ -f "$file" ]]; then
        source "$file"
    else
        echo "[WARN] Missing config: ${file##*/}" >&2
        return 1
    fi
}

_detect_node_type() {
    local host
    host=$(hostname)
    case "$host" in
        s-sc-gpu*)      echo "gpu" ;;
        s-sc-node*)     echo "cpu" ;;
        s-sc-frontend*) echo "frontend" ;;
        *)              echo "unknown" ;;
    esac
}

# ----- Conda -----------------------------------------------------------------
_source_if_exists "${ENV_DIR}/conda.sh"

# ----- Node-specific Setup ---------------------------------------------------
NODE_TYPE=$(_detect_node_type)

if [[ "$NODE_TYPE" == "cpu" || "$NODE_TYPE" == "gpu" ]]; then
    _source_if_exists "${ENV_DIR}/modules.sh"
    _source_if_exists "${ENV_DIR}/choose_conda_env.sh"
fi

# ----- Aliases ---------------------------------------------------------------
_source_if_exists "${ENV_DIR}/aliases.sh"

# ----- Project Environment Variables (from .env) -----------------------------
# HF_HOME, MICROBLEEDNET_PRETRAINED_MODEL_PATH, TRUENET_PRETRAINED_MODEL_PATH
# are already set & exported by .env above.

# ----- Auto Working Directory (interactive sessions only) --------------------
if [[ -t 0 && -t 1 ]]; then
    workdir="${PROJECT_DIR}/${USER}"
    if [[ "$PWD" != "$workdir" ]]; then
        mkdir -p "$workdir" 2>/dev/null && cd "$workdir" || echo "[WARN] Could not cd to ${workdir}" >&2
    fi
fi

# ----- GPU Status ------------------------------------------------------------
if command -v gpu_status_short &>/dev/null; then
    gpu_status_short
fi

# ----- Frontend: Resource Allocation -----------------------------------------
if [[ "$NODE_TYPE" == "frontend" ]]; then
    echo ""
    echo "┌─────────────────────────────────┐"
    echo "│   Resource Allocation           │"
    echo "├─────────────────────────────────┤"
    echo "│  1) GPU node                    │"
    echo "│  2) CPU node (default)          │"
    echo "│  3) Skip                        │"
    echo "└─────────────────────────────────┘"
    read -rp "Option [2]: " choice
    case "${choice:-2}" in
        1) _source_if_exists "${ENV_DIR}/allocate_resources_graphics.sh" ;;
        2) _source_if_exists "${ENV_DIR}/allocate_resources.sh" ;;
        3) echo "Skipped resource allocation." ;;
        *) echo "[WARN] Invalid option, skipping." >&2 ;;
    esac
fi
