#!/bin/bash
# =============================================================================
# run_qsmpm_slurm.sh  —  QSM/MPM Pipeline-Worker für EINEN Fall (SLURM-Job)
# Wird normalerweise vom Dispatcher (mpm) submitted, kann aber auch direkt:
#   sbatch run_qsmpm_slurm.sh <CASE_NAME>
# wobei <CASE_NAME> ein Unterordner in $DICOM_DIR ist.
# =============================================================================

#SBATCH --job-name=mpm
#SBATCH --partition=compute
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=08:00:00
#SBATCH --output=mpm_%j.log    # Fallback; der Dispatcher überschreibt das pro Fall

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ----- Zentrale Config (.env aus dem Schwester-Ordner ENV/) ------------------
ENV_FILE="${SCRIPT_DIR}/../ENV/.env"
if [[ ! -f "$ENV_FILE" ]]; then
    echo "FEHLER: .env nicht gefunden: $ENV_FILE"
    exit 1
fi
set -a; source "$ENV_FILE"; set +a

# ----- Argument --------------------------------------------------------------
if [[ $# -lt 1 ]]; then
    echo "FEHLER: kein CASE_NAME angegeben."
    exit 1
fi
CASE="$1"
SRC="${DICOM_DIR}/${CASE}"
WORK="${PROCESSING_DIR}/${CASE}"
OUT="${RESULTS_DIR}/${CASE}"

if [[ ! -d "$SRC" ]]; then
    echo "FEHLER: Fall-Ordner existiert nicht: $SRC"
    exit 1
fi

# ----- Umgebung laden (modules.sh, NICHT init.sh -> interaktive read-Abfrage) -
source "${ENV_DIR}/modules.sh"

echo "============================================================"
echo "  MPM/QSM  —  Fall: ${CASE}  —  Job ${SLURM_JOB_ID:-(lokal)}"
echo "  Node : $(hostname)   Start: $(date)"
echo "============================================================"

# ----- DICOMs in Arbeitsordner kopieren (Originale unangetastet) -------------
echo "[1/4] Kopiere DICOMs -> ${WORK}"
mkdir -p "$WORK"
cp -Rn "$SRC"/. "$WORK"/
chmod -R u+rwX "$WORK"

# ----- Pipeline starten ------------------------------------------------------
echo "[2/4] MATLAB-Pipeline ..."
set +e
matlab -nodisplay -nosplash -batch \
  "addpath('${SMPM_DIR}','${SMPM_DIR}/qsm','${SMPM_DIR}/unring','${SMPM_DIR}/header'); \
   run(fullfile('${SMPM_DIR}','qsm','sepia-master','sepia_addpath.m')); \
   run_qsmpm('${WORK}');"
MATLAB_RC=$?

# ----- Ergebnisse sichern + Marker setzen ------------------------------------
if [[ $MATLAB_RC -eq 0 && -d "${WORK}/results" ]]; then
    echo "[3/4] Verschiebe Ergebnisse -> ${OUT}"
    mkdir -p "$OUT"
    cp -Rn "${WORK}/results/." "${OUT}/"
    touch "${OUT}/${DONE_MARKER}"

    echo "[4/4] Räume Arbeitskopie auf"
    rm -rf "$WORK"

    echo "✅ Fertig: ${CASE}  ->  ${OUT}"
else
    echo "❌ Fehler bei ${CASE} (MATLAB-Code ${MATLAB_RC}). Arbeitsordner bleibt: ${WORK}"
fi
echo "  Ende: $(date)"
echo "============================================================"
exit $MATLAB_RC
