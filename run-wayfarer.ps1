# Run Wayfarer locally
# Usage:  powershell -ExecutionPolicy Bypass -File .\run-wayfarer.ps1

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$python = Join-Path $here ".venv\Scripts\python.exe"
$app = Join-Path $here "app\app.py"
$requirements = Join-Path $here "requirements.txt"

if (-not (Test-Path $python)) {
    Write-Host "Creating virtual environment..."
    python -m venv (Join-Path $here ".venv")
    & $python -m pip install --disable-pip-version-check -r $requirements
}

Set-Location $here
& $python -m streamlit run $app --server.port 8501 --server.address 127.0.0.1
