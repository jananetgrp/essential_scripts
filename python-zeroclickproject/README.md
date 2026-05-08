Essential Scripts used in PI 

## Zero-Click Project Setup
**Script:** `zero_click_project_setup.py`

A CLI tool to bootstrap a new Python project with a virtual environment, Git initialization, and validation.

### Usage
```bash
# Make executable (one time)
chmod +x zero_click_project_setup.py

# Run
./zero_click_project_setup.py <project_name>
```

### Features
- Creates project directory and standard structure (`src`, `tests`, `.github/workflows`).
- Generates `README.md`, `.gitignore`, `requirements.txt`, and `LICENSE`.
- Initializes a fresh Git repository.
- Creates a Python virtual environment (`venv`).
- Prevents overwriting existing directories.
