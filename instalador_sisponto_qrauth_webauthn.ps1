# ==============================================================================
# SISTEMA DE PONTO HIBRIDO QRAUTH - INSTALADOR COMPLETO
# Entrada/Saida/Almoco: atalhos na area de trabalho com feedback visual
# Autenticador opcional: AutWebQR_server, AutWebQR_Cookie ou AutWebQR_local
# Relatorio mensal: PDF no primeiro registro de entrada de cada mes (mes anterior)
# ==============================================================================

# -----------------------------
# DADOS
# -----------------------------
$TELEGRAM_TOKEN  = "COLOQUE_SEU_TOKEN_TELEGRAM_AQUI"
$TELEGRAM_CHATID = "COLOQUE_SEU_CHAT_ID_AQUI"
$EMPRESA_NOME    = "Empresa Exemplo Ltda"
$FUNC_NOME       = "Funcionario Exemplo"
$FUNC_REGISTRO   = "0000"
$ONEDRIVE_PASTA  = "Ponto\Relatorios\Funcionario"
$JORNADA_ENTRADA_PREVISTA = "08:00"
$JORNADA_SAIDA_PREVISTA = "17:00"
$JORNADA_CARGA_DIARIA_MINUTOS = 480
$JORNADA_ALMOCO_MINIMO_MINUTOS = 50
$JORNADA_ALMOCO_MAXIMO_MINUTOS = 120
$JORNADA_TOLERANCIA_ENTRADA_MINUTOS = 10
$JORNADA_TOLERANCIA_SAIDA_MINUTOS = 10
$JORNADA_DIAS_UTEIS = @("Monday", "Tuesday", "Wednesday", "Thursday", "Friday")

# AutWebQR
$AUTHQR_ATIVO = $false                  # padrao: SisPonto roda sem AutWebQR; o instalador do AutWebQR liga depois
$AUTHQR_METODO = ""                     # vazio = sem AuthQR; server, webauthn ou cookie
$AUTHQR_PROTEGER_ENTRADA = $true
$AUTHQR_PROTEGER_SAIDA = $true
$AUTHQR_PROTEGER_ALMOCO = $true
$AUTHQR_PERMITIR_SEM_SMARTPHONE = $false
$AUTHQR_METODO_ALTERNATIVO = "bloquear" # bloquear, senha_gestor (reservado)
$AUTHQR_TIMEOUT_SEGUNDOS = 60
$AUTHQR_PORTA = 8787
$AUTHQR_PUBLIC_HOST = ""
$AUTHQR_DIRETORIO = ""                  # vazio = padrao conforme metodo
$AUTHQR_SCRIPT = ""                     # vazio = padrao conforme metodo
$AUTHQR_BANCO = ""                      # vazio = padrao conforme metodo
$AUTHQR_TLS_CERT = ""                   # preenchido pelo instalador do AutWebQR_local quando necessario
$AUTHQR_TLS_KEY = ""                    # preenchido pelo instalador do AutWebQR_local quando necessario

$ErrorActionPreference = "Stop"

$Dir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $Dir "App"
$DadosDir = Join-Path $Dir "Dados"
$BackupDir = Join-Path $DadosDir "Backup"
$AuthDirPadrao = $AUTHQR_DIRETORIO
$PS = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$Requisitos = Join-Path $PSScriptRoot "requisitos"
$PythonInstaller = Join-Path $Requisitos "python-3.11.9-amd64.exe"
$MarcaDaguaOrigem = Join-Path $PSScriptRoot "marca_dagua.jpg"
$LogoCabecalhoOrigem = Join-Path $PSScriptRoot "logo_cabecalho.png"
$IconeEntradaOrigem = Join-Path $PSScriptRoot "entrada.ico"
$IconeSaidaOrigem = Join-Path $PSScriptRoot "saida.ico"
$IconeAlmocoInicioOrigem = Join-Path $PSScriptRoot "almoco_inicio.ico"
$IconeAlmocoFimOrigem = Join-Path $PSScriptRoot "almoco_fim.ico"
$IconeConsultaOrigem = Join-Path $PSScriptRoot "consulta.ico"

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  SISTEMA DE PONTO HIBRIDO QRAUTH - INSTALACAO" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$Identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object System.Security.Principal.WindowsPrincipal($Identity)
if (-not $Principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERRO: execute como Administrador." -ForegroundColor Red
    pause
    exit 1
}

foreach ($Pasta in @($Dir, $AppDir, $DadosDir, $BackupDir)) {
    if (-not (Test-Path $Pasta)) { New-Item -ItemType Directory -Path $Pasta -Force | Out-Null }
}

function Get-PythonInstallerOffline {
    $Candidatos = @(
        $PythonInstaller,
        (Join-Path $PSScriptRoot "python-3.11.9-amd64.exe"),
        (Join-Path (Split-Path -Parent $PSScriptRoot) "requisitos\python-3.11.9-amd64.exe"),
        (Join-Path (Split-Path -Parent $PSScriptRoot) "python-3.11.9-amd64.exe")
    )

    foreach ($C in $Candidatos) {
        if ($C -and (Test-Path $C)) { return $C }
    }

    return $null
}

# Migra dados de instalacoes antigas que ficavam diretamente em C:\ProgramData\WinServices
foreach ($ArquivoDados in @("ponto.db", "logs_erro.txt", "ponto.log", "ultimo_relatorio.txt", "pending_logoff.txt")) {
    $OrigemAntiga = Join-Path $Dir $ArquivoDados
    $DestinoNovo = Join-Path $DadosDir $ArquivoDados
    if ((Test-Path $OrigemAntiga) -and -not (Test-Path $DestinoNovo)) {
        Copy-Item -LiteralPath $OrigemAntiga -Destination $DestinoNovo -Force
    }
}

function Aplicar-PermissoesWinServices {
    try {
        foreach ($Pasta in @($Dir, $AppDir, $DadosDir, $BackupDir)) {
            if (-not (Test-Path $Pasta)) { New-Item -ItemType Directory -Path $Pasta -Force | Out-Null }
        }

        icacls $Dir /inheritance:r | Out-Null
        icacls $Dir /grant "*S-1-5-32-544:(OI)(CI)F" | Out-Null
        icacls $Dir /grant "*S-1-5-18:(OI)(CI)F" | Out-Null
        icacls $Dir /grant "*S-1-5-32-545:(RX)" | Out-Null

        icacls $AppDir /inheritance:r | Out-Null
        icacls $AppDir /grant "*S-1-5-32-544:(OI)(CI)F" | Out-Null
        icacls $AppDir /grant "*S-1-5-18:(OI)(CI)F" | Out-Null
        icacls $AppDir /grant "*S-1-5-32-545:(OI)(CI)RX" | Out-Null

        icacls $DadosDir /inheritance:r | Out-Null
        icacls $DadosDir /grant "*S-1-5-32-544:(OI)(CI)F" | Out-Null
        icacls $DadosDir /grant "*S-1-5-18:(OI)(CI)F" | Out-Null
        icacls $DadosDir /grant "*S-1-5-32-545:(OI)(CI)M" | Out-Null

        $ConfigInstalado = Join-Path $AppDir "config.json"
        if (Test-Path $ConfigInstalado) {
            icacls $ConfigInstalado /inheritance:r | Out-Null
            icacls $ConfigInstalado /grant "*S-1-5-32-544:F" | Out-Null
            icacls $ConfigInstalado /grant "*S-1-5-18:F" | Out-Null
            icacls $ConfigInstalado /grant "*S-1-5-32-545:R" | Out-Null
        }
    } catch {
        Write-Host "Aviso: nao foi possivel ajustar permissoes de $Dir." -ForegroundColor DarkYellow
    }
}

if (Test-Path $MarcaDaguaOrigem) {
    Copy-Item -LiteralPath $MarcaDaguaOrigem -Destination (Join-Path $AppDir "marca_dagua.jpg") -Force
}
if (Test-Path $LogoCabecalhoOrigem) {
    Copy-Item -LiteralPath $LogoCabecalhoOrigem -Destination (Join-Path $AppDir "logo_cabecalho.png") -Force
}
if (Test-Path $IconeEntradaOrigem) {
    Copy-Item -LiteralPath $IconeEntradaOrigem -Destination (Join-Path $AppDir "entrada.ico") -Force
}
if (Test-Path $IconeSaidaOrigem) {
    Copy-Item -LiteralPath $IconeSaidaOrigem -Destination (Join-Path $AppDir "saida.ico") -Force
}
if (Test-Path $IconeAlmocoInicioOrigem) {
    Copy-Item -LiteralPath $IconeAlmocoInicioOrigem -Destination (Join-Path $AppDir "almoco_inicio.ico") -Force
}
if (Test-Path $IconeAlmocoFimOrigem) {
    Copy-Item -LiteralPath $IconeAlmocoFimOrigem -Destination (Join-Path $AppDir "almoco_fim.ico") -Force
}
if (Test-Path $IconeConsultaOrigem) {
    Copy-Item -LiteralPath $IconeConsultaOrigem -Destination (Join-Path $AppDir "consulta.ico") -Force
}

# -----------------------------
# CONFIG
# -----------------------------
$AuthMetodoConfig = ""
if (-not [string]::IsNullOrWhiteSpace($AUTHQR_METODO)) {
    $AuthMetodoConfig = ([string]$AUTHQR_METODO).ToLowerInvariant()
}

if ([string]::IsNullOrWhiteSpace($AuthDirPadrao)) {
    switch ($AuthMetodoConfig) {
        "cookie" { $AuthDirPadrao = Join-Path $Dir "AutWebQR_Cookie" }
        "webauthn" { $AuthDirPadrao = Join-Path $Dir "AutWebQR_local" }
        default { $AuthDirPadrao = "" }
    }
}

$AuthScriptConfig = $AUTHQR_SCRIPT
if ([string]::IsNullOrWhiteSpace($AuthScriptConfig)) {
    switch ($AuthMetodoConfig) {
        "cookie" { $AuthScriptConfig = Join-Path $AuthDirPadrao "AutWebQR_Cookie.py" }
        "webauthn" { $AuthScriptConfig = Join-Path $AuthDirPadrao "AutWebQR_local.py" }
        default { $AuthScriptConfig = "" }
    }
}

$AuthBancoConfig = $AUTHQR_BANCO
if ([string]::IsNullOrWhiteSpace($AuthBancoConfig)) {
    switch ($AuthMetodoConfig) {
        "cookie" { $AuthBancoConfig = Join-Path (Join-Path $AuthDirPadrao "dados") "authqr.db" }
        "webauthn" { $AuthBancoConfig = Join-Path (Join-Path $AuthDirPadrao "dados") "authqr_webauthn.db" }
        default { $AuthBancoConfig = "" }
    }
}

$AuthTlsCertConfig = $AUTHQR_TLS_CERT
if ([string]::IsNullOrWhiteSpace($AuthTlsCertConfig) -and $AuthMetodoConfig -eq "webauthn") {
    $AuthTlsCertConfig = Join-Path (Join-Path $AuthDirPadrao "tls") "server.crt"
}

$AuthTlsKeyConfig = $AUTHQR_TLS_KEY
if ([string]::IsNullOrWhiteSpace($AuthTlsKeyConfig) -and $AuthMetodoConfig -eq "webauthn") {
    $AuthTlsKeyConfig = Join-Path (Join-Path $AuthDirPadrao "tls") "server.key"
}

