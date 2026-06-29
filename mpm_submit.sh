#!/bin/bash
# =============================================================================
# mpm_submit.sh  —  The "mpm" command
# Scans the DICOM drop folder, finds all cases that have NOT been processed yet,
# and submits one SLURM job for each. Cases that are already done or currently
# running are skipped.
#
# Usage:
#   mpm            -> process all new cases in DICOM/
#   mpm --dry-run  -> show what would be submitted (submits nothing)
#   mpm --force    -> reprocess ALL cases (ignore the done marker)
# =============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ----- Central config (.env from the sibling ENV/ folder) --------------------
ENV_FILE="${SCRIPT_DIR}/../ENV/.env"
if [[ ! -f "$ENV_FILE" ]]; then
    echo "❌ .env not found: $ENV_FILE"
    echo "   Run: cp ENV/.env.example ENV/.env  and fill in your paths."
    exit 1
fi
set -a; source "$ENV_FILE"; set +a

WORKER="${SCRIPT_DIR}/run_qsmpm_slurm.sh"

# ----- Options ---------------------------------------------------------------
DRY_RUN=0
FORCE=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --force)   FORCE=1 ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

# ----- Preconditions ---------------------------------------------------------
mkdir -p "$PROCESSING_DIR" "$RESULTS_DIR" "$LOG_DIR"
if [[ ! -d "$DICOM_DIR" ]]; then
    echo "❌ DICOM folder missing: $DICOM_DIR"
    echo "   Please create it and copy in the cases (one subfolder each)."
    exit 1
fi

echo "============================================================"
echo "  MPM pipeline dispatcher"
echo "  DICOM   : $DICOM_DIR"
echo "  Results : $RESULTS_DIR"
[[ $DRY_RUN -eq 1 ]] && echo "  Mode    : DRY-RUN (submits nothing)"
[[ $FORCE   -eq 1 ]] && echo "  Mode    : FORCE (reprocess all)"
echo "============================================================"

n_total=0; n_done=0; n_running=0; n_submitted=0

# ----- Iterate over all case folders -----------------------------------------
shopt -s nullglob
for casedir in "$DICOM_DIR"/*/; do
    CASE="$(basename "$casedir")"
    n_total=$((n_total+1))

    # already done?
    if [[ $FORCE -eq 0 && -f "${RESULTS_DIR}/${CASE}/${DONE_MARKER}" ]]; then
        n_done=$((n_done+1))
        continue
    fi

    # already running/queued?
    if squeue -u "$USER" -h -n "mpm_${CASE}" -o "%i" 2>/dev/null | grep -q .; then
        echo "  ⏳ already running : ${CASE}"
        n_running=$((n_running+1))
        continue
    fi

    # -> submit
    if [[ $DRY_RUN -eq 1 ]]; then
        echo "  → would submit     : ${CASE}"
    else
        jid=$(sbatch --parsable \
                     --job-name="mpm_${CASE}" \
                     --output="${LOG_DIR}/mpm_${CASE}_%j.log" \
                     "$WORKER" "$CASE")
        echo "  ✅ submitted       : ${CASE}  (job ${jid})"
    fi
    n_submitted=$((n_submitted+1))
done
shopt -u nullglob

# ----- Summary ---------------------------------------------------------------
echo "------------------------------------------------------------"
echo "  Found: ${n_total}  |  done: ${n_done}  |  running: ${n_running}  |  newly submitted: ${n_submitted}"
echo "------------------------------------------------------------"
[[ $DRY_RUN -eq 0 && $n_submitted -gt 0 ]] && echo "  Check status: squeue -u $USER"
echo "============================================================"
