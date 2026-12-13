# HW Dance PC setup
# https://rickeyren.github.io/hw-dance/setup
#
# Sets up LibreHardwareMonitor or HWiNFO64 on this Windows PC so HW Dance on a
# Mac, iPhone or iPad on the same network can read its sensors:
#   1. installs the program if it is missing (official GitHub release or winget),
#      checking the SHA-256 that GitHub publishes for every download;
#   2. turns on its sensor server (LibreHardwareMonitor: web server on 8085;
#      HWiNFO64: remote sensor server on 27007);
#   3. starts it at sign-in, as administrator, minimized to the tray;
#   4. allows the port in Windows Firewall for private networks only, and only
#      from this local subnet and Tailscale (100.64.0.0/10).
# It changes nothing else, sends nothing anywhere, and never opens a port to the
# internet. Run it again at any time: every step checks before it changes.
#
# Options (environment variables):
#   HWDANCE_PROGRAM   = lhm | hwinfo   skip the question
#   HWDANCE_AUTOSTART = 0              do not start the program at sign-in
#   HWDANCE_YES       = 1              answer yes to every question

function Invoke-HWDanceSetup {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

    $scriptUrl = 'https://rickeyren.github.io/hw-dance/setup.ps1'
    $userAgent = 'HWDance-Setup'

    # ---------- Copy (English, Simplified Chinese, Traditional Chinese) ----------
    $ui = (Get-UICulture).Name
    $lang = if ($ui -match '^zh-(TW|HK|MO|Hant)') { 2 } elseif ($ui -like 'zh*') { 1 } else { 0 }
    $copy = @{
        title        = @('HW Dance - set up this PC', 'HW Dance - 配置这台电脑', 'HW Dance - 設定這台電腦')
        choose       = @('Which program should HW Dance read?', 'HW Dance 要读取哪个程序的数据？', 'HW Dance 要讀取哪個程式的資料？')
        chooseLhm    = @('  1  LibreHardwareMonitor - free and open source, no time limit', '  1  LibreHardwareMonitor - 免费开源，没有时长限制', '  1  LibreHardwareMonitor - 免費開源，沒有時長限制')
        chooseHw     = @('  2  HWiNFO64 - the most sensors and game frame rates; the free version disconnects after about 12 hours', '  2  HWiNFO64 - 传感器最多，有游戏帧率；免费版约 12 小时断开一次', '  2  HWiNFO64 - 感測器最多，有遊戲幀率；免費版約 12 小時中斷一次')
        choosePrompt = @('Type 1 or 2 and press Enter [1]', '输入 1 或 2 后回车 [1]', '輸入 1 或 2 後按 Enter [1]')
        elevating    = @('Administrator rights are needed. Choose Yes in the window that opens; setup continues there.', '需要管理员权限。请在弹出的窗口中点「是」，配置会在新窗口里继续。', '需要系統管理員權限。請在彈出的視窗中點「是」，設定會在新視窗裡繼續。')
        elevateFail  = @('Could not get administrator rights. Right-click Start, choose Terminal (Admin), and run the command again.', '没能获得管理员权限。请右键「开始」按钮，选择「终端(管理员)」，再运行一次命令。', '沒能取得系統管理員權限。請右鍵「開始」按鈕，選擇「終端機(系統管理員)」，再執行一次命令。')
        found        = @('Found {0}', '已找到 {0}', '已找到 {0}')
        downloading  = @('Downloading {0} {1} from GitHub...', '正在从 GitHub 下载 {0} {1}…', '正在從 GitHub 下載 {0} {1}…')
        verified     = @('SHA-256 matches the value GitHub published', 'SHA-256 校验通过，与 GitHub 公布的一致', 'SHA-256 驗證通過，與 GitHub 公布的一致')
        badHash      = @('The download does not match the SHA-256 GitHub published. Nothing was installed.', '下载的文件与 GitHub 公布的 SHA-256 不一致，已停止，没有安装任何东西。', '下載的檔案與 GitHub 公布的 SHA-256 不一致，已停止，沒有安裝任何東西。')
        installedTo  = @('Installed to {0}', '已安装到 {0}', '已安裝到 {0}')
        pawnOk       = @('PawnIO driver {0} is installed', 'PawnIO 驱动 {0} 已安装', 'PawnIO 驅動程式 {0} 已安裝')
        pawnInstall  = @('Installing the PawnIO driver (signed; LibreHardwareMonitor reads the CPU and motherboard through it)...', '正在安装 PawnIO 驱动（已签名，LibreHardwareMonitor 通过它读取 CPU 和主板）…', '正在安裝 PawnIO 驅動程式（已簽章，LibreHardwareMonitor 透過它讀取 CPU 和主機板）…')
        pawnFail     = @('PawnIO did not install. CPU and motherboard sensors may be missing; LibreHardwareMonitor will offer to install it when it starts.', 'PawnIO 没有装上，CPU 和主板传感器可能缺失；LibreHardwareMonitor 启动时会再提示安装。', 'PawnIO 沒有裝上，CPU 和主機板感測器可能缺失；LibreHardwareMonitor 啟動時會再提示安裝。')
        stopping     = @('Closing {0} to change its settings...', '正在关闭 {0} 以修改设置…', '正在關閉 {0} 以修改設定…')
        serverOn     = @('Sensor server turned on (port {0})', '传感器服务已打开（端口 {0}）', '感測器服務已開啟（連接埠 {0}）')
        authOn       = @('Authentication is on in LibreHardwareMonitor. HW Dance cannot sign in yet: turn it off in Options > Remote Web Server.', 'LibreHardwareMonitor 打开了访问密码（Authentication），HW Dance 暂时无法登录：请在 Options > Remote Web Server 里关闭。', 'LibreHardwareMonitor 開啟了存取密碼（Authentication），HW Dance 暫時無法登入：請在 Options > Remote Web Server 裡關閉。')
        autostartOn  = @('Starts at sign-in, as administrator, in the tray', '登录后自动在托盘启动（管理员权限）', '登入後自動在系統匣啟動（系統管理員權限）')
        autostartOff = @('Not added to startup (HWDANCE_AUTOSTART=0)', '未加入开机启动（HWDANCE_AUTOSTART=0）', '未加入開機啟動（HWDANCE_AUTOSTART=0）')
        firewall     = @('Firewall allows TCP {0} from this network and Tailscale, on private networks only', '防火墙已放行 TCP {0}：只限本地网段和 Tailscale，只在专用网络生效', '防火牆已放行 TCP {0}：只限本地網段和 Tailscale，只在私人網路生效')
        publicNet    = @('Windows treats the network "{0}" as Public, so other devices cannot reach this PC. Make it a private network? [Y/n]', 'Windows 把网络「{0}」当作公用网络，其他设备连不上这台电脑。要把它设为专用网络吗？[Y/n]', 'Windows 把網路「{0}」當作公用網路，其他裝置連不上這台電腦。要把它設為私人網路嗎？[Y/n]')
        madePrivate  = @('"{0}" is now a private network', '「{0}」已设为专用网络', '「{0}」已設為私人網路')
        stayPublic   = @('"{0}" stays public: HW Dance can only connect after you make it private (Settings > Network & internet).', '「{0}」仍是公用网络：要在「设置 > 网络和 Internet」里改成专用网络，HW Dance 才能连上。', '「{0}」仍是公用網路：要在「設定 > 網路和網際網路」裡改成私人網路，HW Dance 才能連上。')
        starting     = @('Starting {0}...', '正在启动 {0}…', '正在啟動 {0}…')
        lhmReady     = @('LibreHardwareMonitor is serving {0} sensors', 'LibreHardwareMonitor 正在提供 {0} 个传感器', 'LibreHardwareMonitor 正在提供 {0} 個感測器')
        hwReady      = @('HWiNFO64 is listening on port {0}', 'HWiNFO64 正在端口 {0} 上提供数据', 'HWiNFO64 正在連接埠 {0} 上提供資料')
        notReady     = @('{0} did not answer on port {1} yet. If a window or prompt is open on the desktop, answer it, then run this command again.', '{0} 还没有在端口 {1} 上响应。如果桌面上有它的窗口或提示，请先处理，再运行一次这个命令。', '{0} 還沒有在連接埠 {1} 上回應。如果桌面上有它的視窗或提示，請先處理，再執行一次這個指令。')
        hwMissing    = @('HWiNFO64 is not installed and winget is not available. Install it from https://www.hwinfo.com/download/ and run this command again.', '没有找到 HWiNFO64，这台电脑也没有 winget。请从 https://www.hwinfo.com/download/ 安装后再运行一次命令。', '沒有找到 HWiNFO64，這台電腦也沒有 winget。請從 https://www.hwinfo.com/download/ 安裝後再執行一次指令。')
        winget       = @('Installing HWiNFO64 with winget...', '正在用 winget 安装 HWiNFO64…', '正在用 winget 安裝 HWiNFO64…')
        hwLimit      = @('Note: the free HWiNFO64 ends remote sessions after about 12 hours. Reopen it to continue; HW Dance marks the gap.', '提示：HWiNFO64 免费版的远程连接约 12 小时会断开，重新打开即可继续，HW Dance 会标出中断的时段。', '提示：HWiNFO64 免費版的遠端連線約 12 小時會中斷，重新開啟即可繼續，HW Dance 會標出中斷的時段。')
        done         = @('Done. Go back to HW Dance: it finds this PC on its own. If it does not, enter one of these addresses:', '完成。回到 HW Dance，它会自动找到这台电脑；如果没找到，手动输入下面任一地址：', '完成。回到 HW Dance，它會自動找到這台電腦；如果沒找到，手動輸入下面任一位址：')
        port         = @('Port: {0}', '端口：{0}', '連接埠：{0}')
        failed       = @('Setup stopped: {0}', '配置中断：{0}', '設定中斷：{0}')
        help         = @('Help: https://rickeyren.github.io/hw-dance/setup', '帮助：https://rickeyren.github.io/hw-dance/setup', '說明：https://rickeyren.github.io/hw-dance/setup')
    }
    function T([string]$key) {
        $text = $copy[$key][$lang]
        if ($args.Count -gt 0) { $text -f $args } else { $text }
    }
    function Say([string]$text) { Write-Host "  $text" }
    function Ok([string]$text) { Write-Host '  OK ' -ForegroundColor Green -NoNewline; Write-Host $text }
    function Warn([string]$text) { Write-Host '  !  ' -ForegroundColor Yellow -NoNewline; Write-Host $text }
    function Confirm-Yes([string]$question) {
        if ($env:HWDANCE_YES -eq '1') { return $true }
        $answer = Read-Host "  $question"
        return ($answer -eq '' -or $answer -match '^[yY]')
    }

    Write-Host ''
    Write-Host "  $(T title)" -ForegroundColor Cyan
    Write-Host ''

    # ---------- Which program ----------
    $program = "$env:HWDANCE_PROGRAM".ToLowerInvariant()
    if ($program -notin @('lhm', 'hwinfo')) {
        Say (T choose)
        Write-Host (T chooseLhm)
        Write-Host (T chooseHw)
        $answer = if ($env:HWDANCE_YES -eq '1') { '' } else { Read-Host "  $(T choosePrompt)" }
        $program = if ($answer.Trim() -eq '2') { 'hwinfo' } else { 'lhm' }
        Write-Host ''
    }

    # ---------- Administrator ----------
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Say (T elevating)
        $vars = "`$env:HWDANCE_PROGRAM='$program'; `$env:HWDANCE_AUTOSTART='$env:HWDANCE_AUTOSTART'; `$env:HWDANCE_YES='$env:HWDANCE_YES'"
        $run = "iex ((New-Object IO.StreamReader((iwr -UseBasicParsing '$scriptUrl').RawContentStream)).ReadToEnd())"
        try {
            Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-Command', "$vars; $run")
        } catch {
            Warn (T elevateFail)
        }
        return
    }

    # ---------- Helpers ----------
    $consoleUser = (Get-CimInstance Win32_ComputerSystem).UserName
    if (-not $consoleUser) { $consoleUser = "$env:USERDOMAIN\$env:USERNAME" }
    $autostart = $env:HWDANCE_AUTOSTART -ne '0'

    function Get-LatestAsset([string]$repo, [string]$name) {
        $release = Invoke-RestMethod -UseBasicParsing -Headers @{ 'User-Agent' = $userAgent } "https://api.github.com/repos/$repo/releases/latest"
        $asset = $release.assets | Where-Object { $_.name -eq $name } | Select-Object -First 1
        if (-not $asset) { throw "$name was not found in the latest $repo release" }
        [pscustomobject]@{ Url = $asset.browser_download_url; Digest = "$($asset.digest)"; Tag = $release.tag_name; Name = $name }
    }

    function Save-VerifiedAsset($asset, [string]$label) {
        Say (T downloading $label $asset.Tag)
        $folder = Join-Path ([IO.Path]::GetTempPath()) ('hwdance-' + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $folder | Out-Null
        $file = Join-Path $folder $asset.Name
        Invoke-WebRequest -UseBasicParsing -Headers @{ 'User-Agent' = $userAgent } -Uri $asset.Url -OutFile $file
        if ($asset.Digest -match '^sha256:([0-9a-fA-F]{64})$') {
            $actual = (Get-FileHash -Algorithm SHA256 -Path $file).Hash
            if ($actual -ne $Matches[1].ToUpperInvariant()) {
                Remove-Item -Recurse -Force $folder
                throw (T badHash)
            }
            Ok (T verified)
        }
        return $file
    }

    # -ViaShell starts the program through ShellExecute (cmd start): HWiNFO64 asks for
    # UI access, which a task cannot grant when it creates the process itself.
    function Register-SignInTask([string]$taskName, [string]$exe, [switch]$ViaShell) {
        $action = if ($ViaShell) {
            New-ScheduledTaskAction -Execute 'cmd.exe' -Argument "/c start `"`" `"$exe`"" -WorkingDirectory (Split-Path $exe)
        } else {
            New-ScheduledTaskAction -Execute $exe -WorkingDirectory (Split-Path $exe)
        }
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $consoleUser
        $taskPrincipal = New-ScheduledTaskPrincipal -UserId $consoleUser -LogonType Interactive -RunLevel Highest
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)
        Register-ScheduledTask -TaskName $taskName -TaskPath '\' -Action $action -Trigger $trigger -Principal $taskPrincipal -Settings $settings -Force | Out-Null
    }

    # Starts the program on the signed-in user's desktop, elevated, even when this
    # window runs as another administrator account.
    function Start-OnDesktop([string]$taskName, [string]$exe, [switch]$ViaShell) {
        if ($autostart) {
            Register-SignInTask $taskName $exe -ViaShell:$ViaShell
            Start-ScheduledTask -TaskName $taskName -TaskPath '\'
        } else {
            $once = "HW Dance start $([Guid]::NewGuid().ToString('N').Substring(0, 8))"
            Register-SignInTask $once $exe -ViaShell:$ViaShell
            Start-ScheduledTask -TaskName $once -TaskPath '\'
            Start-Sleep -Seconds 3
            Unregister-ScheduledTask -TaskName $once -TaskPath '\' -Confirm:$false
        }
    }

    function Set-LanFirewall([string]$ruleName, [int]$port) {
        Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
        New-NetFirewallRule -DisplayName $ruleName -Description 'Added by HW Dance setup (rickeyren.github.io/hw-dance/setup).' `
            -Direction Inbound -Protocol TCP -LocalPort $port -RemoteAddress @('LocalSubnet', '100.64.0.0/10') `
            -Profile @('Domain', 'Private') -Action Allow | Out-Null
        Ok (T firewall $port)

        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
        if ($route) {
            $netProfile = Get-NetConnectionProfile -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue
            if ($netProfile -and "$($netProfile.NetworkCategory)" -eq 'Public') {
                if (Confirm-Yes (T publicNet $netProfile.Name)) {
                    Set-NetConnectionProfile -InterfaceIndex $route.InterfaceIndex -NetworkCategory Private
                    Ok (T madePrivate $netProfile.Name)
                } else {
                    Warn (T stayPublic $netProfile.Name)
                }
            }
        }
    }

    # This PC's addresses on the local network (the one with the default route first) and on Tailscale.
    function Get-LanAddresses {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
        Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object {
                $_.IPAddress -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.)' -and
                $_.InterfaceAlias -notmatch 'vEthernet|WSL|Hyper-V|VirtualBox|VMware|Loopback|Bluetooth'
            } |
            Sort-Object @{ Expression = { if ($route -and $_.InterfaceIndex -eq $route.InterfaceIndex) { 0 } else { 1 } } }, InterfaceMetric |
            ForEach-Object { '{0,-16} {1}' -f $_.IPAddress, $_.InterfaceAlias }
    }

    function Set-IniValues([string]$path, [string]$section, [hashtable]$values) {
        $lines = New-Object System.Collections.Generic.List[string]
        if (Test-Path $path) { foreach ($line in (Get-Content -Path $path -Encoding Default)) { $lines.Add($line) } }
        $start = -1
        for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -ieq "[$section]") { $start = $i; break } }
        if ($start -lt 0) { $lines.Add("[$section]"); $start = $lines.Count - 1 }
        $end = $lines.Count
        for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i].TrimStart().StartsWith('[')) { $end = $i; break } }
        foreach ($key in $values.Keys) {
            $index = -1
            for ($i = $start + 1; $i -lt $end; $i++) { if ($lines[$i] -match "^\s*$([regex]::Escape($key))\s*=") { $index = $i; break } }
            if ($index -ge 0) { $lines[$index] = "$key=$($values[$key])" } else { $lines.Insert($end, "$key=$($values[$key])"); $end++ }
        }
        Set-Content -Path $path -Value $lines -Encoding Default
    }

    # ---------- LibreHardwareMonitor ----------
    function Install-LibreHardwareMonitor {
        $name = 'LibreHardwareMonitor'
        $running = Get-Process -Name $name -ErrorAction SilentlyContinue | Select-Object -First 1
        $exe = if ($running -and $running.Path) { $running.Path } else { Join-Path $env:ProgramFiles "$name\$name.exe" }
        if (Test-Path $exe) {
            Ok (T found $exe)
        } else {
            $zip = Save-VerifiedAsset (Get-LatestAsset 'LibreHardwareMonitor/LibreHardwareMonitor' 'LibreHardwareMonitor.zip') $name
            $dir = Split-Path $exe
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            Expand-Archive -Path $zip -DestinationPath $dir -Force
            Remove-Item -Recurse -Force (Split-Path $zip)
            if (-not (Test-Path $exe)) {
                $nested = Get-ChildItem -Path $dir -Recurse -Filter "$name.exe" | Select-Object -First 1
                if (-not $nested) { throw "$name.exe is missing from the download" }
                $exe = $nested.FullName
            }
            Get-ChildItem -Path (Split-Path $exe) -Recurse -File | Unblock-File
            Ok (T installedTo (Split-Path $exe))
        }

        # PawnIO: the signed driver LibreHardwareMonitor uses for CPU and motherboard sensors.
        $pawn = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO' -ErrorAction SilentlyContinue
        $pawnVersion = $null
        if ($pawn -and $pawn.DisplayVersion) { try { $pawnVersion = [Version]$pawn.DisplayVersion } catch { } }
        if ($pawnVersion -and $pawnVersion -ge [Version]'2.0') {
            Ok (T pawnOk $pawnVersion)
        } else {
            Say (T pawnInstall)
            try {
                $setup = Save-VerifiedAsset (Get-LatestAsset 'namazso/PawnIO.Setup' 'PawnIO_setup.exe') 'PawnIO'
                Start-Process -FilePath $setup -ArgumentList @('-install', '-silent') -Wait | Out-Null
                Remove-Item -Recurse -Force (Split-Path $setup)
                $pawn = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO' -ErrorAction SilentlyContinue
                if ($pawn) { Ok (T pawnOk $pawn.DisplayVersion) } else { Warn (T pawnFail) }
            } catch {
                Warn (T pawnFail)
            }
        }

        # LibreHardwareMonitor saves its settings when it closes, so stop it before editing them.
        $open = Get-Process -Name $name -ErrorAction SilentlyContinue
        if ($open) {
            Say (T stopping $name)
            $open | Stop-Process -Force
            Start-Sleep -Seconds 2
        }

        $configPath = Join-Path (Split-Path $exe) "$name.config"
        [xml]$config = if (Test-Path $configPath) { Get-Content -Raw -Path $configPath -Encoding UTF8 } else { '<?xml version="1.0" encoding="utf-8"?><configuration><appSettings /></configuration>' }
        $appSettings = $config.SelectSingleNode('/configuration/appSettings')
        if (-not $appSettings) {
            $appSettings = $config.CreateElement('appSettings')
            [void]$config.DocumentElement.AppendChild($appSettings)
        }
        function Get-Setting([string]$key) {
            $node = $appSettings.SelectSingleNode("add[@key='$key']")
            if ($node) { $node.GetAttribute('value') } else { $null }
        }
        function Set-Setting([string]$key, [string]$value) {
            $node = $appSettings.SelectSingleNode("add[@key='$key']")
            if (-not $node) {
                $node = $config.CreateElement('add')
                $node.SetAttribute('key', $key)
                [void]$appSettings.AppendChild($node)
            }
            $node.SetAttribute('value', $value)
        }
        $port = 8085
        $savedPort = Get-Setting 'listenerPort'
        if ($savedPort -match '^\d+$' -and [int]$savedPort -ge 1 -and [int]$savedPort -le 65535) { $port = [int]$savedPort }
        Set-Setting 'runWebServerMenuItem' 'true'
        Set-Setting 'listenerPort' "$port"
        Set-Setting 'startMinMenuItem' 'true'
        Set-Setting 'minTrayMenuItem' 'true'
        Set-Setting 'minCloseMenuItem' 'true'
        $config.Save($configPath)
        Ok (T serverOn $port)
        if ((Get-Setting 'authenticationEnabled') -eq 'true') { Warn (T authOn) }

        # The same task LibreHardwareMonitor's own "Run On Windows Startup" creates, so that menu shows it as on.
        Say (T starting $name)
        Start-OnDesktop $name $exe
        if ($autostart) { Ok (T autostartOn) } else { Say (T autostartOff) }

        Set-LanFirewall "HW Dance - LibreHardwareMonitor ($port)" $port

        $sensors = 0
        for ($i = 0; $i -lt 30 -and $sensors -eq 0; $i++) {
            Start-Sleep -Seconds 1
            try {
                $json = (Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 -Uri "http://127.0.0.1:$port/data.json").Content
                $sensors = ([regex]::Matches($json, '"SensorId"')).Count
            } catch { }
        }
        if ($sensors -gt 0) { Ok (T lhmReady $sensors) } else { Warn (T notReady $name $port) }
        return $port
    }

    # ---------- HWiNFO64 ----------
    function Install-HWiNFO64 {
        $name = 'HWiNFO64'
        $port = 27007
        $running = Get-Process -Name $name -ErrorAction SilentlyContinue | Select-Object -First 1
        $exe = if ($running -and $running.Path) { $running.Path } else { Join-Path $env:ProgramFiles "$name\$name.exe" }
        if (-not (Test-Path $exe)) {
            $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
            if (-not $winget) { Warn (T hwMissing); return $null }
            Say (T winget)
            & $winget.Source install --id REALiX.HWiNFO --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
            if (-not (Test-Path $exe)) { Warn (T hwMissing); return $null }
            Ok (T installedTo (Split-Path $exe))
        } else {
            Ok (T found $exe)
        }

        $open = Get-Process -Name $name -ErrorAction SilentlyContinue
        if ($open) {
            Say (T stopping $name)
            $open | Stop-Process -Force
            Start-Sleep -Seconds 2
        }
        # Sensors-only mode with the remote sensor server on (its default port is 27007),
        # and no welcome dialog, which would wait for a click at every sign-in.
        Set-IniValues (Join-Path (Split-Path $exe) "$name.INI") 'Settings' @{ SensorsOnly = '1'; ServerRole = '1'; ShowWelcomeAndProgress = '0' }
        Ok (T serverOn $port)

        Say (T starting $name)
        Start-OnDesktop "$name (HW Dance)" $exe -ViaShell
        if ($autostart) { Ok (T autostartOn) } else { Say (T autostartOff) }

        Set-LanFirewall "HW Dance - HWiNFO64 ($port)" $port

        $listening = $false
        for ($i = 0; $i -lt 45 -and -not $listening; $i++) {
            Start-Sleep -Seconds 1
            $listening = [bool](Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue)
        }
        if ($listening) { Ok (T hwReady $port) } else { Warn (T notReady $name $port) }
        Say (T hwLimit)
        return $port
    }

    try {
        $port = if ($program -eq 'hwinfo') { Install-HWiNFO64 } else { Install-LibreHardwareMonitor }
        if ($port) {
            Write-Host ''
            Write-Host "  $(T done)" -ForegroundColor Cyan
            foreach ($address in (Get-LanAddresses)) { Write-Host "      $address" }
            Say (T port $port)
        }
    } catch {
        Write-Host ''
        Warn (T failed $_.Exception.Message)
        Say (T help)
    }
    Write-Host ''
}

Invoke-HWDanceSetup
