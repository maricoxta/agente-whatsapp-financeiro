# Sobe o servidor do agente e o túnel ngrok, e reinicia qualquer um dos dois
# automaticamente se ele cair. Pensado para rodar como tarefa agendada no
# login do Windows (veja README.md).

# Tudo relativo à pasta deste script; o domínio do ngrok vem do .env (NGROK_DOMAIN).
$ProjectDir = $PSScriptRoot
$EnvFile = Join-Path $ProjectDir ".env"
$NgrokDomain = $env:NGROK_DOMAIN
if (-not $NgrokDomain -and (Test-Path $EnvFile)) {
    $linha = Select-String -Path $EnvFile -Pattern '^\s*NGROK_DOMAIN\s*=\s*(.+)$' | Select-Object -First 1
    if ($linha) { $NgrokDomain = $linha.Matches[0].Groups[1].Value.Trim() }
}
if (-not $NgrokDomain) { throw "Defina NGROK_DOMAIN no .env (ex.: seu-nome.ngrok-free.dev)" }
# ngrok no PATH ou caminho explícito em NGROK_EXE
$NgrokExe = if ($env:NGROK_EXE) { $env:NGROK_EXE } else { (Get-Command ngrok -ErrorAction Stop).Source }
$LogDir = Join-Path $ProjectDir "logs"

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

function Start-ServerProcess {
    Start-Process -FilePath "node" -ArgumentList "src/server.js" -WorkingDirectory $ProjectDir `
        -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $LogDir "server.log") `
        -RedirectStandardError (Join-Path $LogDir "server-err.log") `
        -PassThru
}

function Start-NgrokProcess {
    Start-Process -FilePath $NgrokExe -ArgumentList "http --url=$NgrokDomain 3000" `
        -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $LogDir "ngrok.log") `
        -RedirectStandardError (Join-Path $LogDir "ngrok-err.log") `
        -PassThru
}

$serverProc = Start-ServerProcess
$ngrokProc = Start-NgrokProcess

while ($true) {
    Start-Sleep -Seconds 15

    if ($serverProc.HasExited) {
        $serverProc = Start-ServerProcess
    }
    if ($ngrokProc.HasExited) {
        $ngrokProc = Start-NgrokProcess
    }
}
