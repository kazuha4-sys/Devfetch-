<#
.SYNOPSIS
  DevFetch - PowerShell port do script bash do usuário.
.DESCRIPTION
  Ferramenta para mostrar infos úteis pro dev no Windows (Git, Docker, Laravel, PHP, Node, Python, etc).
  Coloca esse arquivo como "devfetch.ps1" e executa no PowerShell.
#>

# -------------------------
# Configuração / Variáveis
# -------------------------
$VERSION = "1.2.0"
$REPO_URL = "https://github.com/kazuha4-sys/devfetch.git"
# caminho do script atual
$SCRIPT_PATH = $MyInvocation.MyCommand.Definition
# pasta de config no AppData do usuário
$CONFIG_DIR = Join-Path -Path $env:APPDATA -ChildPath "devfetch"
$CONFIG_FILE = Join-Path -Path $CONFIG_DIR -ChildPath "config"

# garante pasta/config
if (-not (Test-Path $CONFIG_DIR)) { New-Item -ItemType Directory -Path $CONFIG_DIR | Out-Null }
if (-not (Test-Path $CONFIG_FILE)) { "auto_update=false" | Out-File -FilePath $CONFIG_FILE -Encoding UTF8 }

# -------------------------
# Helpers pra config
# -------------------------
function Get-Config {
    param([string]$Key)
    if (Test-Path $CONFIG_FILE) {
        $line = Select-String -Path $CONFIG_FILE -Pattern "^\s*$Key\s*=" -SimpleMatch -Quiet:$false | Select-Object -Last 1
        if ($line) {
            $kv = ($line -split '=',2)[1].Trim()
            return $kv
        }
    }
    return ""
}

function Set-Config {
    param([string]$Key, [string]$Value)
    if (-not (Test-Path $CONFIG_FILE)) { New-Item -ItemType File -Path $CONFIG_FILE | Out-Null }
    $content = Get-Content $CONFIG_FILE -ErrorAction SilentlyContinue
    if ($content -match "^\s*$Key\s*=") {
        $new = $content -replace "^\s*$Key\s*=.*","$Key=$Value"
        $new | Set-Content -Path $CONFIG_FILE -Encoding UTF8
    } else {
        Add-Content -Path $CONFIG_FILE -Value "$Key=$Value"
    }
}

# -------------------------
# Função: Check update (github raw VERSION)
# -------------------------
function Check-Update {
    try {
        $url = "https://raw.githubusercontent.com/kazuha4-sys/devfetch/main/VERSION"
        $latest_version = (Invoke-RestMethod -UseBasicParsing -Uri $url -ErrorAction Stop).Trim()
    } catch {
        Write-Host "`e[31m[ X ]`e[0m Não foi possível verificar atualizações." -NoNewline
        Write-Host ""
        return $null
    }

    if ([string]::IsNullOrWhiteSpace($latest_version)) {
        Write-Host "`e[31m[ X ]`e[0m Não foi possível verificar atualizações." 
        return $null
    }

    if ($latest_version -ne $VERSION) {
        Write-Host " Nova versão disponível: $latest_version (atual: $VERSION)"
        return $latest_version
    } else {
        Write-Host " Devfetch já está atualizado!"
        return $false
    }
}

