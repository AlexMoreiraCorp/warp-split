Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'
$script:ProxyPort = 40000
$script:WarpCli = Join-Path $env:ProgramFiles 'Cloudflare\Cloudflare WARP\warp-cli.exe'
$script:StateDirectory = Join-Path $env:LOCALAPPDATA 'WarpBrowserSplit'
$script:StateFile = Join-Path $script:StateDirectory 'previous-warp-state.json'
$script:ProfileDirectory = Join-Path $script:StateDirectory 'Profiles'

function Invoke-WarpCli {
    param([Parameter(Mandatory)][string[]]$Arguments)

    $result = @(& $script:WarpCli @Arguments 2>&1)
    if ($LASTEXITCODE -ne 0) {
        throw "warp-cli $($Arguments -join ' ') falhou: $($result -join [Environment]::NewLine)"
    }
    return ($result -join [Environment]::NewLine)
}

function Get-WarpMode {
    $settings = Invoke-WarpCli -Arguments @('settings', 'list')
    $match = [regex]::Match($settings, '(?m)^.*?Mode:\s*(\S+)\s*$')
    if (-not $match.Success) {
        throw 'Não consegui identificar o modo atual do WARP.'
    }
    return $match.Groups[1].Value.ToLowerInvariant()
}

function Test-WarpConnected {
    $status = Invoke-WarpCli -Arguments @('status')
    return $status -match '(?im)^Status update:\s*Connected\b'
}

