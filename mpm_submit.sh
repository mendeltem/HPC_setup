#!/bin/bash
# =============================================================================
# mpm_submit.sh  —  Der "mpm"-Befehl
# Durchsucht den DICOM-Drop-Ordner, findet alle NOCH NICHT verarbeiteten Fälle
# und submitted für jeden einen SLURM-Job. Bereits fertige oder gerade laufende
# Fälle werden übersprungen.
#
# Aufruf:
#   mpm            -> verarbeitet alle neuen Fälle in DICOM/
#   mpm --dry-run  -> zeigt nur, was submitted würde (submitted nichts)
#   mpm --force    -> verarbeitet ALLE Fälle neu (ignoriert Done-Marker)
# =============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ----- Zentrale Config (.env aus dem Schwester-Ordner ENV/) ------------------
ENV_FILE="${SCRIPT_DIR}/../ENV/.env"
if [[ ! -f "$ENV_FILE" ]]; then
    echo "❌ .env nicht gefunden: $ENV_FILE"
    exit 1
fi
set -a; source "$ENV_FILE"; set +a

WORKER="${SCRIPT_DIR}/run_qsmpm_slurm.sh"

# ----- Optionen --------------------------------------------------------------
DRY_RUN=0
FORCE=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --force)   FORCE=1 ;;
        *) echo "Unbekannte Option: $arg"; exit 1 ;;
    esac
done

# ----- Vorbedingungen --------------------------------------------------------
mkdir -p "$PROCESSING_DIR" "$RESULTS_DIR" "$LOG_DIR"
if [[ ! -d "$DICOM_DIR" ]]; then
    echo "❌ DICOM-Ordner fehlt: $DICOM_DIR"
    echo "   Bitte anlegen und Fälle (je 1 Unterordner) reinkopieren."
    exit 1
fi

echo "============================================================"
echo "  MPM-Pipeline Dispatcher"
echo "  DICOM   : $DICOM_DIR"
echo "  Results : $RESULTS_DIR"
[[ $DRY_RUN -eq 1 ]] && echo "  Modus   : DRY-RUN (submitted nichts)"
[[ $FORCE   -eq 1 ]] && echo "  Modus   : FORCE (alle neu)"
echo "============================================================"

n_total=0; n_done=0; n_running=0; n_submitted=0

# ----- Über alle Fall-Ordner iterieren ---------------------------------------
shopt -s nullglob
for casedir in "$DICOM_DIR"/*/; do
    CASE="$(basename "$casedir")"
    n_total=$((n_total+1))

    # schon fertig?
    if [[ $FORCE -eq 0 && -f "${RESULTS_DIR}/${CASE}/${DONE_MARKER}" ]]; then
        n_done=$((n_done+1))
        continue
    fi

    # läuft/wartet schon ein Job für diesen Fall?
    if squeue -u "$USER" -h -n "mpm_${CASE}" -o "%i" 2>/dev/null | grep -q .; then
        echo "  ⏳ läuft bereits : ${CASE}"
        n_running=$((n_running+1))
        continue
    fi

    # -> submitten
    if [[ $DRY_RUN -eq 1 ]]; then
        echo "  → würde submitten: ${CASE}"
    else
        jid=$(sbatch --parsable \
                     --job-name="mpm_${CASE}" \
                     --output="${LOG_DIR}/mpm_${CASE}_%j.log" \
                     "$WORKER" "$CASE")
        echo "  ✅ submitted     : ${CASE}  (Job ${jid})"
    fi
    n_submitted=$((n_submitted+1))
done
shopt -u nullglob

# ----- Zusammenfassung -------------------------------------------------------
echo "------------------------------------------------------------"
echo "  Gefunden: ${n_total}  |  fertig: ${n_done}  |  läuft: ${n_running}  |  neu submitted: ${n_submitted}"
echo "------------------------------------------------------------"
[[ $DRY_RUN -eq 0 && $n_submitted -gt 0 ]] && echo "  Status ansehen: squeue -u $USER"
echo "============================================================"
