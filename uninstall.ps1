Add-Type -AssemblyName PresentationFramework
$name = 'Sandbox Launcher'
$dest = Join-Path $env:LOCALAPPDATA "Programs\$name"
$data = Join-Path $env:LOCALAPPDATA $name
# SANDBOX_LAUNCHER_SILENT=1 answers Yes to everything (tests and unattended installs)
# Messages in the Windows language, using the strings in languages.tsv
$tsv = Join-Path $dest 'languages.tsv'; $col = [array]::IndexOf(@('pt', 'en', 'es', 'fr', 'de', 'it'), [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName); if ($col -lt 0) { $col = 1 }
$tr = @{}; if ($col -gt 0 -and (Test-Path $tsv)) { foreach ($ln in [IO.File]::ReadAllLines($tsv, [Text.Encoding]::UTF8)) { $p = $ln.Split("`t"); if ($p.Count -ge 6) { $tr[$p[0]] = $p[$col] } } }
function T($s) { $o = $(if ($tr.ContainsKey($s)) { $tr[$s] } else { $s }); $o.Replace('\n', "`n") }
function Msg($t, $b = 'OK', $i = 'Information') { if ($env:SANDBOX_LAUNCHER_SILENT) { Write-Host "[$b] $t"; return $(if ($b -eq 'YesNo') { 'Yes' } else { 'OK' }) }; [Windows.MessageBox]::Show($t, $name, $b, $i) }

if ((Msg (T 'Desinstalar o Sandbox Launcher?') 'YesNo' 'Question') -ne 'Yes') { exit }
$keep = (Msg (T 'Manter suas predefinições salvas, para usar se instalar de novo?') 'YesNo' 'Question') -eq 'Yes'

Get-Content "$dest\atalhos.txt" -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item $_ -Force -ErrorAction SilentlyContinue }
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SandboxLauncher' -Recurse -Force -ErrorAction SilentlyContinue
if (-not $keep) { Remove-Item $data -Recurse -Force -ErrorAction SilentlyContinue }
# Hidden folder the Sandbox uses to receive the settings and report progress (recreated on every launch)
Remove-Item (Join-Path $env:USERPROFILE '.sandbox-launcher') -Recurse -Force -ErrorAction SilentlyContinue
# The program folder is deleted after this script ends
Start-Process cmd.exe -WindowStyle Hidden -ArgumentList '/c', "timeout /t 2 >nul & rmdir /s /q `"$dest`""
Msg (T 'Sandbox Launcher desinstalado. A pasta compartilhada e o Windows Sandbox continuam no PC.')
