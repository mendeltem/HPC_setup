#!/bin/bash
# Useful aliases for HPC work

# ----- Load central config (.env) if not already loaded ----------------------
_THIS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -z "${ENV_DIR:-}" && -f "${_THIS_DIR}/.env" ]] && { set -a; source "${_THIS_DIR}/.env"; set +a; }

# GPU Management
alias gpu='nvidia-smi'
alias gpuw='watch -n 1 nvidia-smi'

gpu_status() {
    "${ENV_DIR}/gpu_status.sh"
}

gpu_status_short() {
    "${ENV_DIR}/gpu_status_short.sh"
}

# SLURM Job Management
alias sq='squeue -u $USER'
alias sqa='squeue'
alias sc='scancel'
alias si='sinfo -p gpu,compute'
alias sn='sinfo -N'

# Conda shortcuts
alias ca='conda activate'
alias cda='conda deactivate'
alias cenv='conda env list'

# Navigation
alias project='cd "$PROJECT_DIR"'
alias sw='cd "$SOFTWARE_DIR"'
alias home='cd "${PROJECT_DIR}/${USER}"'

alias checkenv='bash "${ENV_DIR}/check_env.sh"'

# Useful shortcuts
alias ll='ls -lah'
alias dus='du -sh * | sort -h'
alias fhere='find . -name'

# PDF-Chat GUI (EMBED_MODEL & PDFCHAT_DIR from .env)
alias chat='cd "$PDFCHAT_DIR" && conda activate master && python pdf_chat_tk.py'
alias llmstart='cd "$PDFCHAT_DIR" && conda activate master && python llm_start.py'