$Config = @{
    Telegram = @{
        Token  = $TELEGRAM_TOKEN
        ChatID = $TELEGRAM_CHATID
    }
    Empresa = @{
        Nome = $EMPRESA_NOME
    }
    Funcionario = @{
        Nome = $FUNC_NOME
        Registro = $FUNC_REGISTRO
    }
    OneDrive = @{
        Pasta = $ONEDRIVE_PASTA
    }
    Jornada = @{
        EntradaPrevista = $JORNADA_ENTRADA_PREVISTA
        SaidaPrevista = $JORNADA_SAIDA_PREVISTA
        CargaDiariaMinutos = $JORNADA_CARGA_DIARIA_MINUTOS
        AlmocoMinimoMinutos = $JORNADA_ALMOCO_MINIMO_MINUTOS
        AlmocoMaximoMinutos = $JORNADA_ALMOCO_MAXIMO_MINUTOS
        ToleranciaEntradaMinutos = $JORNADA_TOLERANCIA_ENTRADA_MINUTOS
        ToleranciaSaidaMinutos = $JORNADA_TOLERANCIA_SAIDA_MINUTOS
        DiasUteis = $JORNADA_DIAS_UTEIS
    }
    Sistema = @{
        Diretorio = $Dir
    }
    AutenticadorQR = @{
        Ativo = $AUTHQR_ATIVO
        Metodo = $AuthMetodoConfig
        Entrada = $AUTHQR_PROTEGER_ENTRADA
        Saida = $AUTHQR_PROTEGER_SAIDA
        Almoco = $AUTHQR_PROTEGER_ALMOCO
        PermitirSemSmartphone = $AUTHQR_PERMITIR_SEM_SMARTPHONE
        MetodoAlternativo = $AUTHQR_METODO_ALTERNATIVO
        TimeoutSegundos = $AUTHQR_TIMEOUT_SEGUNDOS
        Porta = $AUTHQR_PORTA
        PublicHost = $AUTHQR_PUBLIC_HOST
        Script = $AuthScriptConfig
        Banco = $AuthBancoConfig
        TlsCert = $AuthTlsCertConfig
        TlsKey = $AuthTlsKeyConfig
        TokenDir = ""
        TokenSecret = ""
        ServerBaseUrl = ""
        ServerAgentDir = ""
    }
} | ConvertTo-Json -Depth 5

[System.IO.File]::WriteAllText((Join-Path $AppDir "config.json"), $Config, [System.Text.UTF8Encoding]::new($false))
Aplicar-PermissoesWinServices

# -----------------------------
# ponto_entrada.ps1
# -----------------------------
@'
param(
    [string]$Acao = "entrada"
)

$Dir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $Dir "App"
$DadosDir = Join-Path $Dir "Dados"
$ConfigPath = Join-Path $AppDir "config.json"
$DbPath = Join-Path $DadosDir "ponto.db"
$PendingLegacyPath = Join-Path $DadosDir "pending_logoff.txt"
$UltimoRelatorioPath = Join-Path $DadosDir "ultimo_relatorio.txt"
$BackupDir = Join-Path $DadosDir "Backup"
$LogErro = Join-Path $DadosDir "logs_erro.txt"
$LogGeral = Join-Path $DadosDir "ponto.log"
$MarcaDaguaPath = Join-Path $AppDir "marca_dagua.jpg"
$LogoCabecalhoPath = Join-Path $AppDir "logo_cabecalho.png"

foreach ($Pasta in @($Dir, $AppDir, $DadosDir, $BackupDir)) {
    if (-not (Test-Path $Pasta)) { New-Item -ItemType Directory -Path $Pasta -Force | Out-Null }
}
if (-not (Test-Path $LogErro)) { New-Item -ItemType File -Path $LogErro -Force | Out-Null }
if (-not (Test-Path $LogGeral)) { New-Item -ItemType File -Path $LogGeral -Force | Out-Null }

try {
    $ConfigRaw = [System.IO.File]::ReadAllText($ConfigPath, [System.Text.UTF8Encoding]::new($false))
    $Config = $ConfigRaw | ConvertFrom-Json
} catch {
    try {
        "[" + (Get-Date).ToString("dd/MM/yyyy HH:mm:ss") + "] Erro ao ler config.json: " + $_.Exception.Message |
            Out-File $LogErro -Append -Encoding UTF8
    } catch {}
    exit 1
}

$Token = $Config.Telegram.Token
$ChatID = $Config.Telegram.ChatID
$EmpresaNome = $Config.Empresa.Nome
$FuncNome = $Config.Funcionario.Nome
$FuncRegistro = $Config.Funcionario.Registro
$OneDriveSub = $Config.OneDrive.Pasta
$EntradaPrevista = "08:00"
$SaidaPrevista = "17:00"
$CargaDiariaMinutos = 480
$AlmocoMinimoMinutos = 50
$AlmocoMaximoMinutos = 120
$ToleranciaEntradaMinutos = 10
$ToleranciaSaidaMinutos = 10
$DiasUteis = @("Monday", "Tuesday", "Wednesday", "Thursday", "Friday")
if ($Config.PSObject.Properties.Name -contains "Jornada" -and $Config.Jornada) {
    if ($Config.Jornada.EntradaPrevista) { $EntradaPrevista = [string]$Config.Jornada.EntradaPrevista }
    if ($Config.Jornada.SaidaPrevista) { $SaidaPrevista = [string]$Config.Jornada.SaidaPrevista }
    if ($Config.Jornada.CargaDiariaMinutos) { $CargaDiariaMinutos = [int]$Config.Jornada.CargaDiariaMinutos }
    if ($Config.Jornada.AlmocoMinimoMinutos) { $AlmocoMinimoMinutos = [int]$Config.Jornada.AlmocoMinimoMinutos }
    if ($Config.Jornada.AlmocoMaximoMinutos) { $AlmocoMaximoMinutos = [int]$Config.Jornada.AlmocoMaximoMinutos }
    if ($Config.Jornada.ToleranciaEntradaMinutos -ne $null) { $ToleranciaEntradaMinutos = [int]$Config.Jornada.ToleranciaEntradaMinutos }
    if ($Config.Jornada.ToleranciaSaidaMinutos -ne $null) { $ToleranciaSaidaMinutos = [int]$Config.Jornada.ToleranciaSaidaMinutos }
    if ($Config.Jornada.DiasUteis) { $DiasUteis = @($Config.Jornada.DiasUteis) }
}

$DiasSemanaPT = @{
    "Sunday"="Domingo"; "Monday"="Segunda-feira"; "Tuesday"="Terca-feira"
    "Wednesday"="Quarta-feira"; "Thursday"="Quinta-feira"; "Friday"="Sexta-feira"; "Saturday"="Sabado"
}

$script:MensagemBloqueioAuthQR = ""

function Log-Erro($Msg) {
    try {
        "[" + (Get-Date).ToString("dd/MM/yyyy HH:mm:ss") + "] " + $Msg |
            Out-File $LogErro -Append -Encoding UTF8
    } catch {}
}

function Log-Ponto($Msg) {
    try {
        "[" + (Get-Date).ToString("dd/MM/yyyy HH:mm:ss") + "] " + $Msg |
            Out-File $LogGeral -Append -Encoding UTF8
    } catch {}
}

function Get-PythonExe {
    $Candidatos = @(
        "C:\Program Files\Python311\python.exe",
        "C:\Program Files\Python312\python.exe",
        "C:\Program Files\Python310\python.exe",
        "C:\Program Files\Python39\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python311\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python310\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python39\python.exe"
    )
    foreach ($C in $Candidatos) { if (Test-Path $C) { return $C } }
    $Achado = Get-ChildItem "C:\Program Files\Python*\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    if ($Achado) { return $Achado }
    $Achado = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python*\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    if ($Achado) { return $Achado }
    $Py = Get-Command python -ErrorAction SilentlyContinue
    if ($Py -and (Test-Path $Py.Source) -and ($Py.Source -notlike "*WindowsApps*")) { return $Py.Source }
    return $null
}

$PythonExe = Get-PythonExe
if (-not $PythonExe) { Log-Erro "Python nao encontrado."; exit 1 }

function Executar-Python($Script) {
    $Temp = Join-Path $env:TEMP ("ponto_" + [guid]::NewGuid().ToString() + ".py")
    $Script | Out-File $Temp -Encoding UTF8
    $Resultado = & $PythonExe $Temp 2>&1
    $ExitCode = $LASTEXITCODE
    Remove-Item $Temp -Force -ErrorAction SilentlyContinue
    if ($ExitCode -ne 0) {
        $Texto = ($Resultado | Out-String).Trim()
        throw "Falha Python (exit $ExitCode): $Texto"
    }
    return $Resultado
}

function Get-UsuarioLogado {
    try {
        $Proc = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction SilentlyContinue
        if ($Proc) {
            $Owner = Invoke-CimMethod -InputObject ($Proc | Select-Object -First 1) -MethodName GetOwner -ErrorAction SilentlyContinue
            if ($Owner.User) { return $Owner.User }
        }
    } catch {}
    return $env:USERNAME
}

function Get-OneDriveLocal {
    $Candidatos = @($env:OneDrive, $env:OneDriveConsumer, $env:OneDriveCommercial, "$env:USERPROFILE\OneDrive")
    foreach ($C in $Candidatos) { if ($C -and (Test-Path $C)) { return $C } }
    return $null
}

function Enviar-Telegram($Mensagem) {
    try {
        if ([string]::IsNullOrWhiteSpace($Token) -or [string]::IsNullOrWhiteSpace($ChatID)) { return $false }
        $Url = "https://api.telegram.org/bot$Token/sendMessage"
        $Body = @{ chat_id = $ChatID; text = $Mensagem }
        Invoke-RestMethod -Uri $Url -Method Post -Body $Body -TimeoutSec 15 | Out-Null
        return $true
    } catch {
        Log-Erro ("Erro Telegram: " + $_.Exception.Message)
        return $false
    }
}

function Test-AcaoProtegidaQR($Auth, [string]$NomeAcao) {
    $AcaoNorm = "entrada"
    if (-not [string]::IsNullOrWhiteSpace($NomeAcao)) { $AcaoNorm = $NomeAcao.ToLowerInvariant() }

    switch ($AcaoNorm) {
        "entrada" { return [bool]$Auth.Entrada }
        "saida" { return [bool]$Auth.Saida }
        "almoco_inicio" { return [bool]$Auth.Almoco }
        "almoco_fim" { return [bool]$Auth.Almoco }
        "processar_pending" { return $false }
        default { return [bool]$Auth.Entrada }
    }
}

function Get-AuthQRTokenSecretBytes {
    param([string]$SecretPath)
    $Raw = [System.IO.File]::ReadAllText($SecretPath, [System.Text.UTF8Encoding]::new($false)).Trim()
    return [Convert]::FromBase64String($Raw)
}

function Get-HmacHex {
    param([string]$Texto, [byte[]]$Key)
    $Hmac = New-Object System.Security.Cryptography.HMACSHA256(,$Key)
    try {
        $Hash = $Hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Texto))
        return (($Hash | ForEach-Object { $_.ToString("x2") }) -join "")
    } finally {
        $Hmac.Dispose()
    }
}