function Get-BrowserInstallations {
    $candidates = [ordered]@{
        'Google Chrome' = @(
            (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
            (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
            (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
        )
        'Microsoft Edge' = @(
            (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe')
        )
        'Brave' = @(
            (Join-Path $env:ProgramFiles 'BraveSoftware\Brave-Browser\Application\brave.exe'),
            (Join-Path ${env:ProgramFiles(x86)} 'BraveSoftware\Brave-Browser\Application\brave.exe'),
            (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\Application\brave.exe')
        )
        'Mozilla Firefox' = @(
            (Join-Path $env:ProgramFiles 'Mozilla Firefox\firefox.exe'),
            (Join-Path ${env:ProgramFiles(x86)} 'Mozilla Firefox\firefox.exe'),
            (Join-Path $env:LOCALAPPDATA 'Mozilla Firefox\firefox.exe')
        )
        'Opera' = @(
            (Join-Path $env:LOCALAPPDATA 'Programs\Opera\opera.exe'),
            (Join-Path $env:ProgramFiles 'Opera\launcher.exe')
        )
        'Vivaldi' = @(
            (Join-Path $env:LOCALAPPDATA 'Vivaldi\Application\vivaldi.exe'),
            (Join-Path $env:ProgramFiles 'Vivaldi\Application\vivaldi.exe')
        )
    }
    $applicationPaths = @{
        'Google Chrome' = 'chrome.exe'
        'Microsoft Edge' = 'msedge.exe'
        'Brave' = 'brave.exe'
        'Mozilla Firefox' = 'firefox.exe'
        'Opera' = 'opera.exe'
        'Vivaldi' = 'vivaldi.exe'
    }
    $registryRoots = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\App Paths',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths'
    )

    $found = [System.Collections.Generic.List[object]]::new()
    foreach ($name in $candidates.Keys) {
        $path = $candidates[$name] | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
        if (-not $path) {
            foreach ($root in $registryRoots) {
                $appPathKey = Join-Path $root $applicationPaths[$name]
                try {
                    $registeredPath = (Get-Item -LiteralPath $appPathKey -ErrorAction Stop).GetValue('')
                    if ($registeredPath) {
                        $registeredPath = ([string]$registeredPath).Trim('"')
                        if (Test-Path -LiteralPath $registeredPath) { $path = $registeredPath; break }
                    }
                }
                catch { }
            }
        }
        if ($path) {
            $found.Add([pscustomobject]@{ Name = $name; Path = $path })
        }
    }
    return $found
}

function Test-ProxyReady {
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $pending = $client.BeginConnect('127.0.0.1', $script:ProxyPort, $null, $null)
        if (-not $pending.AsyncWaitHandle.WaitOne(500)) { return $false }
        $client.EndConnect($pending)
        return $true
    }
    catch {
        return $false
    }
    finally {
        $client.Dispose()
    }
}

function Wait-ForProxy {
    $deadline = [DateTime]::UtcNow.AddSeconds(25)
    while ([DateTime]::UtcNow -lt $deadline) {
        if (Test-ProxyReady) { return }
        Start-Sleep -Milliseconds 500
    }
    throw "O proxy local do WARP não abriu em 127.0.0.1:$script:ProxyPort. Confira o estado do WARP e tente novamente."
}

function Start-SelectedBrowsers {
    param([Parameter(Mandatory)][object[]]$Browsers)

    if (-not (Test-Path -LiteralPath $script:WarpCli)) {
        throw "warp-cli.exe não foi encontrado em: $script:WarpCli"
    }

    New-Item -ItemType Directory -Path $script:StateDirectory -Force | Out-Null
    New-Item -ItemType Directory -Path $script:ProfileDirectory -Force | Out-Null

    if (-not (Test-Path -LiteralPath $script:StateFile)) {
        $priorState = [pscustomobject]@{
            Mode = Get-WarpMode
            Connected = Test-WarpConnected
            SavedAt = (Get-Date).ToString('o')
        }
        $priorState | ConvertTo-Json | Set-Content -LiteralPath $script:StateFile -Encoding UTF8
    }

    Invoke-WarpCli -Arguments @('proxy', 'port', "$script:ProxyPort") | Out-Null
    Invoke-WarpCli -Arguments @('mode', 'proxy') | Out-Null
    Invoke-WarpCli -Arguments @('connect') | Out-Null
    Wait-ForProxy

    foreach ($browser in $Browsers) {
        $profilePath = Join-Path $script:ProfileDirectory (($browser.Name -replace '[^A-Za-z0-9-]', '-') + '-WARP')
        New-Item -ItemType Directory -Path $profilePath -Force | Out-Null

        if ($browser.Name -eq 'Mozilla Firefox') {
            $settings = @(
                'user_pref("network.proxy.type", 1);',
                'user_pref("network.proxy.socks", "127.0.0.1");',
                "user_pref(`"network.proxy.socks_port`", $script:ProxyPort);",
                'user_pref("network.proxy.socks_version", 5);',
                'user_pref("network.proxy.socks_remote_dns", true);',
                'user_pref("network.http.http3.enable", false);'
            )
            $settings | Set-Content -LiteralPath (Join-Path $profilePath 'user.js') -Encoding UTF8
            Start-Process -FilePath $browser.Path -ArgumentList @('-no-remote', '-profile', "`"$profilePath`"") | Out-Null
        }
        else {
            $arguments = @(
                "--proxy-server=socks5://127.0.0.1:$script:ProxyPort",
                "--user-data-dir=`"$profilePath`"",
                '--no-first-run',
                '--disable-quic'
            )
            Start-Process -FilePath $browser.Path -ArgumentList $arguments | Out-Null
        }
    }
}

function Restore-WarpState {
    if (-not (Test-Path -LiteralPath $script:StateFile)) {
        throw 'Ainda não existe um estado anterior salvo pelo WARP Split.'
    }
    $priorState = Get-Content -LiteralPath $script:StateFile -Raw | ConvertFrom-Json
    if ($priorState.Mode -notin @('warp', 'doh', 'warp+doh', 'dot', 'warp+dot', 'proxy', 'tunnel_only')) {
        throw "O modo salvo não é reconhecido: $($priorState.Mode)"
    }

    Invoke-WarpCli -Arguments @('mode', [string]$priorState.Mode) | Out-Null
    if ($priorState.Connected) {
        Invoke-WarpCli -Arguments @('connect') | Out-Null
    }
    else {
        Invoke-WarpCli -Arguments @('disconnect') | Out-Null
    }
    Remove-Item -LiteralPath $script:StateFile -Force
}

function Show-Error {
    param([Parameter(Mandatory)][string]$Message)
    [void][System.Windows.Forms.MessageBox]::Show(
        $Message,
        'WARP Split',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    )
}

if (-not (Test-Path -LiteralPath $script:WarpCli)) {
    Show-Error "Não encontrei o WARP instalado em:`n$script:WarpCli"
    exit 1
}

$form = [System.Windows.Forms.Form]::new()
$form.Text = 'WARP Split — navegadores'
$form.StartPosition = 'CenterScreen'
$form.Size = [System.Drawing.Size]::new(470, 470)
$form.MinimumSize = [System.Drawing.Size]::new(470, 470)
$form.MaximizeBox = $false
$form.Font = [System.Drawing.Font]::new('Segoe UI', 10)

$heading = [System.Windows.Forms.Label]::new()
$heading.Text = 'Escolha os navegadores que usarão o WARP'
$heading.Location = [System.Drawing.Point]::new(20, 18)
$heading.Size = [System.Drawing.Size]::new(410, 28)
$heading.Font = [System.Drawing.Font]::new('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($heading)

$description = [System.Windows.Forms.Label]::new()
$description.Text = 'Os demais programas, jogos e outras VPNs continuam fora do WARP.'
$description.Location = [System.Drawing.Point]::new(20, 52)
$description.Size = [System.Drawing.Size]::new(410, 40)
$form.Controls.Add($description)

$checkAll = [System.Windows.Forms.CheckBox]::new()
$checkAll.Text = 'Selecionar todos os navegadores instalados'
$checkAll.Location = [System.Drawing.Point]::new(22, 103)
$checkAll.Size = [System.Drawing.Size]::new(410, 27)
$form.Controls.Add($checkAll)

$browserList = [System.Windows.Forms.CheckedListBox]::new()
$browserList.Location = [System.Drawing.Point]::new(22, 135)
$browserList.Size = [System.Drawing.Size]::new(410, 140)
$browserList.CheckOnClick = $true
$form.Controls.Add($browserList)

$browsers = @(Get-BrowserInstallations)
foreach ($browser in $browsers) { [void]$browserList.Items.Add($browser.Name) }
$checkAll.Add_CheckedChanged({
    for ($index = 0; $index -lt $browserList.Items.Count; $index++) {
        $browserList.SetItemChecked($index, $checkAll.Checked)
    }
})

$startButton = [System.Windows.Forms.Button]::new()
$startButton.Text = 'Ativar split e abrir selecionados'
$startButton.Location = [System.Drawing.Point]::new(22, 290)
$startButton.Size = [System.Drawing.Size]::new(410, 42)
$startButton.Add_Click({
    $selected = @($browserList.CheckedIndices | ForEach-Object { $browsers[$_ ] })
    if ($selected.Count -eq 0) {
        [void][System.Windows.Forms.MessageBox]::Show('Marque pelo menos um navegador.', 'WARP Split')
        return
    }
    $startButton.Enabled = $false
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    try {
        Start-SelectedBrowsers -Browsers $selected
        [void][System.Windows.Forms.MessageBox]::Show(
            "Navegador(es) aberto(s) com perfil WARP separado.`n`nO WARP ficou no modo proxy. Para voltar, use o botão de restauração nesta janela.",
            'WARP Split',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
    }
    catch { Show-Error $_.Exception.Message }
    finally { $startButton.Enabled = $true; $form.Cursor = [System.Windows.Forms.Cursors]::Default }
})
$form.Controls.Add($startButton)

$restoreButton = [System.Windows.Forms.Button]::new()
$restoreButton.Text = 'Restaurar o modo anterior do WARP'
$restoreButton.Location = [System.Drawing.Point]::new(22, 342)
$restoreButton.Size = [System.Drawing.Size]::new(410, 38)
$restoreButton.Add_Click({
    $answer = [System.Windows.Forms.MessageBox]::Show(
        'Feche antes os navegadores abertos pelo WARP Split. Ao restaurar o modo anterior, essas janelas deixam de alcançar o proxy local.',
        'Restaurar WARP',
        [System.Windows.Forms.MessageBoxButtons]::OKCancel,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )
    if ($answer -ne [System.Windows.Forms.DialogResult]::OK) { return }
    try {
        Restore-WarpState
        [void][System.Windows.Forms.MessageBox]::Show('O modo e o estado de conexão anteriores foram restaurados.', 'WARP Split')
    }
    catch { Show-Error $_.Exception.Message }
})
$form.Controls.Add($restoreButton)

$note = [System.Windows.Forms.Label]::new()
$note.Text = 'Os perfis WARP são separados dos perfis habituais do navegador. Cookies, sessões e extensões não são compartilhados.'
$note.Location = [System.Drawing.Point]::new(22, 390)
$note.Size = [System.Drawing.Size]::new(410, 42)
$note.Font = [System.Drawing.Font]::new('Segoe UI', 8)
$form.Controls.Add($note)

if ($browsers.Count -eq 0) {
    $startButton.Enabled = $false
    $description.Text = 'Nenhum navegador suportado foi encontrado nos locais padrão.'
}

[void]$form.ShowDialog()
