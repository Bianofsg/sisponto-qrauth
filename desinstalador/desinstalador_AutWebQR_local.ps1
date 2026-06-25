# ==============================================================================
# AUTWEBQR_LOCAL - DESINSTALADOR
# Remove a instalacao em: C:\ProgramData\WinServices\AutWebQR_local
# ==============================================================================

param(
    [string]$InstallDir = "C:\ProgramData\WinServices\AutWebQR_local",
    [int]$PortaAuth = 8787,
    [int]$PortaCert = 8790,
    [switch]$ApagarDados,
    [switch]$SemPause
)

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  AUTWEBQR_LOCAL - DESINSTALACAO" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$Identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object System.Security.Principal.WindowsPrincipal($Identity)
if (-not $Principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($PSCommandPath) {
        Write-Host "Solicitando permissao de Administrador..." -ForegroundColor Yellow
        $PowerShellExe = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
        $Args = @(
            "-NoProfile",
            "-NoLogo",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
            "`"$PSCommandPath`"",
            "-InstallDir",
            "`"$InstallDir`"",
            "-PortaAuth",
            "$PortaAuth",
            "-PortaCert",
            "$PortaCert"
        )
        if ($ApagarDados) { $Args += "-ApagarDados" }
        if ($SemPause) { $Args += "-SemPause" }
        $Proc = Start-Process -FilePath $PowerShellExe -ArgumentList ($Args -join " ") -Verb RunAs -Wait -PassThru
        exit $Proc.ExitCode
    }

    Write-Host "ERRO: execute este desinstalador como Administrador." -ForegroundColor Red
    if (-not $SemPause) { pause }
    exit 1
}