# -------------------------
# Função: Update (baixar raw devfetch.ps1 e sobrescrever)
# -------------------------
function Update-DevFetch {
    $latest = Check-Update
    if ($latest -eq $null) { return }
    if ($latest -eq $false) { return }
    $ans = Read-Host "Deseja atualizar agora? (s/n)"
    if ($ans -match '^[sS]') {
        try {
            Write-Host "Baixando nova versão..."
            $rawUrl = "https://raw.githubusercontent.com/kazuha4-sys/devfetch/main/devfetch.ps1"
            $tmp = Join-Path -Path $env:TEMP -ChildPath ("devfetch_" + [Guid]::NewGuid().ToString() + ".ps1")
            Invoke-WebRequest -UseBasicParsing -Uri $rawUrl -OutFile $tmp -ErrorAction Stop
            # tenta substituir. Se script estiver em uso, salvar e instruir usuário.
            try {
                Move-Item -Path $tmp -Destination $SCRIPT_PATH -Force
                Write-Host " Atualizado com sucesso para a versão mais nova!"
            } catch {
                # se não conseguir sobrescrever (arquivo em uso), grava no mesmo dir com sufixo
                $destFallback = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($SCRIPT_PATH), "devfetch_updated.ps1")
                Move-Item -Path $tmp -Destination $destFallback -Force
                Write-Host " Não foi possível sobrescrever o arquivo em uso. Atualização salva em: $destFallback"
            }
        } catch {
            Write-Host "`e[31m[ X ]`e[0m Falha ao baixar arquivo. Verifica internet."
        }
    } else {
        Write-Host " Atualização cancelada."
    }
}

# auto update check at start if enabled
function Auto-Update-Check {
    $auto = Get-Config "auto_update"
    if ($auto -eq "true") {
        $v = Check-Update
        if ($v -and $v -ne $false) { Update-DevFetch }
    }
}

# -------------------------
# ASCII arts (mantive os originais - cores via Write-Host)
# -------------------------
$ascii = @'
    ____                  ______         __            __ 
   / __ \  ___  _   __   / ____/  ___   / /_  _____   / /_ 
  / / / / / _ \| | / /  / /_     / _ \ / __/ / ___/  / __ \ 
 / /_/ / /  __/| |/ /  / __/    /  __// /_  / /__   / / / / 
/_____/  \___/ |___/  /_/       \___/ \__/  \___/  /_/ /_/ 
____________________________________________________________
'@

$ascii_laravel = @'
   █████                         
 ███     ███                    
███       ███         ██ ██    
█   █████   █     ███       ███
█     █     █     ████     ████
█     █     █     █    ███    █
█     █     █     █     █     █
█     █     █    ███    █    ██
█     █     █ ██    ████████  
█     █   ███         ███     
█     ████         ███  █     
█      ██       ██      █     
█         █████         █     
 ███        █        ███      
    ██     █     ██          
       ███ █ ███             
          ███                 
'@

$ascii_git = @'
        _  _   
       (_)| |  
  __ _  _ | |_ 
 / _` || || __|
| (_| || || |_ 
 \__, ||_| \__|
  __/ | _______       
 |___/ / 
 _____/ 
'@

# -------------------------
# Utility: Print colored text with escape codes compat shim
# -------------------------
function Write-Colored([string]$text) {
    # The original bash used \e[...] codes. PowerShell's console may not interpret them.
    # We'll just write normally. For some codes, we try to replace common sequences.
    $out = $text -replace "`e\[[0-9;]*m",""
    Write-Host $out
}

