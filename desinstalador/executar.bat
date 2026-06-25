@echo off
setlocal EnableExtensions

set "SCRIPT=%~dp0desinstalador_AutWebQR_Cookie.ps1"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

if not exist "%SCRIPT%" (
    echo ERRO: desinstalador_AutWebQR_Cookie.ps1 nao encontrado.
    pause
    exit /b 1
)

set "AUTHQR_UNINSTALL_SCRIPT=%SCRIPT%"
set "AUTHQR_POWERSHELL=%PS%"

"%PS%" -NoProfile -NoLogo -ExecutionPolicy Bypass -Command "$script=$env:AUTHQR_UNINSTALL_SCRIPT; $ps=$env:AUTHQR_POWERSHELL; Start-Process -FilePath $ps -ArgumentList @('-NoExit','-NoProfile','-NoLogo','-ExecutionPolicy','Bypass','-File',$script) -Verb RunAs -Wait"

if errorlevel 1 (
    echo.
    echo ERRO: nao foi possivel iniciar o desinstalador como Administrador.
    pause
    exit /b 1
)

endlocal