function Get-AuthQRMetodo($Auth) {
    if ($Auth.PSObject.Properties.Name -contains "Metodo" -and -not [string]::IsNullOrWhiteSpace([string]$Auth.Metodo)) {
        return ([string]$Auth.Metodo).ToLowerInvariant()
    }
    return ""
}

function Autorizar-QRServerToken($Auth, [string]$NomeAcao) {
    $AcaoNorm = "entrada"
    if (-not [string]::IsNullOrWhiteSpace($NomeAcao)) { $AcaoNorm = $NomeAcao.ToLowerInvariant() }

    $TokenDir = "C:\ProgramData\AutWebQR_server\Dados\tokens"
    if ($Auth.PSObject.Properties.Name -contains "TokenDir" -and -not [string]::IsNullOrWhiteSpace([string]$Auth.TokenDir)) {
        $TokenDir = [string]$Auth.TokenDir
    }

    $TokenSecret = "C:\ProgramData\AutWebQR_server\App\autwebqr_token_secret.key"
    if ($Auth.PSObject.Properties.Name -contains "TokenSecret" -and -not [string]::IsNullOrWhiteSpace([string]$Auth.TokenSecret)) {
        $TokenSecret = [string]$Auth.TokenSecret
    }

    if (-not (Test-Path $TokenDir) -or -not (Test-Path $TokenSecret)) {
        Log-Ponto ("AutWebQR token bloqueado: token_dir_ou_secret_ausente acao=" + $AcaoNorm + " token_dir=" + $TokenDir + " secret=" + $TokenSecret)
        $script:MensagemBloqueioAuthQR = "Autenticacao AutWebQR obrigatoria. Token local ausente."
        return $false
    }

    try {
        $Key = Get-AuthQRTokenSecretBytes -SecretPath $TokenSecret
        $AgoraUtc = [DateTime]::UtcNow
        $Usuario = [string]$env:USERNAME
        $Computador = [string]$env:COMPUTERNAME
        $Arquivos = @(Get-ChildItem -LiteralPath $TokenDir -Filter "sisponto_*.json" -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending)

        foreach ($Arquivo in $Arquivos) {
            try {
                $RawToken = [System.IO.File]::ReadAllText($Arquivo.FullName, [System.Text.UTF8Encoding]::new($false))
                $Token = $RawToken | ConvertFrom-Json
                if ([string]$Token.acao -ne $AcaoNorm) { continue }
                if ([string]$Token.usuario -ne $Usuario) { continue }
                if ([string]$Token.computador -ne $Computador) { continue }

                $ExpiraUtc = [DateTime]::Parse([string]$Token.expira_utc).ToUniversalTime()
                if ($ExpiraUtc -lt $AgoraUtc) {
                    Remove-Item -LiteralPath $Arquivo.FullName -Force -ErrorAction SilentlyContinue
                    continue
                }

                $Payload = (([string]$Token.acao), ([string]$Token.app_id), ([string]$Token.usuario), ([string]$Token.computador), ([string]$Token.expira_utc), ([string]$Token.nonce)) -join "|"
                $AssinaturaEsperada = Get-HmacHex -Texto $Payload -Key $Key
                if ($AssinaturaEsperada -ceq [string]$Token.assinatura) {
                    Remove-Item -LiteralPath $Arquivo.FullName -Force -ErrorAction SilentlyContinue
                    Log-Ponto ("AutWebQR token aceito: acao=" + $AcaoNorm + " arquivo=" + $Arquivo.Name)
                    return $true
                }
            } catch {
                Log-Ponto ("AutWebQR token ignorado: arquivo=" + $Arquivo.Name + " erro=" + $_.Exception.Message)
            }
        }
    } catch {
        Log-Ponto ("AutWebQR token erro: acao=" + $AcaoNorm + " erro=" + $_.Exception.Message)
    }

    Log-Ponto ("AutWebQR token bloqueado: token_valido_ausente acao=" + $AcaoNorm + " usuario=" + $env:USERNAME)
    $script:MensagemBloqueioAuthQR = "Autenticacao AutWebQR obrigatoria. Use o atalho protegido."
    return $false
}

function Autorizar-QRLocalPython($Auth, [string]$NomeAcao, [string]$MetodoAuth) {
    if (-not $PythonExe) {
        Log-Ponto ("AutWebQR bloqueado: Python ausente metodo=" + $MetodoAuth + " acao=" + $NomeAcao)
        $script:MensagemBloqueioAuthQR = "Python nao encontrado para executar o AutWebQR. Registro bloqueado."
        return $false
    }

    $ScriptAuth = [string]$Auth.Script
    if ([string]::IsNullOrWhiteSpace($ScriptAuth)) {
        if ($MetodoAuth -eq "webauthn") {
            $ScriptAuth = Join-Path $Dir "AutWebQR_local\AutWebQR_local.py"
        } else {
            $ScriptAuth = Join-Path $Dir "AutWebQR_Cookie\AutWebQR_Cookie.py"
        }
    }

    if (-not (Test-Path $ScriptAuth)) {
        Log-Ponto ("AutWebQR bloqueado: script ausente metodo=" + $MetodoAuth + " acao=" + $NomeAcao + " script=" + $ScriptAuth)
        $script:MensagemBloqueioAuthQR = "AutWebQR nao encontrado. Registro bloqueado."
        return $false
    }

    $DbAuth = [string]$Auth.Banco
    if ([string]::IsNullOrWhiteSpace($DbAuth)) {
        if ($MetodoAuth -eq "webauthn") {
            $DbAuth = Join-Path $Dir "AutWebQR_local\dados\authqr_webauthn.db"
        } else {
            $DbAuth = Join-Path $Dir "AutWebQR_Cookie\dados\authqr.db"
        }
    }

    $Timeout = 60
    if ($Auth.TimeoutSegundos) { $Timeout = [int]$Auth.TimeoutSegundos }
    $Porta = 8787
    if ($Auth.Porta) { $Porta = [int]$Auth.Porta }

    $UsuarioAuth = $env:USERNAME
    if ($FuncRegistro) { $UsuarioAuth = [string]$FuncRegistro }

    $ArgsAuth = @(
        $ScriptAuth,
        "--auth",
        "--acao", $NomeAcao,
        "--usuario", $UsuarioAuth,
        "--computador", $env:COMPUTERNAME,
        "--db", $DbAuth,
        "--timeout", "$Timeout",
        "--port", "$Porta"
    )

    if ($Auth.PublicHost -and -not [string]::IsNullOrWhiteSpace([string]$Auth.PublicHost)) {
        $ArgsAuth += @("--public-host", [string]$Auth.PublicHost)
    }

    if ($MetodoAuth -eq "webauthn") {
        $TlsCert = ""
        if ($Auth.PSObject.Properties.Name -contains "TlsCert") { $TlsCert = [string]$Auth.TlsCert }
        if ([string]::IsNullOrWhiteSpace($TlsCert)) {
            $TlsCert = Join-Path $Dir "AutWebQR_local\tls\server.crt"
        }

        $TlsKey = ""
        if ($Auth.PSObject.Properties.Name -contains "TlsKey") { $TlsKey = [string]$Auth.TlsKey }
        if ([string]::IsNullOrWhiteSpace($TlsKey)) {
            $TlsKey = Join-Path $Dir "AutWebQR_local\tls\server.key"
        }

        if (-not (Test-Path $TlsCert) -or -not (Test-Path $TlsKey)) {
            Log-Ponto ("AutWebQR bloqueado: TLS ausente acao=" + $NomeAcao + " cert=" + $TlsCert + " key=" + $TlsKey)
            $script:MensagemBloqueioAuthQR = "Certificado TLS do AutWebQR_local nao encontrado. Registro bloqueado."
            return $false
        }

        $ArgsAuth += @("--tls-cert", $TlsCert, "--tls-key", $TlsKey)
    }

    Log-Ponto ("AutWebQR solicitando metodo=" + $MetodoAuth + " acao=" + $NomeAcao)
    $OutputAuthLinhas = & $PythonExe @ArgsAuth 2>&1
    $ExitCodeAuth = $LASTEXITCODE
    $OutputAuth = $OutputAuthLinhas | Out-String

    if ($ExitCodeAuth -eq 0) {
        Log-Ponto ("AutWebQR aprovado metodo=" + $MetodoAuth + " acao=" + $NomeAcao)
        return $true
    }

    Log-Ponto ("AutWebQR negado metodo=" + $MetodoAuth + " acao=" + $NomeAcao + " saida=" + $OutputAuth.Trim())
    $script:MensagemBloqueioAuthQR = "Autenticacao AutWebQR nao aprovada. Registro bloqueado."
    return $false
}

function Autorizar-QR([string]$NomeAcao) {
    $script:MensagemBloqueioAuthQR = ""

    if (-not $Config -or -not ($Config.PSObject.Properties.Name -contains "AutenticadorQR") -or -not $Config.AutenticadorQR) { return $true }

    $Auth = $Config.AutenticadorQR
    if (-not [bool]$Auth.Ativo) { return $true }
    if (-not (Test-AcaoProtegidaQR $Auth $NomeAcao)) { return $true }

    $MetodoAuth = Get-AuthQRMetodo $Auth
    switch ($MetodoAuth) {
        "server" {
            return (Autorizar-QRServerToken $Auth $NomeAcao)
        }
        "cookie" {
            return (Autorizar-QRLocalPython $Auth $NomeAcao "cookie")
        }
        "webauthn" {
            return (Autorizar-QRLocalPython $Auth $NomeAcao "webauthn")
        }
        default {
            Log-Ponto ("AutWebQR bloqueado: metodo desconhecido metodo=" + $MetodoAuth + " acao=" + $NomeAcao)
            $script:MensagemBloqueioAuthQR = "Metodo de autenticacao AutWebQR desconhecido: $MetodoAuth."
            return $false
        }
    }
}

function Inicializar-DB {
    $env:PY_DB = $DbPath
    Executar-Python @"
import sqlite3, os
conn = sqlite3.connect(os.environ["PY_DB"])
conn.execute("""CREATE TABLE IF NOT EXISTS ponto (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    data TEXT NOT NULL,
    usuario TEXT NOT NULL,
    computador TEXT NOT NULL,
    entrada TEXT,
    saida TEXT,
    horas_trabalhadas TEXT,
    almoco_inicio TEXT,
    almoco_fim TEXT,
    almoco_minutos INTEGER DEFAULT 0,
    almoco_valido INTEGER DEFAULT 0,
    UNIQUE(data, usuario)
)""")

# Migracao de bases antigas (sem colunas de almoco)
cols = {r[1] for r in conn.execute("PRAGMA table_info(ponto)").fetchall()}
if "almoco_inicio" not in cols:
    conn.execute("ALTER TABLE ponto ADD COLUMN almoco_inicio TEXT")
if "almoco_fim" not in cols:
    conn.execute("ALTER TABLE ponto ADD COLUMN almoco_fim TEXT")
if "almoco_minutos" not in cols:
    conn.execute("ALTER TABLE ponto ADD COLUMN almoco_minutos INTEGER DEFAULT 0")
if "almoco_valido" not in cols:
    conn.execute("ALTER TABLE ponto ADD COLUMN almoco_valido INTEGER DEFAULT 0")

conn.commit()
conn.close()
"@ | Out-Null
    Remove-Item env:PY_DB -ErrorAction SilentlyContinue
}