# -------------------------
# Função: show_dev (versões e serviços)
# -------------------------
function Show-Dev {
    Clear-Host
    Write-Host $ascii
    Write-Host "____________________________________________________________"
    Write-Host ""

    # PHP
    try {
        $php = & php -v 2>$null
        if ($LASTEXITCODE -eq 0) {
            $phpv = ($php | Select-String -Pattern "PHP\s+([\d\.]+)" -AllMatches).Matches[0].Groups[1].Value
        } else { $phpv = "não encontrado" }
    } catch { $phpv = "não encontrado" }
    Write-Host "PHP Version: $phpv"

    # Node
    try {
        $node = & node -v 2>$null
        if ($LASTEXITCODE -eq 0) { $nodev = $node.TrimStart("v").Trim() } else { $nodev = "não encontrado" }
    } catch { $nodev = "não encontrado" }
    Write-Host "Node Version: $nodev"

    # Python
    try {
        $py = & python --version 2>&1
        if ($LASTEXITCODE -eq 0) { $pyv = ($py -split " ")[1] } else { $pyv = "não encontrado" }
    } catch { $pyv = "não encontrado" }
    Write-Host "Python Version: $pyv"

    # Laravel (php artisan --version)
    try {
        if (Test-Path ".\artisan") {
            $lar = & php artisan --version 2>$null
            if ($LASTEXITCODE -eq 0) { $larv = $lar.Trim() } else { $larv = "não encontrado" }
        } else { $larv = "não encontrado (não estou na pasta do projeto)" }
    } catch { $larv = "não encontrado" }
    Write-Host "Laravel Version: $larv"

    # Composer
    try {
        $composer = & composer --version 2>$null
        if ($LASTEXITCODE -eq 0) {
            # composer 2.1.5 2021-11-?? ...
            $composerV = ($composer -split " ")[1]
        } else { $composerV = "não encontrado" }
    } catch { $composerV = "não encontrado" }
    Write-Host "Composer Version: $composerV"

    # MySQL service status (Windows)
    try {
        $mysqlService = Get-Service -Name "MySQL*", "mysql" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($mysqlService) {
            Write-Host "MySQL: $($mysqlService.Status)"
        } else {
            # fallback: check mysql.exe presence
            if (Get-Command mysql -ErrorAction SilentlyContinue) { Write-Host "MySQL: instalado (cliente encontrado)" } else { Write-Host "MySQL: não encontrado" }
        }
    } catch { Write-Host "MySQL: desconhecido" }

    # Redis service status
    try {
        $redisService = Get-Service -Name "redis*", "Redis" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($redisService) {
            Write-Host "Redis: $($redisService.Status)"
        } else {
            if (Get-Command redis-server -ErrorAction SilentlyContinue) { Write-Host "Redis: instalado (cliente encontrado)" } else { Write-Host "Redis: não encontrado" }
        }
    } catch { Write-Host "Redis: desconhecido" }

    Write-Host ""
}

