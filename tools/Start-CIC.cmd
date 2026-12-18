@echo off
setlocal
set "LAB=%~dp0CIC-Lab"
if not "%~1"=="" set "LAB=%~f1"
where py.exe >nul 2>nul
if errorlevel 1 (
  python -IB "%~dp0run_lab.py" --desktop "%~dp0chavder-cic.exe" --lab "%LAB%"
) else (
  py -3 -IB "%~dp0run_lab.py" --desktop "%~dp0chavder-cic.exe" --lab "%LAB%"
)
if errorlevel 1 (
  echo Check Python 3.9+, Docker Desktop with Linux containers, the CIC runtime and lab.json.
  pause
  exit /b 1
)
exit /b 0
