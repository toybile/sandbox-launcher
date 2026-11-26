Add-Type -AssemblyName PresentationFramework
$ErrorActionPreference = 'Stop'
$name  = 'Sandbox Launcher'
$dest  = Join-Path $env:LOCALAPPDATA "Programs\$name"
$src   = Join-Path $PSScriptRoot 'src'
# SANDBOX_LAUNCHER_SILENT=1 responde Sim a tudo (testes e instalação automática)
function Msg($t, $b = 'OK', $i = 'Information') { if ($env:SANDBOX_LAUNCHER_SILENT) { Write-Host "[$b] $t"; return $(if ($b -eq 'YesNo') { 'Yes' } else { 'OK' }) }; [Windows.MessageBox]::Show($t, $name, $b, $i) }

try {
  if ([Environment]::OSVersion.Version.Build -lt 22000) { Msg 'O Sandbox Launcher precisa do Windows 11.' 'OK' 'Error'; exit 1 }

  if (-not (Test-Path "$env:WINDIR\System32\WindowsSandbox.exe")) {
    $ed = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').EditionID
    if ($ed -match 'Core') { Msg "O Windows Sandbox não existe na edição Home do Windows (a sua é $ed). Ele precisa do Windows 11 Pro, Enterprise ou Education." 'OK' 'Error'; exit 1 }
    if ((Msg "O Windows Sandbox ainda não está ativado.`n`nAtivar agora? O Windows vai pedir permissão de administrador e depois será preciso reiniciar o PC." 'YesNo' 'Question') -eq 'Yes') {
      Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList '-NoProfile', '-Command', 'Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All -NoRestart'
    }
  }

  New-Item -ItemType Directory -Force $dest | Out-Null
  Copy-Item "$src\*" $dest -Recurse -Force
  Copy-Item (Join-Path $PSScriptRoot 'uninstall.ps1') $dest -Force

  $conhost = "$env:WINDIR\System32\conhost.exe"
  $run = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dest\SandboxLauncher.ps1`""
  $ws = New-Object -ComObject WScript.Shell
  $links = @((Join-Path ([Environment]::GetFolderPath('Programs')) "$name.lnk"))
  if ((Msg 'Criar um atalho na Área de Trabalho também?' 'YesNo' 'Question') -eq 'Yes') { $links += (Join-Path ([Environment]::GetFolderPath('Desktop')) "$name.lnk") }
  foreach ($l in $links) {
    $s = $ws.CreateShortcut($l); $s.TargetPath = $conhost; $s.Arguments = $run
    $s.IconLocation = "$env:WINDIR\System32\WindowsSandbox.exe,0"; $s.Description = 'Abre o Windows Sandbox já configurado'; $s.Save()
  }
  $links | Set-Content "$dest\atalhos.txt" -Encoding utf8

  $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SandboxLauncher"
  New-Item $k -Force | Out-Null
  $ver = (Get-Content (Join-Path $PSScriptRoot 'VERSION') -ErrorAction SilentlyContinue | Select-Object -First 1)
  @{ DisplayName = $name; DisplayVersion = "$ver"; Publisher = 'toybile'; InstallLocation = $dest; NoModify = 1; NoRepair = 1
     DisplayIcon = "$env:WINDIR\System32\WindowsSandbox.exe"
     UninstallString = "$conhost --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dest\uninstall.ps1`"" }.GetEnumerator() |
    ForEach-Object { New-ItemProperty $k $_.Key -Value $_.Value -Force | Out-Null }

  $restart = -not (Test-Path "$env:WINDIR\System32\WindowsSandbox.exe")
  if ($restart) { Msg "Instalado. Reinicie o PC para terminar de ativar o Windows Sandbox; depois procure `"$name`" no menu Iniciar." }
  elseif ((Msg "Instalado. Abrir o $name agora?" 'YesNo' 'Question') -eq 'Yes') { Start-Process $conhost $run }
} catch {
  Msg "A instalação falhou:`n`n$_" 'OK' 'Error'; exit 1
}