function Get-PendingLogoffFiles {
    $Arquivos = @()
    $Arquivos += @(Get-ChildItem -Path $Dir -Filter "pending_logoff_*.txt" -File -ErrorAction SilentlyContinue)
    if (Test-Path $PendingLegacyPath) {
        $Arquivos += @(Get-Item -LiteralPath $PendingLegacyPath -ErrorAction SilentlyContinue)
    }
    return @($Arquivos | Sort-Object -Property FullName -Unique)
}

function Processar-PendingLogoff {
    $Pendentes = @(Get-PendingLogoffFiles)
    if ($Pendentes.Count -eq 0) { return }

    foreach ($ArquivoPendente in $Pendentes) {
        try {
            $Linhas = [System.IO.File]::ReadAllLines($ArquivoPendente.FullName, [System.Text.UTF8Encoding]::new($false))
            $Dados = @{}
            foreach ($L in $Linhas) {
                $Parts = $L.Split("=", 2)
                if ($Parts.Count -eq 2) { $Dados[$Parts[0].Trim()] = $Parts[1].Trim() }
            }

            $PData = $Dados["DATA"]
            $PHoraSaida = $Dados["HORA_SAIDA"]
            $PUsuario = $Dados["USUARIO"]
            $PComputador = $Dados["COMPUTADOR"]
            if (-not $PData -or -not $PHoraSaida -or -not $PUsuario) {
                Log-Erro ("Pending invalido removido: " + $ArquivoPendente.Name)
                Remove-Item -LiteralPath $ArquivoPendente.FullName -Force -ErrorAction SilentlyContinue
                continue
            }

            $env:PY_DB = $DbPath
            $env:PY_DATA = $PData
            $env:PY_SAIDA = $PHoraSaida
            $env:PY_USER = $PUsuario
            $env:PY_PC = $PComputador

            Executar-Python @"
import sqlite3, os
from datetime import datetime, timedelta

db = os.environ["PY_DB"]
data = os.environ["PY_DATA"]
saida = os.environ["PY_SAIDA"]
usuario = os.environ["PY_USER"]
pc = os.environ.get("PY_PC") or ""

conn = sqlite3.connect(db)
row = conn.execute("SELECT entrada FROM ponto WHERE data=? AND usuario=? ORDER BY id DESC LIMIT 1", (data, usuario)).fetchone()
horas = "00:00:00"

if row and row[0]:
    try:
        entrada_dt = datetime.strptime(data + " " + row[0], "%d/%m/%Y %H:%M:%S")
        saida_dt = datetime.strptime(data + " " + saida, "%d/%m/%Y %H:%M:%S")
        if saida_dt < entrada_dt:
            saida_dt = saida_dt + timedelta(days=1)
        diff = saida_dt - entrada_dt
        total = int(diff.total_seconds())
        horas = f"{total//3600:02d}:{(total%3600)//60:02d}:{total%60:02d}"
    except Exception:
        pass

if row:
    conn.execute("UPDATE ponto SET computador=COALESCE(NULLIF(TRIM(computador),''), ?), saida=?, horas_trabalhadas=? WHERE id=(SELECT id FROM ponto WHERE data=? AND usuario=? ORDER BY id DESC LIMIT 1)", (pc, saida, horas, data, usuario))
else:
    conn.execute("INSERT OR IGNORE INTO ponto (data, usuario, computador, entrada, saida, horas_trabalhadas, almoco_minutos, almoco_valido) VALUES (?, ?, ?, '', ?, ?, 0, 0)", (data, usuario, pc, saida, horas))

conn.commit()
conn.close()
"@ | Out-Null

            Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue

            $Dt = [datetime]::ParseExact($PData, "dd/MM/yyyy", $null)
            $DiaSemana = $DiasSemanaPT[$Dt.DayOfWeek.ToString()]
            $LF = [char]10
            $Msg =
                "SAIDA REGISTRADA" + $LF + $LF +
                "Funcionario: " + $FuncNome + " (" + $FuncRegistro + ")" + $LF +
                "Computador: " + $PComputador + $LF +
                "Data: " + $PData + " (" + $DiaSemana + ")" + $LF +
                "Saida: " + $PHoraSaida

            if (Enviar-Telegram $Msg) {
                Remove-Item -LiteralPath $ArquivoPendente.FullName -Force -ErrorAction SilentlyContinue
                Log-Ponto ("Saida pendente processada e enviada: usuario=" + $PUsuario + " data=" + $PData + " hora=" + $PHoraSaida)
            } else {
                Log-Ponto ("Saida pendente processada, Telegram pendente: usuario=" + $PUsuario + " data=" + $PData + " hora=" + $PHoraSaida)
            }
        } catch {
            Log-Erro ("Erro pending_logoff (" + $ArquivoPendente.Name + "): " + $_.Exception.Message)
        }
    }
}

function Registrar-Entrada {
    $Agora = Get-Date
    $Data = $Agora.ToString("dd/MM/yyyy")
    $Hora = $Agora.ToString("HH:mm:ss")
    $Usuario = Get-UsuarioLogado
    $Computador = $env:COMPUTERNAME

    $env:PY_DB = $DbPath
    $env:PY_DATA = $Data
    $env:PY_USER = $Usuario
    $env:PY_PC = $Computador
    $env:PY_ENTRADA = $Hora

    Executar-Python @"
import sqlite3, os
conn = sqlite3.connect(os.environ["PY_DB"])
row = conn.execute(
    "SELECT id FROM ponto WHERE data=? AND usuario=? ORDER BY id DESC LIMIT 1",
    (os.environ["PY_DATA"], os.environ["PY_USER"])
).fetchone()

if not row:
    conn.execute("INSERT INTO ponto (data, usuario, computador, entrada, almoco_minutos, almoco_valido) VALUES (?, ?, ?, ?, 0, 0)", (
        os.environ["PY_DATA"],
        os.environ["PY_USER"],
        os.environ["PY_PC"],
        os.environ["PY_ENTRADA"]
    ))
else:
    conn.execute(
        "UPDATE ponto SET entrada=COALESCE(NULLIF(TRIM(entrada),''), ?) WHERE id=?",
        (os.environ["PY_ENTRADA"], row[0])
    )

conn.commit()
conn.close()
"@ | Out-Null

    Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue

    $DiaSemana = $DiasSemanaPT[$Agora.DayOfWeek.ToString()]
    $LF = [char]10
    $Msg =
        "ENTRADA REGISTRADA" + $LF + $LF +
        "Funcionario: " + $FuncNome + " (" + $FuncRegistro + ")" + $LF +
        "Computador: " + $Computador + $LF +
        "Data: " + $Data + " (" + $DiaSemana + ")" + $LF +
        "Entrada: " + $Hora

    $TelegramOk = Enviar-Telegram $Msg
    Log-Ponto ("Entrada registrada: usuario=" + $Usuario + " data=" + $Data + " hora=" + $Hora + " telegram=" + ($(if ($TelegramOk) { "OK" } else { "FALHA" })))
}

function Registrar-Saida {
    $Agora = Get-Date
    $Data = $Agora.ToString("dd/MM/yyyy")
    $Hora = $Agora.ToString("HH:mm:ss")
    $Usuario = Get-UsuarioLogado
    $Computador = $env:COMPUTERNAME

    $env:PY_DB = $DbPath
    $env:PY_DATA = $Data
    $env:PY_SAIDA = $Hora
    $env:PY_USER = $Usuario
    $env:PY_PC = $Computador

    $Resultado = Executar-Python @"
import sqlite3, os
from datetime import datetime, timedelta

db = os.environ["PY_DB"]
data = os.environ["PY_DATA"]
saida = os.environ["PY_SAIDA"]
usuario = os.environ["PY_USER"]
pc = os.environ.get("PY_PC") or ""

conn = sqlite3.connect(db)
row = conn.execute(
    "SELECT id, entrada FROM ponto WHERE data=? AND usuario=? AND TRIM(COALESCE(entrada,''))<>'' ORDER BY id DESC LIMIT 1",
    (data, usuario)
).fetchone()

if not row:
    conn.close()
    print("SEM_ENTRADA")
    raise SystemExit(0)

horas = "00:00:00"
try:
    entrada_dt = datetime.strptime(data + " " + row[1], "%d/%m/%Y %H:%M:%S")
    saida_dt = datetime.strptime(data + " " + saida, "%d/%m/%Y %H:%M:%S")
    if saida_dt < entrada_dt:
        saida_dt = saida_dt + timedelta(days=1)
    diff = saida_dt - entrada_dt
    total = int(diff.total_seconds())
    horas = f"{total//3600:02d}:{(total%3600)//60:02d}:{total%60:02d}"
except Exception:
    pass

conn.execute(
    "UPDATE ponto SET computador=COALESCE(NULLIF(TRIM(computador),''), ?), saida=?, horas_trabalhadas=? WHERE id=?",
    (pc, saida, horas, row[0])
)
conn.commit()
conn.close()
print(horas)
"@

    Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue

    $TotalHoras = (($Resultado | Out-String).Trim())
    if ($TotalHoras -eq "SEM_ENTRADA") {
        $MsgErro = "Nenhuma entrada registrada para hoje. Registre a entrada antes da saida."
        Log-Ponto ("Saida recusada sem entrada: usuario=" + $Usuario + " data=" + $Data)
        return $MsgErro
    }

    $DiaSemana = $DiasSemanaPT[$Agora.DayOfWeek.ToString()]
    $LF = [char]10
    $Msg =
        "SAIDA REGISTRADA" + $LF + $LF +
        "Funcionario: " + $FuncNome + " (" + $FuncRegistro + ")" + $LF +
        "Computador: " + $Computador + $LF +
        "Data: " + $Data + " (" + $DiaSemana + ")" + $LF +
        "Saida: " + $Hora + $LF +
        "Total trabalhado: " + $TotalHoras

    $TelegramOk = Enviar-Telegram $Msg
    Log-Ponto ("Saida registrada: usuario=" + $Usuario + " data=" + $Data + " hora=" + $Hora + " horas=" + $TotalHoras + " telegram=" + ($(if ($TelegramOk) { "OK" } else { "FALHA" })))
    return "Saida registrada com sucesso.`nTotal trabalhado: $TotalHoras"
}

function Registrar-AlmocoInicio {
    $Data = (Get-Date).ToString("dd/MM/yyyy")
    $Hora = (Get-Date).ToString("HH:mm:ss")
    $Usuario = Get-UsuarioLogado

    $env:PY_DB = $DbPath
    $env:PY_DATA = $Data
    $env:PY_USER = $Usuario
    $env:PY_HORA = $Hora

    $Resultado = Executar-Python @"
import sqlite3, os
conn = sqlite3.connect(os.environ["PY_DB"])
row = conn.execute(
    "SELECT id, entrada, almoco_inicio, almoco_fim FROM ponto WHERE data=? AND usuario=? AND TRIM(COALESCE(entrada,''))<>'' ORDER BY id DESC LIMIT 1",
    (os.environ["PY_DATA"], os.environ["PY_USER"])
).fetchone()
if not row:
    print("Registre a entrada antes de iniciar o almoco.")
elif row[2] and not row[3]:
    print(f"Almoco ja iniciado as {row[2]}.")
elif row[2] and row[3]:
    print("Almoco ja registrado hoje.")
else:
    conn.execute("UPDATE ponto SET almoco_inicio=?, almoco_fim=NULL, almoco_minutos=0, almoco_valido=0 WHERE id=?", (
        os.environ["PY_HORA"], row[0]
    ))
    conn.commit()
    print(f"Inicio do almoco registrado as {os.environ['PY_HORA']}.")
conn.close()
"@

    Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue
    $Texto = ($Resultado | Out-String).Trim()
    Log-Ponto ("Almoco inicio: usuario=" + $Usuario + " resultado=" + $Texto)
    $Texto
}

