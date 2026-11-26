Add-Type -AssemblyName PresentationFramework
$name = 'Sandbox Launcher'
$dest = Join-Path $env:LOCALAPPDATA "Programs\$name"
$data = Join-Path $env:LOCALAPPDATA $name
# SANDBOX_LAUNCHER_SILENT=1 responde Sim a tudo (testes e instalação automática)
function Msg($t, $b = 'OK', $i = 'Information') { if ($env:SANDBOX_LAUNCHER_SILENT) { Write-Host "[$b] $t"; return $(if ($b -eq 'YesNo') { 'Yes' } else { 'OK' }) }; [Windows.MessageBox]::Show($t, $name, $b, $i) }

if ((Msg "Desinstalar o ${name}?" 'YesNo' 'Question') -ne 'Yes') { exit }
$keep = (Msg 'Manter suas predefinições salvas, para usar se instalar de novo?' 'YesNo' 'Question') -eq 'Yes'

Get-Content "$dest\atalhos.txt" -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item $_ -Force -ErrorAction SilentlyContinue }
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SandboxLauncher' -Recurse -Force -ErrorAction SilentlyContinue
if (-not $keep) { Remove-Item $data -Recurse -Force -ErrorAction SilentlyContinue }
# A pasta do programa é apagada depois que este script termina
Start-Process cmd.exe -WindowStyle Hidden -ArgumentList '/c', "timeout /t 2 >nul & rmdir /s /q `"$dest`""
Msg "$name desinstalado. A pasta compartilhada e o Windows Sandbox continuam no PC."