$DiagLog = Join-Path $env:TEMP ("autwebqr_local_desinstalador_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".log")
try {
    Start-Transcript -Path $DiagLog -Append | Out-Null
    Write-Host "Log de diagnostico: $DiagLog" -ForegroundColor DarkGray
} catch {}

trap {
    Write-Host ""
    Write-Host "ERRO inesperado durante a desinstalacao:" -ForegroundColor Red
    Write-Host ("  " + $_.Exception.Message) -ForegroundColor Red
    if ($DiagLog) {
        Write-Host ""
        Write-Host "Log de diagnostico:" -ForegroundColor Yellow
        Write-Host "  $DiagLog"
    }
    try { Stop-Transcript | Out-Null } catch {}
    if (-not $SemPause) { pause }
    exit 1
}

function Get-FullPathSafe {
    param([string]$Path)
    return [System.IO.Path]::GetFullPath($Path)
}

function Test-InstallDirSeguro {
    param([string]$Path)

    $Full = (Get-FullPathSafe $Path).TrimEnd("\")
    $Esperado = (Get-FullPathSafe (Join-Path $env:ProgramData "WinServices\AutWebQR_local")).TrimEnd("\")
    return ($Full -ieq $Esperado)
}

if (-not (Test-InstallDirSeguro $InstallDir)) {
    Write-Host "ERRO: por seguranca, este desinstalador so remove:" -ForegroundColor Red
    Write-Host "  C:\ProgramData\WinServices\AutWebQR_local" -ForegroundColor Red
    Write-Host "Recebido:" -ForegroundColor Red
    Write-Host "  $InstallDir" -ForegroundColor Red
    if (-not $SemPause) { pause }
    exit 1
}

$ParentDir = Split-Path -Parent $InstallDir
$BackupRoot = Join-Path $ParentDir "Backup"
$Stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$BackupDir = Join-Path $BackupRoot ("AutWebQR_local_" + $Stamp)
$script:SisPontoIntegrationStatus = "SisPonto nao encontrado ou sem integracao alterada."

function Backup-IfExists {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) { return }
    if (-not (Test-Path -LiteralPath $BackupDir)) {
        New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
    }

    $Nome = Split-Path -Leaf $Path
    Copy-Item -LiteralPath $Path -Destination (Join-Path $BackupDir $Nome) -Force
    Write-Host "Backup: $Path" -ForegroundColor DarkGray
}

function Remove-FirewallRuleByDisplayName {
    param([string]$DisplayName)

    try {
        $Regras = @(Get-NetFirewallRule -DisplayName $DisplayName -ErrorAction SilentlyContinue)
        foreach ($Regra in $Regras) {
            Remove-NetFirewallRule -Name $Regra.Name -ErrorAction SilentlyContinue
        }
        if ($Regras.Count -gt 0) {
            Write-Host "Regra removida: $DisplayName" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "Aviso: nao foi possivel remover regra de firewall '$DisplayName': $($_.Exception.Message)" -ForegroundColor DarkYellow
    }
}

function Get-SisPontoConfigPath {
    foreach ($C in @("C:\ProgramData\WinServices\App\config.json", "C:\ProgramData\WinServices\config.json")) {
        if (Test-Path -LiteralPath $C) { return $C }
    }
    return ""
}

function Set-ObjectProperty {
    param(
        [Parameter(Mandatory=$true)][object]$Object,
        [Parameter(Mandatory=$true)][string]$Name,
        [object]$Value
    )

    $Prop = $Object.PSObject.Properties[$Name]
    if ($Prop) {
        $Prop.Value = $Value
    } else {
        $Object | Add-Member -MemberType NoteProperty -Name $Name -Value $Value
    }
}

function Disable-SisPontoIntegrationWebAuthn {
    $ConfigPath = Get-SisPontoConfigPath
    if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
        Write-Host "SisPonto nao encontrado. Nada a desativar." -ForegroundColor DarkGray
        return
    }

    try {
        Backup-IfExists -Path $ConfigPath
        $Raw = [System.IO.File]::ReadAllText($ConfigPath, [System.Text.UTF8Encoding]::new($false))
        $Config = $Raw | ConvertFrom-Json
        if (-not ($Config.PSObject.Properties.Name -contains "AutenticadorQR") -or -not $Config.AutenticadorQR) {
            $script:SisPontoIntegrationStatus = "SisPonto sem secao AutenticadorQR. Nada a desativar."
            return
        }

        $Auth = $Config.AutenticadorQR
        $MetodoAtual = ""
        if ($Auth.PSObject.Properties.Name -contains "Metodo") {
            $MetodoAtual = ([string]$Auth.Metodo).ToLowerInvariant()
        }

        if ($MetodoAtual -ne "webauthn") {
            $script:SisPontoIntegrationStatus = "SisPonto preservado: metodo atual do AutWebQR_local e '$MetodoAtual', nao 'webauthn'."
            Write-Host $script:SisPontoIntegrationStatus -ForegroundColor DarkGray
            return
        }

        Set-ObjectProperty -Object $Auth -Name "Ativo" -Value $false
        Set-ObjectProperty -Object $Auth -Name "Metodo" -Value ""
        Set-ObjectProperty -Object $Auth -Name "Script" -Value ""
        Set-ObjectProperty -Object $Auth -Name "Banco" -Value ""
        Set-ObjectProperty -Object $Auth -Name "TlsCert" -Value ""
        Set-ObjectProperty -Object $Auth -Name "TlsKey" -Value ""
        [System.IO.File]::WriteAllText($ConfigPath, ($Config | ConvertTo-Json -Depth 8), [System.Text.UTF8Encoding]::new($false))
        $script:SisPontoIntegrationStatus = "SisPonto configurado para rodar sem AutWebQR_local: $ConfigPath"
        Write-Host $script:SisPontoIntegrationStatus -ForegroundColor Green
    } catch {
        Write-Host ("Aviso: nao foi possivel atualizar config do SisPonto: " + $_.Exception.Message) -ForegroundColor DarkYellow
    }
}

function Stop-AuthProcesses {
    try {
        $Processos = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
            Where-Object {
                $_.Name -in @("python.exe", "pythonw.exe", "py.exe") -and (
                    $_.CommandLine -like "*AutWebQR_local.py*" -or
                    $_.CommandLine -like "*AutWebQR_Cookie.py*" -or
                    $_.CommandLine -like "*authqr_cert_server_*" -or
                    $_.CommandLine -like "*$InstallDir*"
                )
            })

        foreach ($Proc in $Processos) {
            Stop-Process -Id $Proc.ProcessId -Force -ErrorAction SilentlyContinue
            Write-Host ("Processo encerrado: PID " + $Proc.ProcessId) -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "Aviso: nao foi possivel consultar/encerrar processos Python relacionados." -ForegroundColor DarkYellow
    }
}

function Clear-ReadOnlyAttributes {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) { return }
    try {
        Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue |
            ForEach-Object {
                try { $_.Attributes = "Normal" } catch {}
            }
        try { (Get-Item -LiteralPath $Path -Force).Attributes = "Directory" } catch {}
    } catch {}
}

function Remove-DirectoryRobusto {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        Write-Host "Pasta nao encontrada: $Path" -ForegroundColor DarkGray
        return
    }

    Clear-ReadOnlyAttributes -Path $Path

    try {
        Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop
        Write-Host "Pasta removida: $Path" -ForegroundColor DarkGray
        return
    } catch {
        Write-Host "Aviso: remocao direta falhou: $($_.Exception.Message)" -ForegroundColor DarkYellow
    }

    $DestinoRenomeado = $Path + ".remover_" + (Get-Date -Format "yyyyMMdd_HHmmss")
    try {
        Rename-Item -LiteralPath $Path -NewName (Split-Path -Leaf $DestinoRenomeado) -Force -ErrorAction Stop
        Remove-Item -LiteralPath $DestinoRenomeado -Recurse -Force -ErrorAction Stop
        Write-Host "Pasta removida apos renomear: $Path" -ForegroundColor DarkGray
    } catch {
        Write-Host "ERRO: nao foi possivel remover a pasta instalada." -ForegroundColor Red
        Write-Host "Feche janelas abertas dentro da pasta e tente novamente." -ForegroundColor Red
        throw
    }
}