# -------------------------
# Função: show_laravel (menu de comandos artisan e leitura de .env)
# -------------------------
function Read-Env {
    param([string]$Key)
    if (-not (Test-Path ".\ .env" -PathType Leaf) -and -not (Test-Path ".env")) {
        # possibly no .env
        return ""
    }
    $envPath = if (Test-Path ".env") { ".env" } else { ".\ .env" }
    $lines = Get-Content $envPath -ErrorAction SilentlyContinue
    # pega última ocorrência
    $match = $lines | Where-Object { $_ -match "^\s*$Key\s*=" } | Select-Object -Last 1
    if ($match) {
        $val = ($match -split '=',2)[1].Trim()
        # remove aspas
        if ($val -match '^".*"$' -or $val -match "^'.*'$") { $val = $val.Trim("'`"'"`"") }
        return $val
    } else {
        return ""
    }
}

function Show-Laravel {
    Clear-Host
    Write-Host $ascii_laravel
    Write-Host ""

    if (-not (Test-Path ".\artisan")) {
        Write-Host "`e[31m[Laravel]`e[0m Não achei o arquivo `artisan` aqui. Vai pra pasta do projeto antes, mano."
        return
    }

    try { $version = & php artisan --version 2>$null; if ($LASTEXITCODE -ne 0) { $version = "falha ao obter versão" } } catch { $version = "falha ao obter versão" }
    Write-Host "`e[32m[Laravel]`e[0m $version"
    Write-Host "____________________________________________________________"
    Write-Host ""

    $APP_NAME = Read-Env "APP_NAME"
    $APP_ENV  = Read-Env "APP_ENV"
    $APP_DEBUG= Read-Env "APP_DEBUG"
    $APP_KEY  = Read-Env "APP_KEY"

    Write-Host "App Name: $([string]::IsNullOrEmpty($APP_NAME) ? 'não configurado' : $APP_NAME)"
    Write-Host "App Env:  $([string]::IsNullOrEmpty($APP_ENV) ? 'desconhecido' : $APP_ENV)"
    Write-Host "Debug:    $([string]::IsNullOrEmpty($APP_DEBUG) ? 'desconhecido' : $APP_DEBUG)"
    if (-not [string]::IsNullOrEmpty($APP_KEY)) {
        $k = if ($APP_KEY.Length -gt 20) { $APP_KEY.Substring(0,20) + "..." } else { $APP_KEY }
        Write-Host "Key:      $k (oculta parcialmente)"
    } else {
        Write-Host "Key:      não definida"
    }

    while ($true) {
        Write-Host ""
        Write-Host "Escolha uma opção Laravel (digita o número e dá enter):"
        Write-Host " 1) Rodar migrations (php artisan migrate)"
        Write-Host " 2) Ver status das migrations (php artisan migrate:status)"
        Write-Host " 3) Listar rotas (route:list)"
        Write-Host " 4) Limpar cache/config/routes (cache:clear, config:clear, route:clear)"
        Write-Host " 5) Mostrar Database (tenta usar .env e cliente mysql/sqlite)"
        Write-Host " 6) Ver filas (queue:failed)"
        Write-Host " 7) Criar storage link (php artisan storage:link)"
        Write-Host " 8) Voltar / Sair"
        $lar_opt = Read-Host "Opção"

        switch ($lar_opt) {
            "1" {
                $yn = Read-Host "Certeza que quer rodar migrations (irá alterar DB)? (s/N)"
                if ($yn -match '^[sS]') {
                    Write-Host "Rodando migrations... segura aí."
                    & php artisan migrate --force
                    if ($LASTEXITCODE -ne 0) { Write-Host "Falha ao rodar migrate. Checa as configs." }
                } else {
                    Write-Host "Beleza, não rodei nada."
                }
            }
            "2" {
                Write-Host "Status das migrations:"
                & php artisan migrate:status
                if ($LASTEXITCODE -ne 0) { Write-Host "Não consegui pegar o status." }
            }
            "3" {
                Write-Host "Rotas (mostrando primeiras 200 linhas):"
                & php artisan route:list | Select-Object -First 200
                if ($LASTEXITCODE -ne 0) { Write-Host "Não consegui listar rotas." }
            }
            "4" {
                Write-Host "Limpando cache/config/rotas..."
                & php artisan cache:clear >/dev/null 2>&1; if ($LASTEXITCODE -eq 0) { Write-Host "cache:clear OK" } else { Write-Host "cache:clear falhou" }
                & php artisan config:clear >/dev/null 2>&1; if ($LASTEXITCODE -eq 0) { Write-Host "config:clear OK" } else { Write-Host "config:clear falhou" }
                & php artisan route:clear >/dev/null 2>&1; if ($LASTEXITCODE -eq 0) { Write-Host "route:clear OK" } else { Write-Host "route:clear falhou" }
            }
            "5" {
                $DB_CONN = Read-Env "DB_CONNECTION"
                $DB_HOST = Read-Env "DB_HOST"
                $DB_PORT = Read-Env "DB_PORT"
                $DB_DATABASE = Read-Env "DB_DATABASE"
                $DB_USERNAME = Read-Env "DB_USERNAME"
                $DB_PASSWORD = Read-Env "DB_PASSWORD"

                Write-Host "`nDB_CONNECTION: $([string]::IsNullOrEmpty($DB_CONN) ? '(não definido)' : $DB_CONN)"
                Write-Host "DB_DATABASE: $([string]::IsNullOrEmpty($DB_DATABASE) ? '(não definido)' : $DB_DATABASE)"
                Write-Host "DB_HOST: $([string]::IsNullOrEmpty($DB_HOST) ? '(não definido)' : $DB_HOST)"
                Write-Host "DB_PORT: $([string]::IsNullOrEmpty($DB_PORT) ? '(não definido)' : $DB_PORT)"
                Write-Host ""

                if (($DB_CONN -eq "mysql") -or ([string]::IsNullOrEmpty($DB_CONN) -and -not [string]::IsNullOrEmpty($DB_DATABASE))) {
                    if (Get-Command mysql -ErrorAction SilentlyContinue) {
                        Write-Host "Tentando conectar com mysql client..."
                        $port = if ($DB_PORT) { $DB_PORT } else { 3306 }
                        $env:MYSQL_PWD = $DB_PASSWORD
                        & mysql -u $DB_USERNAME -h ($DB_HOST -or "127.0.0.1") -P $port -D $DB_DATABASE -e "SHOW TABLES;"
                        if ($LASTEXITCODE -ne 0) { Write-Host "Falha ao listar tabelas via mysql. Checa cliente/credenciais." }
                        Remove-Variable -Name MYSQL_PWD -ErrorAction SilentlyContinue
                    } else {
                        Write-Host "Cliente mysql não encontrado no PATH."
                    }
                } elseif (($DB_CONN -eq "sqlite") -or ($DB_DATABASE -and ($DB_DATABASE -match "\.sqlite" -or $DB_DATABASE -match "^database/"))) {
                    $DB_FILE = $DB_DATABASE
                    if (Test-Path $DB_FILE) {
                        if (Get-Command sqlite3 -ErrorAction SilentlyContinue) {
                            Write-Host "Tabelas sqlite:"
                            & sqlite3 $DB_FILE ".tables"
                        } else {
                            Write-Host "sqlite3 não encontrado no PATH."
                        }
                    } else {
                        Write-Host "Arquivo sqlite não encontrado em $DB_FILE"
                    }
                } else {
                    Write-Host "Tipo de DB não suportado automaticamente: $([string]::IsNullOrEmpty($DB_CONN) ? 'desconhecido' : $DB_CONN). Só tentei mysql/sqlite aqui."
                }
            }
            "6" {
                Write-Host "Filas e jobs:"
                & php artisan queue:failed | Select-Object -First 200
            }
            "7" {
                Write-Host "Criando link storage (storage:link)..."
                & php artisan storage:link
                if ($LASTEXITCODE -ne 0) { Write-Host "Falha ao criar storage link (checa permissões)." }
            }
            "8" {
                Write-Host "Voltando..."
                return
            }
            default {
                Write-Host "`e[31m[ X ]`e[0m Opção inválida, bota um número certo aí."
            }
        }
    }
}

# -------------------------
# Função: show_git (info do git)
# -------------------------
function Show-Git {
    if (Get-Command git -ErrorAction SilentlyContinue -OutVariable gitcmd) {
        try {
            $isRepo = & git rev-parse --is-inside-work-tree 2>$null
            if ($LASTEXITCODE -ne 0) {
                Write-Host "`n`e[31m[ X ]`e[0m Não está em um repositório"
                return
            }

            $url = (& git config --get remote.origin.url 2>$null).Trim()
            $clean = $url -replace "^(git@|https?://)","" -replace "[:/]","/" -replace "\.git$",""
            $owner = ($clean -split "/")[-2]
            $repo = ($clean -split "/")[-1]
            $branch = (& git rev-parse --abbrev-ref HEAD 2>$null).Trim()
            $commits = (& git status --porcelain 2>$null | Measure-Object -Line).Lines
            $last_commit = (& git log -1 --pretty=format:'%s (%an)' 2>$null).Trim()
            $version = (& git describe --tags --abbrev=0 2>$null | Out-String).Trim()
            if (-not $version) { $version = (& git rev-parse --short HEAD 2>$null).Trim() }
            $gitver = (& git --version 2>$null | ForEach-Object { ($_ -split " ")[2] }) -join ""

            $infos = @(
                "Git versão: $gitver"
                "URL: $url"
                "Repo: $repo"
                "Owner: $owner"
                "Branch: $branch"
                "Versão: $version"
                "Commits pendentes: $commits"
                "Último commit: $last_commit"
            )

            # imprime ascii git ao lado das infos (tentativa simples)
            $asciiLines = $ascii_git -split "`n"
            for ($i=0; $i -lt [Math]::Max($asciiLines.Count, $infos.Count); $i++) {
                $left = if ($i -lt $asciiLines.Count) { $asciiLines[$i].PadRight(35) } else { "".PadRight(35) }
                $right = if ($i -lt $infos.Count) { $infos[$i] } else { "" }
                "{0}{1}" -f $left, $right
            } | ForEach-Object { Write-Host $_ }
        } catch {
            Write-Host "`n`e[31m[ X ]`e[0m Erro ao obter informações do git."
        }
    } else {
        Write-Host "`n`e[31m[ X ]`e[0m git não encontrado no PATH."
    }
}

# -------------------------
# Função: show_docker
# -------------------------
function Show-Docker {
    Clear-Host
    Write-Host "📦 Docker"

    $engine = $null
    if (Get-Command docker -ErrorAction SilentlyContinue) { $engine = "docker" }
    elseif (Get-Command podman -ErrorAction SilentlyContinue) { $engine = "podman" }
    else {
        Write-Host "`e[31m[ X ]`e[0m Docker/Podman: não encontrado"
        return
    }

    # checar daemon
    try {
        & $engine info >/dev/null 2>&1
        if ($LASTEXITCODE -ne 0) { Write-Host "⚠️  $engine instalado, mas o daemon não está rodando"; return }
    } catch { Write-Host "⚠️  $engine instalado, mas não responde"; return }

    # versão
    try { $ver = (& $engine --version 2>$null)[0]; Write-Host "Versão: $ver" } catch {}

    # compose
    if (Get-Command docker-compose -ErrorAction SilentlyContinue) {
        Write-Host "Compose: $((& docker-compose --version 2>$null)[0])"
    } else {
        try {
            $compose = & $engine compose version 2>$null
            if ($LASTEXITCODE -eq 0) { Write-Host "Compose (plugin): $compose" }
        } catch {}
    }

    # contagens
    try {
        $running_count = (& $engine ps -q 2>$null | Measure-Object -Line).Lines
        $total_count = (& $engine ps -a -q 2>$null | Measure-Object -Line).Lines
        $images_count = (& $engine images -q 2>$null | Measure-Object -Line).Lines
        $dangling_count = (& $engine images -f "dangling=true" -q 2>$null | Select-Object -Unique | Measure-Object -Line).Lines
        Write-Host "Containers: 🟢 $running_count ativos / ⚪ $total_count total"
        Write-Host "Imagens: 📸 $images_count (🧹 $dangling_count órfãs)"
    } catch {}

    if ($running_count -gt 0) {
        Write-Host "`n🧱 Containers ativos:"
        & $engine ps --format " - {{.Names}} ({{.Status}}) [{{.Ports}}]" | Select-Object -First 8 | ForEach-Object { Write-Host $_ }
    }

    # top CPU/MEM (snapshot) - not all engines provide same format; try best effort
    try {
        Write-Host "`n🔥 Uso de recursos:"
        & $engine stats --no-stream --format " - {{.Name}} → CPU: {{.CPUPerc}} | MEM: {{.MemUsage}}" 2>$null | Sort-Object -Descending | Select-Object -First 5 | ForEach-Object { Write-Host $_ }
    } catch {}

    try {
        Write-Host "`n💾 Espaço usado:"
        & $engine system df --format "   {{.Type}}: {{.TotalSize}} (Reclamável: {{.Reclaimable}})" 2>$null | Select-Object -First 6 | ForEach-Object { Write-Host $_ }
    } catch {}

    if (Test-Path "docker-compose.yml" -or Test-Path "docker-compose.yaml" -or Test-Path "compose.yaml") {
        Write-Host "`n🧩 docker-compose detectado:"
        if (Get-Command docker-compose -ErrorAction SilentlyContinue) {
            & docker-compose ps --services --filter "status=running" 2>$null | ForEach-Object { Write-Host " - $_" }
        } else {
            try {
                & $engine compose ps --format "json" 2>$null | ForEach-Object { $_ } | ForEach-Object { Write-Host " - $_" }
            } catch {}
        }
    }

    Write-Host "`n🌐 Portas mapeadas:"
    try { & $engine ps --format " - {{.Names}} → {{.Ports}}" | Select-Object -First 10 | ForEach-Object { Write-Host $_ } } catch {}
}

# -------------------------
# Looping displays (como --loop_git / --loop_laravel)
# -------------------------
function Loop-Fetch-Git {
    try { $Host.UI.RawUI.CursorVisible = $false } catch {}
    trap { try { $Host.UI.RawUI.CursorVisible = $true } catch {} ; exit }
    while ($true) {
        Clear-Host
        Write-Host "_____________________________DevFetch_____________________________"
        Show-Git
        Start-Sleep -Seconds 10
    }
}

function Loop-Fetch-Laravel {
    try { $Host.UI.RawUI.CursorVisible = $false } catch {}
    trap { try { $Host.UI.RawUI.CursorVisible = $true } catch {} ; exit }
    while ($true) {
        Clear-Host
        Write-Host "_____________________________DevFetch_____________________________"
        Show-Laravel
        Start-Sleep -Seconds 10
    }
}

# -------------------------
# Menu principal
# -------------------------
function Menu {
    while ($true) {
        Clear-Host
        Write-Host $ascii
        Write-Host "  (1) Git"
        Write-Host "  (2) Docker"
        Write-Host "  (3) Dev"
        Write-Host "  (4) Laravel"
        Write-Host "  (5) Python"
        Write-Host "  (0) Sair"
        Write-Host ""
        $opt = Read-Host "Escolhe uma opção"

        switch ($opt) {
            "1" { Show-Git }
            "2" { Show-Docker; }
            "3" { Show-Dev }
            "4" { Show-Laravel }
            "5" {
                Write-Host "Python: " -NoNewline
                try {
                    $py = & python --version 2>&1
                    Write-Host $py
                } catch { Write-Host "não encontrado" }
            }
            "0" {
                Write-Host "Saindo do DevFetch..."; break
            }
            default { Write-Host "`e[31m[ X ]`e[0m Digite um dos numeros das opções" }
        }
        Write-Host ""
        Read-Host "Press Enter to continue..."
    }
}

# -------------------------
# Main dispatcher (simula argumentos)
# -------------------------
function Main {
    param([string[]]$Args)
    Auto-Update-Check

    if ($Args.Count -gt 0) {
        switch ($Args[0]) {
            "update" { Update-DevFetch; return }
            "autoupdate-on" { Set-Config "auto_update" "true"; Write-Host "🔄 Atualização automática ativada."; return }
            "autoupdate-off" { Set-Config "auto_update" "false"; Write-Host "⏸️ Atualização automática desativada."; return }
            "--dev" { Show-Dev; return }
            "--git" { Loop-Fetch-Git; return }
            "--docker" { Show-Docker; return }
            "--laravel" { Loop-Fetch-Laravel; return }
            "--loop_git" { Loop-Fetch-Git; return }
            "--loop_laravel" { Loop-Fetch-Laravel; return }
            "--all" { Show-Dev; Show-Docker; Show-Git; return }
            "" { Menu; return }
            default {
                Write-Host ""
                Write-Host "`e[31m[ X ]`e[0m Uso incorreto!"
                Write-Host "[ - ] Uso: devfetch.ps1 [--dev | --git | --docker | --laravel | --all | --loop_git | --loop_laravel | update | autoupdate-on | autoupdate-off]"
                exit 1
            }
        }
    } else {
        Menu
    }
}

# -------------------------
# Exec main
# -------------------------
Main $args
