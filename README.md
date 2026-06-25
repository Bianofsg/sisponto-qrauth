# SisPonto QRAuth — Sistema de Ponto com Autenticação por QR Code

Sistema de controle de ponto (entrada, saída, almoço) integrado com autenticação por QR Code e biometria via smartphone. Este projeto é a **origem do AutWebQR**: foi desenvolvendo o SisPonto que surgiu a necessidade de criar um autenticador próprio em alternativa aos leitores biométricos físicos de alto custo.

## A história do projeto

O cliente precisava de biometria para autenticar registros de ponto. Leitores biométricos físicos com SDK tinham custo inviável. A solução foi desenvolver um autenticador próprio usando o smartphone do funcionário — o celular já possui sensor biométrico; faltava apenas o software para usá-lo de forma segura.

Isso deu origem a três versões do autenticador, cada uma resolvendo as limitações da anterior:

| Versão | Repositório | Tecnologia | Status |
|---|---|---|---|
| v1 | [autwebqr-cookie](https://github.com/SEU_USUARIO/autwebqr-cookie) | HTTP + cookie | MVP funcional |
| v2 | [autwebqr-local](https://github.com/SEU_USUARIO/autwebqr-local) | HTTPS local + WebAuthn | Tecnicamente superior |
| v3 | [autwebqr-server](https://github.com/SEU_USUARIO/autwebqr-server) | VPS + Let's Encrypt + WebAuthn | Produção |

## Como o SisPonto usa o autenticador

O autenticador é um **módulo opcional e independente**. Quando ativado, cada ação protegida chama o AutWebQR antes de executar:

```json
// config.json do SisPonto
{
  "AutenticadorQR": {
    "Ativo": true,
    "Modulo": "AutWebQR_server"
  }
}
```

```
Funcionário clica no atalho (Entrada / Saída / Almoço)
  └── wrapper verifica AutenticadorQR.Ativo
        └── [Ativo] chama AutWebQR → aguarda aprovação
              └── exit 0 → registra o ponto
              └── exit 1 → bloqueia sem registrar
        └── [Inativo] registra diretamente
```

O SisPonto não instala nem gerencia o AutWebQR — cada módulo tem seu próprio instalador.

## Instalação

```powershell
# Como Administrador:
.\instalador_sisponto_qrauth_webauthn.ps1
```

O instalador configura atalhos na área de trabalho pública (Entrada, Saída, Início de Almoço, Fim de Almoço, Consulta) e integra com o módulo AutWebQR se encontrado.

## Notificações por Telegram (opcional)

O sistema pode enviar notificações de registro via bot do Telegram. Configure antes de instalar:

```powershell
# topo do instalador_sisponto_qrauth_webauthn.ps1
$TELEGRAM_TOKEN  = "COLOQUE_SEU_TOKEN_TELEGRAM_AQUI"
$TELEGRAM_CHATID = "COLOQUE_SEU_CHAT_ID_AQUI"
```

## Estrutura

```
instalador_sisponto_qrauth_webauthn.ps1   # instalador principal
entrada.ico / saida.ico                   # ícones dos atalhos
almoco_inicio.ico / almoco_fim.ico
consulta.ico
logo_cabecalho.png / marca_dagua.jpg      # identidade visual
desinstalador/
```