Write-Host "[1/6] Removendo atalhos..." -ForegroundColor Yellow
$DesktopPublico = "$env:PUBLIC\Desktop"
$Atalhos = @(
    (Join-Path $DesktopPublico "AutWebQR_local - Testar QR legado.lnk"),
    (Join-Path $DesktopPublico "AutWebQR_local - Testar.lnk"),
    (Join-Path $DesktopPublico "AutWebQR_local - Parear Celular legado.lnk"),
    (Join-Path $DesktopPublico "Autenticador - Testar QR.lnk"),
    (Join-Path $DesktopPublico "Autenticador - Testar WebAuthn.lnk"),
    (Join-Path $DesktopPublico "Autenticador - Parear Celular.lnk")
)

foreach ($Atalho in $Atalhos) {
    if (Test-Path -LiteralPath $Atalho) {
        Remove-Item -LiteralPath $Atalho -Force -ErrorAction SilentlyContinue
        Write-Host "Removido: $Atalho" -ForegroundColor DarkGray
    }
}

Write-Host "[2/6] Removendo regras de firewall..." -ForegroundColor Yellow
Remove-FirewallRuleByDisplayName -DisplayName ("AutWebQR_local - Porta " + $PortaAuth)
Remove-FirewallRuleByDisplayName -DisplayName ("AutWebQR_local Certificado - Porta " + $PortaCert)
Remove-FirewallRuleByDisplayName -DisplayName ("Autenticador QR - Porta " + $PortaAuth)
Remove-FirewallRuleByDisplayName -DisplayName ("AuthQR Certificado - Porta " + $PortaCert)

Write-Host "[3/6] Desativando integracao com SisPonto..." -ForegroundColor Yellow
Disable-SisPontoIntegrationWebAuthn

Write-Host "[4/6] Encerrando processos temporarios relacionados..." -ForegroundColor Yellow
Stop-AuthProcesses

Write-Host "[5/6] Tratando dados e certificados..." -ForegroundColor Yellow
if ($ApagarDados) {
    Write-Host "Parametro -ApagarDados informado: bancos, logs e certificados serao removidos." -ForegroundColor DarkYellow
} else {
    Backup-IfExists -Path (Join-Path $InstallDir "dados\authqr.db")
    Backup-IfExists -Path (Join-Path $InstallDir "dados\authqr_webauthn.db")
    Backup-IfExists -Path (Join-Path $InstallDir "tls\ca.crt")
    Backup-IfExists -Path (Join-Path $InstallDir "tls\server.crt")
    Backup-IfExists -Path (Join-Path $InstallDir "tls\server.key")
}

Write-Host "[6/6] Removendo pasta instalada..." -ForegroundColor Yellow
Remove-DirectoryRobusto -Path $InstallDir

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  AUTWEBQR_LOCAL DESINSTALADO" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""
Write-Host $script:SisPontoIntegrationStatus
Write-Host ""

if (-not $ApagarDados -and (Test-Path -LiteralPath $BackupDir)) {
    Write-Host "Backup preservado em:"
    Write-Host "  $BackupDir"
    Write-Host ""
}

Write-Host "Observacao: certificados de CA instalados manualmente em celulares devem ser removidos no proprio aparelho."
Write-Host ""

try { Stop-Transcript | Out-Null } catch {}
if (-not $SemPause) { pause }
