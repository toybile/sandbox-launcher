$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$cfg = 'C:\Config'
$o = Get-Content "$cfg\opcoes.json" -Raw | ConvertFrom-Json
$log = "$env:USERPROFILE\preparacao.log"
Start-Transcript $log | Out-Null

function St($pct, $txt, [switch]$quiet) {
  if (-not $quiet) { $script:stPct = $pct; $script:stTxt = $txt }
  "$pct|$txt" | Set-Content 'C:\Status\status.txt' -ErrorAction SilentlyContinue
  if (-not $quiet) { "[$pct%] $txt" }
}
# Baixa com o curl do Windows (bem mais rápido que o Invoke-WebRequest), mostrando quantos MB já vieram.
# Servidores lentos acontecem: o limite é de 20 minutos e, se falhar, o app é pulado e a preparação continua.
function Get-File($url, $name) {
  $p = "$env:TEMP\$name"; Remove-Item $p -ErrorAction SilentlyContinue
  $total = 0
  try { $h = & curl.exe -sIL --connect-timeout 20 --max-time 30 -A 'Mozilla/5.0' $url 2>$null; $cl = @($h | Select-String '^content-length:\s*(\d+)' | ForEach-Object { [long]$_.Matches[0].Groups[1].Value }); if ($cl.Count) { $total = $cl[-1] } } catch {}
  $proc = Start-Process curl.exe -ArgumentList @('-L', '--fail', '-s', '-S', '--retry', '3', '--connect-timeout', '20', '--max-time', '1200', '-A', 'Mozilla/5.0', '-o', "`"$p`"", "`"$url`"") -NoNewWindow -PassThru
  $null = $proc.Handle   # sem isso o ExitCode volta vazio (peculiaridade do Start-Process -PassThru)
  $base = $script:stTxt
  while (-not $proc.WaitForExit(2000)) {
    $mb = [math]::Round(((Get-Item $p -ErrorAction SilentlyContinue).Length) / 1MB)
    $prog = $(if ($total -gt 0) { "$mb de $([math]::Round($total / 1MB)) MB" } else { "$mb MB" })
    St $script:stPct "$base - $prog" -quiet
  }
  St $script:stPct $base -quiet
  $got = (Get-Item $p -ErrorAction SilentlyContinue).Length
  if ($proc.ExitCode -ne 0 -or -not $got -or ($total -gt 0 -and $got -lt $total)) { throw "download falhou (curl $($proc.ExitCode), $got de $total bytes)" }
  $p
}
function Gh($repo, $pattern) {
  $r = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -UserAgent 'sandbox' -TimeoutSec 30
  ($r.assets | Where-Object name -match $pattern | Select-Object -First 1).browser_download_url
}
function Run-Wait($exe, $argList) {
  $p = Start-Process $exe $argList -PassThru
  if (-not $p.WaitForExit(240000)) { try { $p.Kill() } catch {}; throw 'tempo esgotado (4 min)' }
}
function Reg($path, $name, $val, $type = 'DWord') {
  if (-not (Test-Path $path)) { New-Item $path -Force | Out-Null }
  try { New-ItemProperty $path $name -Value $val -PropertyType $type -Force -ErrorAction Stop | Out-Null } catch { "Registro bloqueado: $name" }
}

$searchUrl = if ($o.busca -eq 'DuckDuckGo') { 'https://duckduckgo.com/' } else { 'https://www.google.com/' }
$apps = @($o.apps)
$pcApps = @($o.appsPc | Where-Object { $_ })
$total = [math]::Max(1, $apps.Count + $pcApps.Count)
$i = 0

St 2 'Ajustando o Windows'
if ($o.wallpaper -and (Test-Path "$cfg\wallpaper.jpg")) {
  $wp = "$env:USERPROFILE\wallpaper.jpg"
  Copy-Item "$cfg\wallpaper.jpg" $wp -Force
  Add-Type 'using System.Runtime.InteropServices; public class W { [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SystemParametersInfo(int a,int b,string c,int d); }'
  Reg 'HKCU:\Control Panel\Desktop' WallpaperStyle '10' String
  [W]::SystemParametersInfo(20, 0, $wp, 3) | Out-Null
}
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
if (-not $o.icones) { Reg $adv HideIcons 1 }
if ($o.barraLimpa) {
  Reg $adv ShowTaskViewButton 0
  Reg $adv TaskbarDa 0
  Reg $adv TaskbarMn 0
  Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' SearchboxTaskbarMode 0
  Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' AllowNewsAndInterests 0
}
if ($o.semDicas) {
  $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
  foreach ($n in 'SubscribedContent-338388Enabled','SubscribedContent-338389Enabled','SubscribedContent-310093Enabled','SubscribedContent-353698Enabled','SystemPaneSuggestionsEnabled','SoftLandingEnabled','SilentInstalledAppsEnabled') { Reg $cdm $n 0 }
  Reg $adv Start_IrisRecommendations 0
  Reg $adv Start_TrackDocs 0
  Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' ScoobeSystemSettingEnabled 0
  Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' ToastEnabled 0
}
if ($o.semDefender) {
  try { Set-MpPreference -DisableRealtimeMonitoring $true -DisableBehaviorMonitoring $true -DisableIOAVProtection $true -ErrorAction Stop } catch { "Defender: $_" }
}

$pins = @()
foreach ($a in $apps) {
  $i++
  St ([int](5 + 85 * ($i - 1) / $total)) "Instalando $a ($i de $total)"
  try {
    switch ($a) {
      'Firefox' {
        $f = Get-File 'https://download.mozilla.org/?product=firefox-latest-ssl&os=win64&lang=pt-BR' 'ff.exe'
        Run-Wait $f '/S'
        $d = 'C:\Program Files\Mozilla Firefox\distribution'; New-Item $d -ItemType Directory -Force | Out-Null
        $eng = if ($o.busca -eq 'DuckDuckGo') { 'DuckDuckGo' } else { 'Google' }
        @{ policies = @{
            DisableAppUpdate = $true; DontCheckDefaultBrowser = $true; DisableTelemetry = $true
            DisableFirefoxStudies = $true; DisablePocket = $true; DisableProfileImport = $true
            OverrideFirstRunPage = ''; OverridePostUpdatePage = ''; NoDefaultBookmarks = $true
            UserMessaging = @{ ExtensionRecommendations = $false; FeatureRecommendations = $false; UrlbarInterventions = $false; SkipOnboarding = $true; MoreFromMozilla = $false }
            FirefoxHome = @{ Search = $true; TopSites = $false; SponsoredTopSites = $false; Highlights = $false; Pocket = $false; SponsoredPocket = $false; Snippets = $false; Locked = $true }
            Homepage = @{ URL = $searchUrl; StartPage = 'homepage'; Locked = $false }
            SearchEngines = @{ Default = $eng }
            Preferences = @{
              'browser.aboutwelcome.enabled' = @{ Value = $false; Status = 'locked' }
              'browser.startup.homepage_override.mstone' = @{ Value = 'ignore'; Status = 'locked' }
              'datareporting.policy.dataSubmissionPolicyBypassNotification' = @{ Value = $true; Status = 'locked' }
            }
        } } | ConvertTo-Json -Depth 6 | Set-Content "$d\policies.json" -Encoding utf8
      }
      'Chrome' {
        $f = Get-File 'https://dl.google.com/chrome/install/latest/chrome_installer.exe' 'chrome.exe'
        Run-Wait $f '/silent /install'
        $k = 'HKLM:\SOFTWARE\Policies\Google\Chrome'
        Reg $k DefaultBrowserSettingEnabled 0; Reg $k PromotionalTabsEnabled 0; Reg $k BrowserSignin 0
        Reg $k MetricsReportingEnabled 0; Reg $k PrivacySandboxPromptEnabled 0; Reg $k SyncDisabled 1
        Reg $k RestoreOnStartup 4
        Reg "$k\RestoreOnStartupURLs" '1' $searchUrl String
        Reg $k HomepageLocation $searchUrl String
        if ($o.busca -eq 'DuckDuckGo') {
          Reg $k DefaultSearchProviderEnabled 1; Reg $k DefaultSearchProviderName 'DuckDuckGo' String
          Reg $k DefaultSearchProviderSearchURL 'https://duckduckgo.com/?q={searchTerms}' String
        }
        $ud = "$env:LOCALAPPDATA\Google\Chrome\User Data"; New-Item $ud -ItemType Directory -Force | Out-Null
        New-Item "$ud\First Run" -ItemType File -Force | Out-Null
      }
      '7-Zip' {
        $h = (Invoke-WebRequest https://www.7-zip.org/download.html -UseBasicParsing -TimeoutSec 30).Content
        $f = Get-File ('https://www.7-zip.org/' + ([regex]::Match($h, 'a/7z\d+-x64\.exe')).Value) '7z.exe'
        Run-Wait $f '/S'
      }
      'VLC' {
        $h = (Invoke-WebRequest https://download.videolan.org/pub/videolan/vlc/last/win64/ -UseBasicParsing -TimeoutSec 30).Content
        $n = ([regex]::Match($h, 'vlc-[\d\.]+-win64\.msi')).Value
        $f = Get-File "https://download.videolan.org/pub/videolan/vlc/last/win64/$n" 'vlc.msi'
        Run-Wait msiexec "/i `"$f`" /qn"
        $w = 0; while (-not (Test-Path 'C:\Program Files\VideoLAN\VLC\vlc.exe') -and $w -lt 90) { Start-Sleep 3; $w += 3 }
        "VLC: arquivo $((Get-Item $f).Length) bytes, esperou $w s"
        New-Item "$env:APPDATA\vlc" -ItemType Directory -Force | Out-Null
        "[General]`nqt-privacy-ask=false" | Set-Content "$env:APPDATA\vlc\vlc-qt-interface.ini"
        "[qt]`nqt-privacy-ask=0`nqt-updates-notif=0`n[core]`nmetadata-network-access=0" | Set-Content "$env:APPDATA\vlc\vlcrc"
      }
      'Notepad++' {
        $f = Get-File (Gh 'notepad-plus-plus/notepad-plus-plus' 'Installer\.x64\.exe$') 'npp.exe'
        Run-Wait $f '/S'
      }
      'WinRAR' {
        $h = (Invoke-WebRequest https://www.rarlab.com/download.htm -UseBasicParsing -TimeoutSec 30).Content
        $f = Get-File ('https://www.rarlab.com/rar/' + ([regex]::Match($h, 'winrar-x64-\d+\.exe')).Value) 'winrar.exe'
        Run-Wait $f '/S'
      }
      'Sysinternals' {
        $d = 'C:\Tools'; New-Item $d -ItemType Directory -Force | Out-Null
        foreach ($t in 'procexp64.exe', 'Procmon64.exe', 'Autoruns64.exe', 'tcpview64.exe') { Invoke-WebRequest "https://live.sysinternals.com/$t" -OutFile "$d\$t" -UseBasicParsing -TimeoutSec 120 }
        foreach ($k in 'Process Explorer', 'Process Monitor', 'AutoRuns', 'TCPView') { Reg "HKCU:\Software\Sysinternals\$k" EulaAccepted 1 }
        $s = New-Object -ComObject WScript.Shell
        $sm = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Sysinternals"; New-Item $sm -ItemType Directory -Force | Out-Null
        foreach ($t in @(@('Process Explorer','procexp64.exe'), @('Process Monitor','Procmon64.exe'), @('Autoruns','Autoruns64.exe'), @('TCPView','tcpview64.exe'))) {
          $l = $s.CreateShortcut("$sm\$($t[0]).lnk"); $l.TargetPath = "$d\$($t[1])"; $l.Save()
        }
      }
      'Python' {
        $f = Get-File 'https://www.nuget.org/api/v2/package/python' 'python.zip'
        Expand-Archive $f "$env:TEMP\pyzip" -Force
        Copy-Item "$env:TEMP\pyzip\tools" 'C:\Python' -Recurse -Force
        [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'User') + ';C:\Python;C:\Python\Scripts', 'User')
        $l = (New-Object -ComObject WScript.Shell).CreateShortcut("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Python.lnk"); $l.TargetPath = 'C:\Python\python.exe'; $l.Save()
        & 'C:\Python\python.exe' --version
      }
      'Git' {
        $f = Get-File (Gh 'git-for-windows/git' '64-bit\.exe$') 'git.exe'
        Run-Wait $f '/VERYSILENT /NORESTART /SUPPRESSMSGBOXES'
      }
      'Node.js' {
        $v = ((Invoke-RestMethod https://nodejs.org/dist/index.json -TimeoutSec 30) | Where-Object lts | Select-Object -First 1).version
        $f = Get-File "https://nodejs.org/dist/$v/node-$v-x64.msi" 'node.msi'
        Run-Wait msiexec "/i `"$f`" /qn"
      }
      'Obsidian' {
        $f = Get-File (Gh 'obsidianmd/obsidian-releases' '^Obsidian-[\d\.]+\.exe$') 'obsidian.exe'
        Run-Wait $f '/S'
      }
      'Discord' {
        $f = Get-File 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64' 'discord.exe'
        Run-Wait $f '-s'
      }
    }
    "$a instalado"
  } catch { "$a falhou: $_" }
}

# Apps do PC: winget primeiro; se falhar, a pasta do PC (só leitura) ou o instalador escolhido
function Get-Winget {
  $wg = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
  if (Test-Path $wg) { return $wg }
  if ($script:wingetFailed) { return $null }
  try {
    St ([int](5 + 85 * $i / $total)) 'Preparando o winget'
    $r = Invoke-RestMethod 'https://api.github.com/repos/microsoft/winget-cli/releases/latest' -UserAgent 'sandbox' -TimeoutSec 30
    $bundle = Get-File ($r.assets | Where-Object name -match '\.msixbundle$' | Select-Object -First 1).browser_download_url 'winget.msixbundle'
    $deps = Get-File ($r.assets | Where-Object name -match 'Dependencies\.zip$' | Select-Object -First 1).browser_download_url 'wgdeps.zip'
    Expand-Archive $deps "$env:TEMP\wgdeps" -Force
    Get-ChildItem "$env:TEMP\wgdeps" -Recurse -Filter *.appx | Where-Object { $_.FullName -match 'x64' } | ForEach-Object { Add-AppxPackage $_.FullName -ErrorAction SilentlyContinue }
    Add-AppxPackage $bundle
    if (Test-Path $wg) { $u = Start-Process $wg 'source update --disable-interactivity' -PassThru -WindowStyle Hidden; [void]$u.WaitForExit(180000); "winget source update: $($u.ExitCode)"; return $wg }
  } catch { "winget: $_" }
  $script:wingetFailed = $true; $null
}
$pcLinks = @{}
foreach ($a in $pcApps) {
  $i++
  St ([int](5 + 85 * ($i - 1) / $total)) "Instalando $($a.n) ($i de $total)"
  $ok = $false
  try {
    if ($a.id) {
      $wg = Get-Winget | Where-Object { $_ -like '*winget.exe' } | Select-Object -Last 1
      if ($wg) {
        $p = Start-Process $wg "install --id `"$($a.id)`" -e --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity" -PassThru -WindowStyle Hidden
        if (-not $p.WaitForExit(600000)) { try { $p.Kill() } catch {} }
        $ok = ($p.ExitCode -eq 0); "$($a.n) via winget: codigo $($p.ExitCode)"
      }
    }
    if (-not $ok -and $a.pasta -and $a.exe -and (Test-Path (Join-Path $a.pasta $a.exe))) {
      $lnk = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\$($a.n -replace '[\\/:*?""<>|]', '').lnk"
      $l = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk); $l.TargetPath = Join-Path $a.pasta $a.exe; $l.WorkingDirectory = $a.pasta; $l.Save()
      $pcLinks[$a.n] = $lnk; $ok = $true; "$($a.n): usando a pasta do PC"
    }
    if (-not $ok -and $a.arquivo -and (Test-Path $a.arquivo)) {
      if ($a.arquivo -match '\.msi$') { Run-Wait msiexec "/i `"$($a.arquivo)`" /qn"; "$($a.n): instalador msi" }
      else { Start-Process $a.arquivo; "$($a.n): instalador aberto para concluir na tela" }
      $ok = $true
    }
    if (-not $ok) { "$($a.n) falhou: sem winget, pasta ou instalador" }
  } catch { "$($a.n) falhou: $_" }
}

St 92 'Arrumando a barra de tarefas'
$names = @{
  'Firefox' = 'Firefox'; 'Chrome' = 'Google Chrome'; '7-Zip' = '7-Zip File Manager'; 'VLC' = 'VLC media player'
  'Notepad++' = 'Notepad++'; 'WinRAR' = 'WinRAR'; 'Sysinternals' = 'Process Explorer'; 'Python' = 'Python'
  'Git' = 'Git Bash'; 'Node.js' = 'Node.js command prompt'; 'Obsidian' = 'Obsidian'; 'Discord' = 'Discord'
}
$roots = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs"
$entries = @()
$pcNames = @($pcApps | ForEach-Object { $_.n })
foreach ($a in @($o.fixar)) {
  if ($pcNames -contains $a) {
    $lnk = if ($pcLinks[$a]) { Get-Item $pcLinks[$a] } else { Get-ChildItem $roots -Recurse -Filter "*$a*.lnk" -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'unins|uninstall|desinst' } | Select-Object -First 1 }
    if ($lnk) { $entries += "<taskbar:DesktopApp DesktopApplicationLinkPath=`"$($lnk.FullName)`" />" } else { "Atalho de $a nao encontrado" }
    continue
  }
  if ($apps -notcontains $a -or -not $names[$a]) { continue }
  $lnk = Get-ChildItem $roots -Recurse -Filter "$($names[$a]).lnk" -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($lnk) { $entries += "<taskbar:DesktopApp DesktopApplicationLinkPath=`"$($lnk.FullName)`" />" } else { "Atalho de $a nao encontrado" }
}
if (-not $o.semEdge) { $entries += '<taskbar:DesktopApp DesktopApplicationID="MSEdge" />' }
$xml = @"
<?xml version="1.0" encoding="utf-8"?>
<LayoutModificationTemplate xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification" xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout" xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout" xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout" Version="1">
  <CustomTaskbarLayoutCollection PinListPlacement="Replace">
    <defaultlayout:TaskbarLayout>
      <taskbar:TaskbarPinList>
        $($entries -join "`n        ")
      </taskbar:TaskbarPinList>
    </defaultlayout:TaskbarLayout>
  </CustomTaskbarLayoutCollection>
</LayoutModificationTemplate>
"@
$lay = 'C:\Windows\TaskbarLayout.xml'
$xml | Set-Content $lay -Encoding utf8
Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' StartLayoutFile $lay ExpandString
Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' LockedStartLayout 1
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband' -Recurse -Force -ErrorAction SilentlyContinue
$up = "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"
Get-ChildItem $up -Filter 'File Explorer (*' -ErrorAction SilentlyContinue | Remove-Item -Force
if ($o.semEdge) { Get-ChildItem $up -Filter '*Edge*.lnk' -ErrorAction SilentlyContinue | Remove-Item -Force }
if ($o.semEdge) { Get-ChildItem 'C:\Users\Public\Desktop', "$env:USERPROFILE\Desktop" -Filter '*Edge*.lnk' -ErrorAction SilentlyContinue | Remove-Item -Force }
Stop-Process -Name explorer -Force
Start-Sleep 4
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
Start-Sleep 4
Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' LockedStartLayout 0

if ($o.share) { Start-Process explorer "$env:USERPROFILE\Desktop\Compartilhado" }
if (($apps -contains 'Firefox') -and (Test-Path 'C:\Program Files\Mozilla Firefox\firefox.exe')) { Start-Process 'C:\Program Files\Mozilla Firefox\firefox.exe' }
elseif ($apps -contains 'Chrome') { Start-Process 'C:\Program Files\Google\Chrome\Application\chrome.exe' }

St 100 'Pronto'
"Taskbar XML:"; Get-Content $lay
"Barra fixada: "; Get-ChildItem "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar" -ErrorAction SilentlyContinue | ForEach-Object Name
"Apps instalados:"; foreach ($p in 'C:\Program Files\Mozilla Firefox\firefox.exe','C:\Program Files\Google\Chrome\Application\chrome.exe','C:\Program Files\7-Zip\7zFM.exe','C:\Program Files\VideoLAN\VLC\vlc.exe') { "$p : $(Test-Path $p)" }
Stop-Transcript | Out-Null
Copy-Item $log 'C:\Status\preparacao.log' -Force -ErrorAction SilentlyContinue