function Registrar-AlmocoFim {
    $Data = (Get-Date).ToString("dd/MM/yyyy")
    $Hora = (Get-Date).ToString("HH:mm:ss")
    $Usuario = Get-UsuarioLogado

    $env:PY_DB = $DbPath
    $env:PY_DATA = $Data
    $env:PY_USER = $Usuario
    $env:PY_HORA = $Hora
    $env:PY_ALMOCO_MINIMO = "$AlmocoMinimoMinutos"
    $env:PY_ALMOCO_MAXIMO = "$AlmocoMaximoMinutos"

    $Resultado = Executar-Python @"
import sqlite3, os
from datetime import datetime, timedelta

conn = sqlite3.connect(os.environ["PY_DB"])
row = conn.execute(
    "SELECT id, almoco_inicio, almoco_fim FROM ponto WHERE data=? AND usuario=? AND TRIM(COALESCE(entrada,''))<>'' ORDER BY id DESC LIMIT 1",
    (os.environ["PY_DATA"], os.environ["PY_USER"])
).fetchone()

if not row or not row[1]:
    print("Registre o inicio do almoco antes do retorno.")
elif row[2]:
    print(f"Retorno do almoco ja registrado as {row[2]}.")
else:
    ini = datetime.strptime(os.environ["PY_DATA"] + " " + row[1], "%d/%m/%Y %H:%M:%S")
    fim = datetime.strptime(os.environ["PY_DATA"] + " " + os.environ["PY_HORA"], "%d/%m/%Y %H:%M:%S")
    if fim < ini:
        fim = fim + timedelta(days=1)
    mins = int((fim - ini).total_seconds() // 60)
    minimo = int(os.environ.get("PY_ALMOCO_MINIMO") or "50")
    maximo = int(os.environ.get("PY_ALMOCO_MAXIMO") or "120")
    valido = 1 if mins >= minimo and (maximo <= 0 or mins <= maximo) else 0
    conn.execute("UPDATE ponto SET almoco_fim=?, almoco_minutos=?, almoco_valido=? WHERE id=?", (
        os.environ["PY_HORA"], mins, valido, row[0]
    ))
    conn.commit()
    if mins < minimo:
        tipo = "pausa curta"
    elif maximo > 0 and mins > maximo:
        tipo = "almoco longo"
    else:
        tipo = "almoco valido"
    print(f"Retorno do almoco registrado as {os.environ['PY_HORA']} ({mins} min, {tipo}).")

conn.close()
"@

    Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue
    $Texto = ($Resultado | Out-String).Trim()
    Log-Ponto ("Almoco fim: usuario=" + $Usuario + " resultado=" + $Texto)
    $Texto
}

function Gerar-RelatorioMensal {
    $MesRef = (Get-Date).AddMonths(-1).ToString("MM/yyyy")
    $NomePdf = "Relatorio_Ponto_$($MesRef -replace '/','-').pdf"
    $PdfLocal = Join-Path $env:TEMP $NomePdf
    $PdfBackup = Join-Path $BackupDir $NomePdf
    if (Test-Path $UltimoRelatorioPath) {
        $Ultimo = [System.IO.File]::ReadAllText($UltimoRelatorioPath, [System.Text.UTF8Encoding]::new($false)).Trim()
        if ($Ultimo -eq $MesRef -and ((Test-Path $PdfLocal) -or (Test-Path $PdfBackup))) { return }
    }

    try {
        $Mes = [int]$MesRef.Split("/")[0]
        $Ano = [int]$MesRef.Split("/")[1]
        $Usuario = Get-UsuarioLogado

        $env:PY_DB = $DbPath
        $env:PY_PDF = $PdfLocal
        $env:PY_MES = "$Mes"
        $env:PY_ANO = "$Ano"
        $env:PY_EMP = $EmpresaNome
        $env:PY_FUNC = $FuncNome
        $env:PY_REG = $FuncRegistro
        $env:PY_USER = $Usuario
        $env:PY_PC = $env:COMPUTERNAME
        $env:PY_WATERMARK = $MarcaDaguaPath
        $env:PY_HEADER_LOGO = $LogoCabecalhoPath
        $env:PY_CARGA_DIARIA_MINUTOS = "$CargaDiariaMinutos"
        $env:PY_ALMOCO_MINIMO = "$AlmocoMinimoMinutos"
        $env:PY_ALMOCO_MAXIMO = "$AlmocoMaximoMinutos"
        $env:PY_ENTRADA_PREVISTA = $EntradaPrevista
        $env:PY_SAIDA_PREVISTA = $SaidaPrevista
        $env:PY_TOLERANCIA_ENTRADA = "$ToleranciaEntradaMinutos"
        $env:PY_TOLERANCIA_SAIDA = "$ToleranciaSaidaMinutos"
        $env:PY_DIAS_UTEIS = ($DiasUteis -join ",")

        Executar-Python @"
import sqlite3, os, calendar
from datetime import date, datetime, timedelta
from fpdf import FPDF
from PIL import Image, ImageOps

def s(v):
    txt = "" if v is None else str(v)
    return txt.encode("latin-1", "replace").decode("latin-1")

db = os.environ["PY_DB"]
pdf_path = os.environ["PY_PDF"]
mes = int(os.environ["PY_MES"])
ano = int(os.environ["PY_ANO"])
emp = os.environ.get("PY_EMP", "")
func = os.environ.get("PY_FUNC", "")
reg = os.environ.get("PY_REG", "")
usuario = os.environ.get("PY_USER", "")
computador = os.environ.get("PY_PC", "")
watermark_path = os.environ.get("PY_WATERMARK", "")
header_logo_path = os.environ.get("PY_HEADER_LOGO", "")
carga_diaria_minutos = int(os.environ.get("PY_CARGA_DIARIA_MINUTOS") or "480")
almoco_minimo = int(os.environ.get("PY_ALMOCO_MINIMO") or "50")
almoco_maximo = int(os.environ.get("PY_ALMOCO_MAXIMO") or "120")
entrada_prevista = os.environ.get("PY_ENTRADA_PREVISTA", "08:00")
saida_prevista = os.environ.get("PY_SAIDA_PREVISTA", "17:00")
tol_entrada = int(os.environ.get("PY_TOLERANCIA_ENTRADA") or "10")
tol_saida = int(os.environ.get("PY_TOLERANCIA_SAIDA") or "10")
dias_uteis_cfg = {x.strip() for x in (os.environ.get("PY_DIAS_UTEIS") or "Monday,Tuesday,Wednesday,Thursday,Friday").split(",") if x.strip()}

def parse_hm(v, fallback):
    try:
        parts = str(v or fallback).split(":")
        return int(parts[0]) * 60 + int(parts[1])
    except Exception:
        parts = fallback.split(":")
        return int(parts[0]) * 60 + int(parts[1])

entrada_prev_min = parse_hm(entrada_prevista, "08:00")
saida_prev_min = parse_hm(saida_prevista, "17:00")

conn = sqlite3.connect(db)
conn.row_factory = sqlite3.Row
rows = conn.execute(
    "SELECT * FROM ponto WHERE usuario=? AND CAST(substr(data,4,2) AS INTEGER)=? AND CAST(substr(data,7,4) AS INTEGER)=? ORDER BY data",
    (usuario, mes, ano)
).fetchall()
conn.close()

regs = {r["data"]: dict(r) for r in rows}
dias_pt = ["seg","ter","qua","qui","sex","sab","dom"]
dias_en = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
linhas = []
dias_trab = 0
faltas = 0
total_liq = 0
dias_previstos = 0
total_esperado = 0

for d in range(1, calendar.monthrange(ano, mes)[1] + 1):
    ds = f"{d:02d}/{mes:02d}/{ano}"
    dt = date(ano, mes, d)
    util = dias_en[dt.weekday()] in dias_uteis_cfg
    dia_nome = dias_pt[dt.weekday()]
    if util:
        dias_previstos += 1
        total_esperado += carga_diaria_minutos * 60

    if ds in regs:
        r = regs[ds]
        en = r.get("entrada") or "--:--:--"
        sa = r.get("saida") or "--:--:--"
        ai = r.get("almoco_inicio") or "--:--:--"
        af = r.get("almoco_fim") or "--:--:--"
        am = int(r.get("almoco_minutos") or 0)
        av = int(r.get("almoco_valido") or 0)
        bruto = "00:00:00"
        liquido = "00:00:00"
        status_codes = []
        alert_cols = set()

        if en != "--:--:--" and sa != "--:--:--":
            t_en = datetime.strptime(ds + " " + en, "%d/%m/%Y %H:%M:%S")
            t_sa = datetime.strptime(ds + " " + sa, "%d/%m/%Y %H:%M:%S")
            if t_sa < t_en:
                t_sa += timedelta(days=1)
            bruto_td = t_sa - t_en
            liq_td = bruto_td
            if am > 0:
                liq_td = bruto_td - timedelta(minutes=am)
                if liq_td.total_seconds() < 0:
                    liq_td = timedelta()
            if am > 0 and am < almoco_minimo:
                status_codes.append("AC")
                alert_cols.add(6)
            elif am > 0 and almoco_maximo > 0 and am > almoco_maximo:
                status_codes.append("AL")
                alert_cols.add(6)
            entrada_min = t_en.hour * 60 + t_en.minute
            saida_min = t_sa.hour * 60 + t_sa.minute
            if entrada_min < entrada_prev_min - tol_entrada:
                status_codes.append("EA")
                alert_cols.add(2)
            elif entrada_min > entrada_prev_min + tol_entrada:
                status_codes.append("AT")
                alert_cols.add(2)
            if saida_min < saida_prev_min - tol_saida:
                status_codes.append("SA")
                alert_cols.add(5)
            elif saida_min > saida_prev_min + tol_saida:
                status_codes.append("SH")
                alert_cols.add(5)
            btot = int(bruto_td.total_seconds())
            ltot = int(liq_td.total_seconds())
            bruto = f"{btot//3600:02d}:{(btot%3600)//60:02d}:{btot%60:02d}"
            liquido = f"{ltot//3600:02d}:{(ltot%3600)//60:02d}:{ltot%60:02d}"
            total_liq += ltot
            dias_trab += 1
            status = "/".join(status_codes) if status_codes else "OK"
        elif en != "--:--:--" and sa == "--:--:--":
            status = "SS"
            alert_cols = {5}
            dias_trab += 1
        else:
            status = "INCOMPLETO"
            alert_cols = set()
    else:
        if not util:
            continue
        en = sa = ai = af = "--:--:--"
        am = 0
        av = 0
        bruto = "00:00:00"
        liquido = "00:00:00"
        status = "FALTA"
        alert_cols = {2, 5}
        faltas += 1

    linhas.append({
        "data": ds, "dia": dia_nome, "entrada": en, "alm_ini": ai, "alm_fim": af, "saida": sa,
        "alm_min": am, "alm_val": "SIM" if av == 1 else "NAO", "bruta": bruto, "liq": liquido, "status": status,
        "alert_cols": list(alert_cols)
    })

tot_h = total_liq // 3600
tot_m = (total_liq % 3600) // 60
total_horas = f"{tot_h:02d}:{tot_m:02d}:00"
esp_h = total_esperado // 3600
esp_m = (total_esperado % 3600) // 60
total_esperado_horas = f"{esp_h:02d}:{esp_m:02d}:00"
saldo = total_liq - total_esperado
saldo_sinal = "-" if saldo < 0 else "+"
saldo_abs = abs(saldo)
saldo_horas = f"{saldo_sinal}{saldo_abs//3600:02d}:{(saldo_abs%3600)//60:02d}:00"
emissao = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
mes_ref = f"{mes:02d}/{ano}"

media_diaria = "00:00"
if dias_trab > 0:
    md = int(total_liq / dias_trab)
    media_diaria = f"{md//3600:02d}:{(md%3600)//60:02d}"

pdf = FPDF(orientation="P", unit="mm", format="A4")
pdf.set_margins(10, 15, 10)
pdf.set_auto_page_break(auto=False)
pdf.add_page()

headers = ["Data", "Dia", "Entrada", "Alm. Ini", "Alm. Fim", "Saida", "Alm", "Brutas", "Liquidas", "Status"]
widths  = [20, 10, 18, 18, 18, 18, 14, 19, 19, 23]
table_width = sum(widths)
table_x = (210 - table_width) / 2

pdf.set_fill_color(255, 255, 255)
pdf.rect(table_x, 15, table_width, 30, "F")
logo_x = table_x
header_text_x = table_x
header_text_width = table_width
if header_logo_path and os.path.isfile(header_logo_path):
    pdf.image(header_logo_path, x=logo_x, y=15, h=30)
pdf.set_text_color(20, 20, 20)
pdf.set_xy(header_text_x, 21)
pdf.set_font("Arial", "B", 15)
pdf.cell(header_text_width, 7, s(emp.upper()), 0, 1, "C")
pdf.set_x(header_text_x)
pdf.set_font("Arial", "", 9)
pdf.cell(header_text_width, 5, s(f"ESPELHO DE PONTO ELETRONICO | Periodo: {mes_ref}"), 0, 1, "C")
pdf.set_draw_color(215, 221, 227)
pdf.set_line_width(0.2)
pdf.line(table_x, 46.5, table_x + table_width, 46.5)
pdf.set_y(50)

pdf.set_text_color(0, 0, 0)
pdf.set_x(table_x)
pdf.set_font("Arial", "B", 8)
pdf.cell(22, 4, s("Funcionario:"), 0, 0, "L")
pdf.set_font("Arial", "", 8)
pdf.cell(78, 4, s(func), 0, 0, "L")
pdf.set_font("Arial", "B", 8)
pdf.cell(18, 4, s("Registro ID:"), 0, 0, "L")
pdf.set_font("Arial", "", 8)
pdf.cell(0, 4, s(reg), 0, 1, "L")

pdf.ln(1)

pdf.set_x(table_x)
pdf.set_font("Arial", "B", 8)
pdf.set_text_color(44, 62, 80)
pdf.cell(0, 4, s("REGISTRO DIARIO"), 0, 1, "L")

table_top = pdf.get_y()
page_bottom = 272
reserve_bottom = 28
n_rows = max(1, len(linhas))
header_h = 4.5
row_h = (page_bottom - reserve_bottom - table_top - header_h) / n_rows
row_h = max(4.2, min(6.0, row_h))
font_header = max(5.0, min(7.0, row_h * 1.15))
font_body = max(4.6, min(6.8, row_h * 1.08))

pdf.set_font("Arial", "B", font_header)
pdf.set_fill_color(46, 117, 182)
pdf.set_text_color(255, 255, 255)
pdf.set_x(table_x)
for i in range(len(headers)):
    pdf.cell(widths[i], header_h, s(headers[i]), 0, 0, "C", True)
pdf.ln()

pdf.set_font("Arial", "", font_body)
for idx, r in enumerate(linhas):
    status = r["status"]
    if status == "FALTA":
        fill = (253, 247, 247)
        status_color = (192, 57, 43)
        status_text = "FALTA"
    elif status == "SS":
        fill = (255, 251, 239)
        status_color = (183, 121, 31)
        status_text = "SS"
    elif status != "OK" and status != "INCOMPLETO":
        fill = (255, 251, 239)
        status_color = (183, 121, 31)
        status_text = status
    else:
        fill = (248, 250, 252) if idx % 2 == 0 else (255, 255, 255)
        status_color = (39, 174, 96)
        status_text = status

    row_y = pdf.get_y()
    pdf.set_x(table_x)
    pdf.set_fill_color(*fill)
    valores = [
        r["data"], r["dia"], r["entrada"], r["alm_ini"], r["alm_fim"], r["saida"],
        str(r["alm_min"]), r["bruta"], r["liq"], status_text
    ]
    alert_cols = set(r.get("alert_cols", []))
    for i in range(len(valores)):
        if i in alert_cols:
            pdf.set_text_color(192, 57, 43)
        elif i == 9:
            pdf.set_text_color(*status_color)
        else:
            pdf.set_text_color(0, 0, 0)
        pdf.cell(widths[i], row_h, s(valores[i]), 0, 0, "C", True)
    pdf.ln()
    pdf.set_draw_color(229, 233, 238)
    pdf.set_line_width(0.12)
    pdf.line(table_x, row_y + row_h, table_x + table_width, row_y + row_h)

# Marca d'agua opcional sobre a tabela, com baixa opacidade.
watermark_temp = ""
if watermark_path and os.path.isfile(watermark_path):
    try:
        logo = Image.open(watermark_path).convert("RGBA")
        alpha = ImageOps.invert(ImageOps.grayscale(logo))
        alpha = alpha.point(lambda p: 0 if p < 12 else min(24, int(p * 0.16)))
        bbox = alpha.getbbox()
        if bbox:
            logo = logo.crop(bbox)
            alpha = alpha.crop(bbox)
        logo.putalpha(alpha)
        watermark_temp = pdf_path + ".watermark.png"
        logo.save(watermark_temp)
        pdf.image(watermark_temp, x=16, y=78, w=178)
    except Exception:
        watermark_temp = ""

line_w = 70
left_x = 20
right_x = 120
line_y = 252
pdf.set_draw_color(120, 128, 136)
pdf.set_line_width(0.2)
pdf.line(left_x, line_y, left_x + line_w, line_y)
pdf.line(right_x, line_y, right_x + line_w, line_y)
pdf.set_font("Arial", "", 7)
pdf.set_text_color(0, 0, 0)
pdf.set_xy(left_x, line_y + 1.5)
pdf.cell(line_w, 4, s("Assinatura do Funcionario"), 0, 0, "C")
pdf.set_xy(right_x, line_y + 1.5)
pdf.cell(line_w, 4, s("Recursos Humanos"), 0, 0, "C")

summary_y = 263
pdf.set_y(summary_y)
pdf.set_x(table_x)
pdf.set_font("Arial", "B", 7)
pdf.set_text_color(44, 62, 80)
pdf.cell(table_width, 4, s(f"Resumo: {dias_trab} trab. | {faltas} falta(s) | Liquido: {total_horas} | Esperado: {total_esperado_horas} | Saldo: {saldo_horas}"), 0, 1, "L")
pdf.set_x(table_x)
pdf.set_font("Arial", "B", 6)
pdf.set_text_color(70, 70, 70)
pdf.cell(table_width, 3, s("Legenda:"), 0, 1, "L")
pdf.set_x(table_x)
pdf.set_font("Arial", "", 6)
pdf.cell(table_width, 3, s("OK = Dentro dos parametros | EA = Entrada antecipada | AT = Entrada em atraso | SA = Saida antecipada"), 0, 1, "L")
pdf.set_x(table_x)
pdf.cell(table_width, 3, s("SH = Saida apos horario | AC = Almoco curto | AL = Almoco longo | SS = Sem saida | FALTA = Nenhum registro"), 0, 1, "L")

pdf.set_draw_color(215, 221, 227)
pdf.set_line_width(0.15)
pdf.line(table_x, 287, table_x + table_width, 287)
pdf.set_xy(table_x, 288)
pdf.set_font("Arial", "", 6)
pdf.set_text_color(110, 118, 126)
pdf.cell(table_width, 3, s(f"Relatorio gerado em {emissao} terminal {computador} | SisPonto v10.1 Desenvolvido por CFGeletronics"), 0, 0, "C")

pdf.output(pdf_path)
if watermark_temp and os.path.isfile(watermark_temp):
    os.remove(watermark_temp)
"@ | Out-Null

        Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue

        if (-not (Test-Path $PdfLocal)) {
            Log-Erro ("Relatorio nao gerado para " + $MesRef + " (arquivo PDF ausente).")
            return
        }
        Copy-Item -Path $PdfLocal -Destination $PdfBackup -Force

        $LocalMsg = "Backup local: $PdfBackup"
        $RaizOneDrive = Get-OneDriveLocal
        if ($RaizOneDrive) {
            try {
                if ($OneDriveSub -match "^[A-Za-z]:\\") { $OneDriveSub = Split-Path $OneDriveSub -Leaf }
                $DestinoOD = Join-Path $RaizOneDrive $OneDriveSub
                if (-not (Test-Path $DestinoOD)) { New-Item -ItemType Directory -Path $DestinoOD -Force | Out-Null }
                Copy-Item -Path $PdfLocal -Destination (Join-Path $DestinoOD $NomePdf) -Force
                $LocalMsg = "OneDrive\$OneDriveSub\$NomePdf"
            } catch {
                Log-Erro ("Erro ao copiar OneDrive: " + $_.Exception.Message)
            }
        }

        $LF = [char]10
        $Msg = "RELATORIO MENSAL DISPONIVEL" + $LF + $LF +
               "Empresa: " + $EmpresaNome + $LF +
               "Funcionario: " + $FuncNome + " (" + $FuncRegistro + ")" + $LF +
               "Periodo: " + $MesRef + $LF +
               "Arquivo: " + $NomePdf + $LF +
               "Local: " + $LocalMsg
        $TelegramOk = Enviar-Telegram $Msg

        [System.IO.File]::WriteAllText($UltimoRelatorioPath, $MesRef, [System.Text.UTF8Encoding]::new($false))
        Log-Ponto ("Relatorio mensal gerado: periodo=" + $MesRef + " arquivo=" + $NomePdf + " telegram=" + ($(if ($TelegramOk) { "OK" } else { "FALHA" })))
        Remove-Item -LiteralPath $PdfLocal -Force -ErrorAction SilentlyContinue
    } catch {
        Log-Erro ("Erro relatorio: " + $_.Exception.Message)
        Remove-Item -LiteralPath $PdfLocal -Force -ErrorAction SilentlyContinue
    }
}

try {
    if (-not (Autorizar-QR $Acao)) {
        if (-not [string]::IsNullOrWhiteSpace($script:MensagemBloqueioAuthQR)) {
            Write-Output $script:MensagemBloqueioAuthQR
        }
        exit 1
    }

    Inicializar-DB

    switch ($Acao.ToLowerInvariant()) {
        "entrada"       { Registrar-Entrada; Gerar-RelatorioMensal; exit 0 }
        "saida"         { Write-Output (Registrar-Saida); exit 0 }
        "almoco_inicio" { Write-Output (Registrar-AlmocoInicio); exit 0 }
        "almoco_fim"    { Write-Output (Registrar-AlmocoFim); exit 0 }
        "processar_pending" { Processar-PendingLogoff; exit 0 }
        default {
            Registrar-Entrada
            Gerar-RelatorioMensal
            exit 0
        }
    }
} catch {
    Log-Erro ("Erro geral na acao '" + $Acao + "': " + $_.Exception.Message)
    Write-Output "Erro interno no processamento. Verifique logs_erro.txt."
    exit 1
}
'@ | Out-File (Join-Path $AppDir "ponto_entrada.ps1") -Encoding UTF8 -Force

# -----------------------------
# wrappers dos atalhos
# -----------------------------
@'
param(
    [string]$Acao,
    [string]$MensagemPadrao = "Acao processada com sucesso."
)

$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
$DadosDir = Join-Path $BaseDir "Dados"
$PontoScript = Join-Path $AppDir "ponto_entrada.ps1"
$PS = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$Title = "Sistema de Ponto"
$LogPath = Join-Path $DadosDir "ponto.log"

function Popup-SisPonto($Mensagem, [int]$Icone = 64) {
    $null = (New-Object -ComObject WScript.Shell).Popup($Mensagem, 5, $Title, $Icone)
}

try {
    if (-not (Test-Path $DadosDir)) { New-Item -ItemType Directory -Path $DadosDir -Force | Out-Null }
    $output = & $PS -NoProfile -ExecutionPolicy Bypass -File $PontoScript -Acao $Acao 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    $msg = $output.Trim()
    if ([string]::IsNullOrWhiteSpace($msg)) { $msg = $MensagemPadrao }

    if ($exitCode -eq 0) {
        Popup-SisPonto $msg 64
    } else {
        Popup-SisPonto $msg 48
    }
} catch {
    try {
        "[" + (Get-Date).ToString("dd/MM/yyyy HH:mm:ss") + "] Wrapper erro acao=" + $Acao + ": " + $_.Exception.Message |
            Out-File $LogPath -Append -Encoding UTF8
    } catch {}
    Popup-SisPonto "Erro ao processar a acao. Verifique ponto.log/logs_erro.txt." 48
}
'@ | Out-File (Join-Path $AppDir "sisponto_wrapper.ps1") -Encoding UTF8 -Force

@'
$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
& (Join-Path $AppDir "sisponto_wrapper.ps1") -Acao "entrada" -MensagemPadrao "Entrada registrada com sucesso."
'@ | Out-File (Join-Path $AppDir "entrada.ps1") -Encoding UTF8 -Force

@'
$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
& (Join-Path $AppDir "sisponto_wrapper.ps1") -Acao "saida" -MensagemPadrao "Saida registrada com sucesso."
'@ | Out-File (Join-Path $AppDir "saida.ps1") -Encoding UTF8 -Force

@'
$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
& (Join-Path $AppDir "sisponto_wrapper.ps1") -Acao "almoco_inicio" -MensagemPadrao "Inicio de almoco registrado com sucesso."
'@ | Out-File (Join-Path $AppDir "almoco_inicio.ps1") -Encoding UTF8 -Force

@'
$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
& (Join-Path $AppDir "sisponto_wrapper.ps1") -Acao "almoco_fim" -MensagemPadrao "Retorno de almoco registrado com sucesso."
'@ | Out-File (Join-Path $AppDir "almoco_fim.ps1") -Encoding UTF8 -Force

@'
$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
$DadosDir = Join-Path $BaseDir "Dados"
$ConfigPath = Join-Path $AppDir "config.json"
$DbPath = Join-Path $DadosDir "ponto.db"
$HtmlPath = Join-Path $DadosDir "consulta_ponto_mes.html"
$LogPath = Join-Path $DadosDir "ponto.log"
$Title = "Sistema de Ponto"

function Popup-SisPonto($Mensagem, [int]$Icone = 64) {
    $null = (New-Object -ComObject WScript.Shell).Popup($Mensagem, 5, $Title, $Icone)
}

function Log-Consulta($Mensagem) {
    try {
        "[" + (Get-Date).ToString("dd/MM/yyyy HH:mm:ss") + "] " + $Mensagem |
            Out-File $LogPath -Append -Encoding UTF8
    } catch {}
}

function Get-PythonExe {
    $Candidatos = @(
        "C:\Program Files\Python311\python.exe",
        "C:\Program Files\Python312\python.exe",
        "C:\Program Files\Python310\python.exe",
        "C:\Program Files\Python39\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python311\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python310\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python39\python.exe"
    )
    foreach ($C in $Candidatos) { if ($C -and (Test-Path $C)) { return $C } }
    $Achado = Get-ChildItem "C:\Program Files\Python*\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    if ($Achado) { return $Achado }
    $Achado = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python*\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    if ($Achado) { return $Achado }
    $Py = Get-Command python -ErrorAction SilentlyContinue
    if ($Py -and (Test-Path $Py.Source) -and ($Py.Source -notlike "*WindowsApps*")) { return $Py.Source }
    return $null
}

function Get-UsuarioLogado {
    try {
        $Proc = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction SilentlyContinue
        if ($Proc) {
            $Owner = Invoke-CimMethod -InputObject ($Proc | Select-Object -First 1) -MethodName GetOwner -ErrorAction SilentlyContinue
            if ($Owner.User) { return $Owner.User }
        }
    } catch {}
    return $env:USERNAME
}

try {
    if (-not (Test-Path $DadosDir)) { New-Item -ItemType Directory -Path $DadosDir -Force | Out-Null }
    if (-not (Test-Path $ConfigPath)) {
        Popup-SisPonto "Configuração do SisPonto nao encontrada." 48
        exit 1
    }
    if (-not (Test-Path $DbPath)) {
        Popup-SisPonto "Banco de ponto ainda nao encontrado. Registre uma entrada primeiro." 48
        exit 1
    }

    $PythonExe = Get-PythonExe
    if (-not $PythonExe) {
        Popup-SisPonto "Python nao encontrado para consultar o banco." 48
        exit 1
    }

    $ConfigRaw = [System.IO.File]::ReadAllText($ConfigPath, [System.Text.UTF8Encoding]::new($false))
    $Config = $ConfigRaw | ConvertFrom-Json
    $UsuarioDb = Get-UsuarioLogado
    $Agora = Get-Date

    $env:PY_DB = $DbPath
    $env:PY_HTML = $HtmlPath
    $env:PY_MES = $Agora.ToString("MM")
    $env:PY_ANO = $Agora.ToString("yyyy")
    $env:PY_USUARIO = $UsuarioDb
    $env:PY_EMPRESA = [string]$Config.Empresa.Nome
    $env:PY_FUNCIONARIO = [string]$Config.Funcionario.Nome
    $env:PY_REGISTRO = [string]$Config.Funcionario.Registro
    $env:PY_COMPUTADOR = $env:COMPUTERNAME

    $PyScript = @"
import calendar
import html
import os
import sqlite3
from datetime import datetime

db = os.environ["PY_DB"]
out = os.environ["PY_HTML"]
mes = int(os.environ["PY_MES"])
ano = int(os.environ["PY_ANO"])
usuario = os.environ.get("PY_USUARIO", "")
empresa = os.environ.get("PY_EMPRESA", "")
funcionario = os.environ.get("PY_FUNCIONARIO", "")
registro = os.environ.get("PY_REGISTRO", "")
computador = os.environ.get("PY_COMPUTADOR", "")

def esc(v):
    return html.escape("" if v is None else str(v))

conn = sqlite3.connect(db)
conn.row_factory = sqlite3.Row
rows = conn.execute(
    """
    SELECT *
    FROM ponto
    WHERE usuario=?
      AND CAST(substr(data,4,2) AS INTEGER)=?
      AND CAST(substr(data,7,4) AS INTEGER)=?
    ORDER BY substr(data,7,4), substr(data,4,2), substr(data,1,2)
    """,
    (usuario, mes, ano),
).fetchall()
conn.close()

regs = {r["data"]: dict(r) for r in rows}
dias_pt = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sab", "Dom"]
linhas = []
com_registro = 0
sem_saida = 0

for dia in range(1, calendar.monthrange(ano, mes)[1] + 1):
    data = f"{dia:02d}/{mes:02d}/{ano}"
    weekday = dias_pt[datetime(ano, mes, dia).weekday()]
    r = regs.get(data)
    if r:
        entrada = r.get("entrada") or "--:--:--"
        alm_ini = r.get("almoco_inicio") or "--:--:--"
        alm_fim = r.get("almoco_fim") or "--:--:--"
        saida = r.get("saida") or "--:--:--"
        horas = r.get("horas_trabalhadas") or "00:00:00"
        status = "OK"
        cls = "ok"
        com_registro += 1
        if entrada != "--:--:--" and saida == "--:--:--":
            status = "Sem saida"
            cls = "warn"
            sem_saida += 1
        elif entrada == "--:--:--" and saida != "--:--:--":
            status = "Sem entrada"
            cls = "warn"
    else:
        entrada = alm_ini = alm_fim = saida = "--:--:--"
        horas = "00:00:00"
        status = "Sem registro"
        cls = "empty"

    linhas.append(
        f"<tr class='{cls}'><td>{esc(data)}</td><td>{esc(weekday)}</td>"
        f"<td>{esc(entrada)}</td><td>{esc(alm_ini)}</td><td>{esc(alm_fim)}</td>"
        f"<td>{esc(saida)}</td><td>{esc(horas)}</td><td>{esc(status)}</td></tr>"
    )

emitido = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
periodo = f"{mes:02d}/{ano}"
doc = f"""<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Consulta de Ponto - {esc(periodo)}</title>
  <style>
    * {{ box-sizing: border-box; }}
    body {{ font-family: "Segoe UI", Arial, sans-serif; margin: 0; color: #1f2933; background: #f4f6f8; }}
    header {{ background: #1f2933; color: #fff; padding: 22px 28px; }}
    h1 {{ margin: 0 0 6px; font-size: 22px; }}
    .meta {{ color: #d9e2ec; font-size: 13px; line-height: 1.5; }}
    main {{ padding: 22px 28px; }}
    .summary {{ display: flex; flex-wrap: wrap; gap: 10px; margin-bottom: 16px; }}
    .pill {{ background: #fff; border: 1px solid #d9e2ec; border-radius: 6px; padding: 9px 12px; font-size: 13px; }}
    table {{ width: 100%; border-collapse: collapse; background: #fff; border: 1px solid #d9e2ec; }}
    th, td {{ padding: 9px 10px; border-bottom: 1px solid #e6ebf0; text-align: center; font-size: 13px; }}
    th {{ background: #e9eef3; font-weight: 700; color: #243447; }}
    td:first-child, th:first-child {{ text-align: left; }}
    tr.ok td:last-child {{ color: #176b3a; font-weight: 700; }}
    tr.warn td:last-child {{ color: #9a5b13; font-weight: 700; }}
    tr.empty {{ color: #697586; background: #fafbfc; }}
    footer {{ color: #697586; font-size: 12px; margin-top: 14px; }}
    @media print {{ body {{ background: #fff; }} header {{ color: #111; background: #fff; border-bottom: 1px solid #ccc; }} main {{ padding: 12px 0; }} }}
  </style>
</head>
<body>
  <header>
    <h1>Consulta mensal de ponto</h1>
    <div class="meta">
      Empresa: {esc(empresa)}<br>
      Funcionario: {esc(funcionario)} ({esc(registro)})<br>
      Usuario Windows: {esc(usuario)} | Computador: {esc(computador)} | Periodo: {esc(periodo)}
    </div>
  </header>
  <main>
    <div class="summary">
      <div class="pill">Dias com registro: <strong>{com_registro}</strong></div>
      <div class="pill">Dias sem saida: <strong>{sem_saida}</strong></div>
      <div class="pill">Emitido em: <strong>{esc(emitido)}</strong></div>
    </div>
    <table>
      <thead>
        <tr>
          <th>Data</th><th>Dia</th><th>Entrada</th><th>Alm. inicio</th><th>Alm. fim</th><th>Saida</th><th>Horas</th><th>Status</th>
        </tr>
      </thead>
      <tbody>
        {''.join(linhas)}
      </tbody>
    </table>
    <footer>Consulta local somente leitura. A marcacao oficial permanece no banco SQLite e no relatorio mensal.</footer>
  </main>
</body>
</html>"""

with open(out, "w", encoding="utf-8") as f:
    f.write(doc)
"@

    $Temp = Join-Path $env:TEMP ("consulta_ponto_" + [guid]::NewGuid().ToString() + ".py")
    $PyScript | Out-File $Temp -Encoding UTF8
    $Resultado = & $PythonExe $Temp 2>&1
    $ExitCode = $LASTEXITCODE
    Remove-Item $Temp -Force -ErrorAction SilentlyContinue
    Get-ChildItem env:PY_* | Remove-Item -ErrorAction SilentlyContinue

    if ($ExitCode -ne 0 -or -not (Test-Path $HtmlPath)) {
        Log-Consulta ("Consulta mensal falhou: " + (($Resultado | Out-String).Trim()))
        Popup-SisPonto "Nao foi possivel gerar a consulta mensal. Verifique ponto.log." 48
        exit 1
    }

    Start-Process -FilePath $HtmlPath
    Log-Consulta ("Consulta mensal aberta: usuario=" + $UsuarioDb + " arquivo=" + $HtmlPath)
    Popup-SisPonto "Consulta mensal aberta no navegador." 64
} catch {
    Log-Consulta ("Consulta mensal erro: " + $_.Exception.Message)
    Popup-SisPonto "Erro ao abrir consulta mensal. Verifique ponto.log." 48
    exit 1
}
'@ | Out-File (Join-Path $AppDir "consulta_ponto.ps1") -Encoding UTF8 -Force

@'
$BaseDir = "C:\ProgramData\WinServices"
$AppDir = Join-Path $BaseDir "App"
$Desktop = "$env:PUBLIC\Desktop"
$PS = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$Wsh = New-Object -ComObject WScript.Shell

function New-Atalho {
    param([string]$Nome, [string]$ScriptPath, [string]$IconPath)
    $Lnk = Join-Path $Desktop ($Nome + ".lnk")
    $S = $Wsh.CreateShortcut($Lnk)
    $S.TargetPath = $PS
    $S.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`""
    $S.WorkingDirectory = $AppDir
    if (Test-Path $IconPath) {
        $S.IconLocation = $IconPath
    } else {
        $S.IconLocation = "$env:WINDIR\System32\shell32.dll,44"
    }
    $S.Save()
}

New-Atalho -Nome "Registrar Entrada" -ScriptPath (Join-Path $AppDir "entrada.ps1") -IconPath (Join-Path $AppDir "entrada.ico")
New-Atalho -Nome "Registrar Saida" -ScriptPath (Join-Path $AppDir "saida.ps1") -IconPath (Join-Path $AppDir "saida.ico")
New-Atalho -Nome "Iniciar Almoco" -ScriptPath (Join-Path $AppDir "almoco_inicio.ps1") -IconPath (Join-Path $AppDir "almoco_inicio.ico")
New-Atalho -Nome "Retorno Almoco" -ScriptPath (Join-Path $AppDir "almoco_fim.ps1") -IconPath (Join-Path $AppDir "almoco_fim.ico")
New-Atalho -Nome "Consultar Ponto" -ScriptPath (Join-Path $AppDir "consulta_ponto.ps1") -IconPath (Join-Path $AppDir "consulta.ico")
'@ | Out-File (Join-Path $AppDir "criar_atalhos_ponto.ps1") -Encoding UTF8 -Force

# -----------------------------
# Python + fpdf2
# -----------------------------
Write-Host "[1/4] Verificando Python..." -ForegroundColor Yellow

$PyCmd = Get-Command python -ErrorAction SilentlyContinue
$PyOk = $PyCmd -and (Test-Path $PyCmd.Source) -and ($PyCmd.Source -notlike "*WindowsApps*")
$PyLauncherCmd = Get-Command py -ErrorAction SilentlyContinue
if (-not $PyOk -and $PyLauncherCmd) {
    $PyVersionCheck = & $PyLauncherCmd.Source -3 -c "import sys; print(sys.executable)" 2>$null
    if ($LASTEXITCODE -eq 0 -and $PyVersionCheck) { $PyOk = $true }
}
if (-not $PyOk) {
    $PythonInstallerEncontrado = Get-PythonInstallerOffline
    if (-not $PythonInstallerEncontrado) {
        Write-Host "ERRO: Python nao esta instalado e o instalador offline nao foi encontrado." -ForegroundColor Red
        Write-Host "Coloque python-3.11.9-amd64.exe em uma destas opcoes:" -ForegroundColor Yellow
        Write-Host "  $Requisitos"
        Write-Host "  $PSScriptRoot"
        Write-Host "  $(Split-Path -Parent $PSScriptRoot)\requisitos"
        pause
        exit 1
    }

    Write-Host "Instalando Python: $PythonInstallerEncontrado" -ForegroundColor Cyan
    Start-Process -FilePath $PythonInstallerEncontrado -ArgumentList "/quiet InstallAllUsers=1 PrependPath=1 Include_pip=1 Include_test=0" -Wait | Out-Null
}

$PythonExe = Get-ChildItem "C:\Program Files\Python*\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $PythonExe) {
    $PythonCmdAtual = Get-Command python -ErrorAction SilentlyContinue
    if ($PythonCmdAtual -and (Test-Path $PythonCmdAtual.Source) -and ($PythonCmdAtual.Source -notlike "*WindowsApps*")) {
        $PythonExe = $PythonCmdAtual.Source
    }
}
if (-not $PythonExe) {
    $PyLauncherAtual = Get-Command py -ErrorAction SilentlyContinue
    if ($PyLauncherAtual) { $PythonExe = $PyLauncherAtual.Source }
}
if (-not $PythonExe) {
    Write-Host "ERRO: Python nao encontrado apos instalacao." -ForegroundColor Red
    pause
    exit 1
}

Write-Host "[2/4] Instalando bibliotecas de PDF..." -ForegroundColor Yellow
$InstallLog = Join-Path $DadosDir "instalador.log"

function Invoke-PythonSeguro {
    param([string[]]$Argumentos, [string]$Descricao)

    try {
        "[" + (Get-Date).ToString("dd/MM/yyyy HH:mm:ss") + "] " + $Descricao |
            Out-File $InstallLog -Append -Encoding UTF8

        $OldEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            if ((Split-Path -Leaf $PythonExe).ToLowerInvariant() -eq "py.exe") {
                $Saida = & $PythonExe -3 @Argumentos 2>&1
            } else {
                $Saida = & $PythonExe @Argumentos 2>&1
            }
            $Codigo = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $OldEap
        }

        if ($Saida) {
            $Saida | Out-File $InstallLog -Append -Encoding UTF8
        }

        return ($Codigo -eq 0)
    } catch {
        ("Erro em " + $Descricao + ": " + $_.Exception.Message) |
            Out-File $InstallLog -Append -Encoding UTF8
        return $false
    }
}

$PdfDepsOk = $true
$PdfDepsOk = (Invoke-PythonSeguro -Descricao "ensurepip" -Argumentos @("-m", "ensurepip", "--upgrade")) -and $PdfDepsOk
$PdfDepsOk = (Invoke-PythonSeguro -Descricao "pip upgrade" -Argumentos @("-m", "pip", "install", "--upgrade", "pip", "--quiet")) -and $PdfDepsOk
$PdfDepsOk = (Invoke-PythonSeguro -Descricao "pip install fpdf2 pillow" -Argumentos @("-m", "pip", "install", "fpdf2", "pillow", "--quiet")) -and $PdfDepsOk
$PdfDepsOk = (Invoke-PythonSeguro -Descricao "validar fpdf2 pillow" -Argumentos @("-c", "import fpdf, PIL; print('PDF_DEPS_OK')")) -and $PdfDepsOk

if ($PdfDepsOk) {
    Write-Host "    Bibliotecas de PDF instaladas/validadas." -ForegroundColor Green
} else {
    Write-Host "    AVISO: nao foi possivel instalar/validar fpdf2 e pillow agora." -ForegroundColor DarkYellow
    Write-Host "    A instalacao continuara e os atalhos serao criados." -ForegroundColor DarkYellow
    Write-Host "    Verifique o log: $InstallLog" -ForegroundColor DarkYellow
}

# -----------------------------
# atalhos manuais + limpeza de automacoes antigas
# -----------------------------
Write-Host "[3/4] Removendo automacoes antigas de logon/logoff..." -ForegroundColor Yellow

Unregister-ScheduledTask -TaskName "Ponto - Entrada" -Confirm:$false -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName "Ponto - Saida" -Confirm:$false -ErrorAction SilentlyContinue

if (Get-Service -Name "Ponto-Saida" -ErrorAction SilentlyContinue) {
    try { Stop-Service -Name "Ponto-Saida" -Force -ErrorAction SilentlyContinue } catch {}
    Start-Sleep -Seconds 1
    sc.exe delete "Ponto-Saida" 2>&1 | Out-Null
}

Write-Host "[4/4] Criando atalhos de entrada, saida, almoco e consulta..." -ForegroundColor Yellow
& $PS -NoProfile -ExecutionPolicy Bypass -File (Join-Path $AppDir "criar_atalhos_ponto.ps1")
Aplicar-PermissoesWinServices

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  INSTALACAO CONCLUIDA" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Entrada: atalho Public Desktop -> entrada.ps1"
Write-Host "Saida  : atalho Public Desktop -> saida.ps1"
Write-Host "Almoco : atalhos Public Desktop (Iniciar Almoco / Retorno Almoco)"
Write-Host "Consulta: atalho Public Desktop -> consulta_ponto.ps1"
Write-Host "Auth   : ponto de integracao reservado nos wrappers dos atalhos"
Write-Host "Aplicacao: $AppDir"
Write-Host "Dados   : $DadosDir"
Write-Host "Backup : $BackupDir"
Write-Host "Marca d'agua: $AppDir\marca_dagua.jpg"
Write-Host "Logomarca: $AppDir\logo_cabecalho.png"
Write-Host "Icones : entrada.ico / saida.ico / consulta.ico opcionais; almoco_inicio.ico / almoco_fim.ico"
Write-Host ""
pause

