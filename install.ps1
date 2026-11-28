Add-Type -AssemblyName PresentationFramework
$ErrorActionPreference = 'Stop'
$name  = 'Sandbox Launcher'
$dest  = Join-Path $env:LOCALAPPDATA "Programs\$name"
$src   = Join-Path $PSScriptRoot 'src'
# SANDBOX_LAUNCHER_SILENT=1 responde Sim a tudo (testes e instalação automática)
# Mensagens no idioma do Windows, com os textos de idiomas.tsv
$tsv = Join-Path $src 'idiomas.tsv'; $col = [array]::IndexOf(@('pt', 'en', 'es', 'fr', 'de', 'it'), [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName); if ($col -lt 0) { $col = 1 }
$tr = @{}; if ($col -gt 0 -and (Test-Path $tsv)) { foreach ($ln in [IO.File]::ReadAllLines($tsv, [Text.Encoding]::UTF8)) { $p = $ln.Split("`t"); if ($p.Count -ge 6) { $tr[$p[0]] = $p[$col] } } }
function T($s) { $o = $(if ($tr.ContainsKey($s)) { $tr[$s] } else { $s }); $o.Replace('\n', "`n") }
function Msg($t, $b = 'OK', $i = 'Information') { if ($env:SANDBOX_LAUNCHER_SILENT) { Write-Host "[$b] $t"; return $(if ($b -eq 'YesNo') { 'Yes' } else { 'OK' }) }; [Windows.MessageBox]::Show($t, $name, $b, $i) }

try {
  if ([Environment]::OSVersion.Version.Build -lt 22000) { Msg (T 'O Sandbox Launcher precisa do Windows 11.') 'OK' 'Error'; exit 1 }

  if (-not (Test-Path "$env:WINDIR\System32\WindowsSandbox.exe")) {
    $ed = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').EditionID
    if ($ed -match 'Core') { Msg (T 'O Windows Sandbox não existe na edição Home do Windows. Ele precisa do Windows 11 Pro, Enterprise ou Education.\n\nNada foi instalado.') 'OK' 'Error'; exit 1 }
    if ((Msg (T 'O Windows Sandbox ainda não está ativado.\n\nAtivar agora? O Windows vai pedir permissão de administrador e depois será preciso reiniciar o PC.') 'YesNo' 'Question') -eq 'Yes') {
      Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList '-NoProfile', '-Command', 'Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All -NoRestart'
    }
  }

  New-Item -ItemType Directory -Force $dest | Out-Null
  Copy-Item "$src\*" $dest -Recurse -Force
  Copy-Item (Join-Path $PSScriptRoot 'uninstall.ps1') $dest -Force
  # Tira a marca de "baixado da internet" dos arquivos copiados, para o Windows não barrar o programa depois
  Get-ChildItem $dest -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

  $conhost = "$env:WINDIR\System32\conhost.exe"
  $run = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dest\SandboxLauncher.ps1`""
  $ws = New-Object -ComObject WScript.Shell
  $links = @((Join-Path ([Environment]::GetFolderPath('Programs')) "$name.lnk"))
  if ((Msg (T 'Criar um atalho na Área de Trabalho também?') 'YesNo' 'Question') -eq 'Yes') { $links += (Join-Path ([Environment]::GetFolderPath('Desktop')) "$name.lnk") }
  foreach ($l in $links) {
    $s = $ws.CreateShortcut($l); $s.TargetPath = $conhost; $s.Arguments = $run
    $s.IconLocation = "$dest\icone.ico,0"; $s.Description = 'Abre o Windows Sandbox já configurado'; $s.Save()
  }
  $links | Set-Content "$dest\atalhos.txt" -Encoding utf8

  $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SandboxLauncher"
  New-Item $k -Force | Out-Null
  $ver = (Get-Content (Join-Path $PSScriptRoot 'VERSION') -ErrorAction SilentlyContinue | Select-Object -First 1)
  @{ DisplayName = $name; DisplayVersion = "$ver"; Publisher = 'toybile'; InstallLocation = $dest; NoModify = 1; NoRepair = 1
     DisplayIcon = "$dest\icone.ico"
     UninstallString = "$conhost --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dest\uninstall.ps1`"" }.GetEnumerator() |
    ForEach-Object { New-ItemProperty $k $_.Key -Value $_.Value -Force | Out-Null }

  $restart = -not (Test-Path "$env:WINDIR\System32\WindowsSandbox.exe")
  if ($restart) { Msg (T 'Instalado. Reinicie o PC para terminar de ativar o Windows Sandbox; depois procure "Sandbox Launcher" no menu Iniciar.') }
  elseif ((Msg (T 'Instalado. Abrir o Sandbox Launcher agora?') 'YesNo' 'Question') -eq 'Yes') { Start-Process $conhost $run }
} catch {
  Msg "$(T 'A instalação falhou:')`n`n$_" 'OK' 'Error'; exit 1
}
