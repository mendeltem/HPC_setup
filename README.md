# HPC_setup

Shared login environment for a SLURM HPC cluster: Conda, MATLAB, SPM, FSL,
FreeSurfer, handy aliases, and interactive resource-allocation helpers — wired
together so every user gets the same, reproducible setup on login.

> **All site-specific paths live in a single `.env` file** (gitignored). The repo
> ships only `ENV/.env.example` with placeholders, so nothing committed contains
> absolute cluster paths.

---

## What you get

On login, the environment automatically:

- initialises **Conda** and exposes the shared project environments,
- on compute nodes: loads **FreeSurfer, FSL, MATLAB, SPM** and lets you pick a Conda env,
- on the frontend: offers an interactive **CPU/GPU resource-allocation** menu,
- sets a sensible working directory and prints a short **GPU status**,
- provides convenience **aliases** for SLURM, Conda, GPU and navigation.

---

## Repository structure

```
.
├── README.md
├── .gitignore
└── ENV/
    ├── .env.example                # Config template (copy to .env, gitignored)
    ├── init.sh                     # Main entry point (sourced from ~/.bashrc)
    ├── conda.sh                    # Conda initialisation
    ├── modules.sh                  # FreeSurfer, FSL, MATLAB, SPM + MATLABPATH
    ├── choose_conda_env.sh         # Interactive Conda env selection
    ├── aliases.sh                  # Convenience aliases
    ├── allocate_resources.sh       # Interactive CPU allocation (srun)
    ├── allocate_resources_graphics.sh  # Interactive GPU allocation (srun)
    ├── gpu_status.sh               # Detailed GPU cluster status
    ├── gpu_status_short.sh         # Compact GPU status (shown at login)
    ├── check_env.sh                # Diagnose a user's environment
    └── bashrc.txt                  # Snippet to put in ~/.bashrc
```

---

## Installation

### 1. Clone & configure

```bash
git clone https://github.com/mendeltem/HPC_setup.git
cd HPC_setup
cp ENV/.env.example ENV/.env
# then edit ENV/.env and fill in the lines marked  <-- SET
```

The real `ENV/.env` is gitignored. Every script sources it automatically, so you
change a path in one place and everything follows.

### 2. Hook into your shell

Add the snippet from [`ENV/bashrc.txt`](ENV/bashrc.txt) to your `~/.bashrc`
(this is the **only** place that needs an absolute path — your project root):

```bash
case $- in
    *i*)
        _HPC_INIT="/path/to/your/project/Software/ENV/init.sh"   # <-- SET this
        [ -f "$_HPC_INIT" ] && source "$_HPC_INIT"
        ;;
esac
```

### 3. Activate & verify

```bash
source ~/.bashrc      # or just log in again
checkenv              # runs ENV/check_env.sh
```

> **Line endings:** if you edit these scripts on Windows, strip CRLF before use
> (`sed -i 's/\r$//' ENV/*.sh`), otherwise bash and MATLAB may misbehave.

---

## Useful aliases

| Alias | Action |
|-------|--------|
| `sq` / `sqa` | your jobs / all jobs (`squeue`) |
| `sc <jobid>` | cancel a job (`scancel`) |
| `si` / `sn` | cluster status (`sinfo`) |
| `gpu` / `gpuw` | `nvidia-smi` / live view |
| `gpu_status` / `gpu_status_short` | detailed / compact GPU status |
| `ca <env>` / `cda` / `cenv` | conda activate / deactivate / list |
| `project` / `sw` / `home` | navigate to project / Software / your workdir |
| `checkenv` | run the environment diagnostic |
| `ll` / `dus` / `fhere <name>` | list / sized dirs / find here |

---

## Configuration reference (`.env`)

| Key | Meaning |
|-----|---------|
| `PROJECT_DIR` | Project root directory |
| `SOFTWARE_DIR`, `ENV_DIR` | Derived software & ENV folders |
| `CONDA_ROOT`, `CONDA_ENVS_DIRS` | Conda install + shared envs |
| `FREESURFER_HOME` | FreeSurfer install path |
| `FSL_MODULE`, `MATLAB_MODULE` | Module names for `module load` |
| `FSL_OLD_BIN` | Old FSL bin stripped from PATH (optional) |
| `SPM_DIR`, `MATLAB_STARTUP_DIR` | SPM + shared MATLAB startup |
| `HF_HOME`, `*_PRETRAINED_MODEL_PATH` | Misc model/cache paths |

---

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `checkenv` reports an empty `MATLABPATH` | Re-login on a compute node; `modules.sh` only loads there, not on the frontend. |
| A script "does nothing" / odd errors | Check line endings: `file script.sh` → if CRLF, `sed -i 's/\r$//' script.sh`. |
| `conda: command not found` | `source ENV/conda.sh`, then `conda --version`. |
| Changes don't take effect | Open a **fresh** shell; don't reuse an old session. |
| `.env` not found | Run `cp ENV/.env.example ENV/.env` and fill in your paths. |
