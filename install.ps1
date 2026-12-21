Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$ErrorActionPreference = 'Stop'
$name  = 'Sandbox Launcher'
$dest  = Join-Path $env:LOCALAPPDATA "Programs\$name"
$src   = Join-Path $PSScriptRoot 'src'
$conhost = "$env:WINDIR\System32\conhost.exe"
$run = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dest\SandboxLauncher.ps1`""

# Messages in the Windows language, using the strings in languages.tsv (SANDBOX_INSTALL_LANG forces a language, for tests)
$codes = @('pt', 'en', 'es', 'fr', 'de', 'it')
$col = [array]::IndexOf($codes, [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName); if ($col -lt 0) { $col = 1 }
if ($env:SANDBOX_INSTALL_LANG) { $col = [array]::IndexOf($codes, $env:SANDBOX_INSTALL_LANG) }
$tsv = Join-Path $src 'languages.tsv'
$tr = @{}; if ($col -gt 0 -and (Test-Path $tsv)) { foreach ($ln in [IO.File]::ReadAllLines($tsv, [Text.Encoding]::UTF8)) { $p = $ln.Split("`t"); if ($p.Count -ge 6) { $tr[$p[0]] = $p[$col] } } }
function T($s) { $o = $(if ($tr.ContainsKey($s)) { $tr[$s] } else { $s }); $o.Replace('\n', "`n") }

# ---------- PC check ----------
# SANDBOX_INSTALL_FAKE (JSON) simulates another PC in tests: {"build":19045,"ed":"Core","sb":false,"hv":false,"fw":false}
function Get-Checks {
  $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
  $build = [Environment]::OSVersion.Version.Build
  $ed = "$($cv.EditionID)"
  $hasSb = Test-Path "$env:WINDIR\System32\WindowsSandbox.exe"
  $hv = [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).HypervisorPresent
  $fw = [bool](Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).VirtualizationFirmwareEnabled
  if ($env:SANDBOX_INSTALL_FAKE) { $f = $env:SANDBOX_INSTALL_FAKE | ConvertFrom-Json; if ($f.build) { $build = $f.build }; if ($f.ed) { $ed = $f.ed }; if ($null -ne $f.sb) { $hasSb = $f.sb }; if ($null -ne $f.hv) { $hv = $f.hv }; if ($null -ne $f.fw) { $fw = $f.fw } }
  $isHome = $ed -match 'Core'
  $edName = $(if ($isHome) { 'Home' } elseif ($ed -match 'Enterprise') { 'Enterprise' } elseif ($ed -match 'Education') { 'Education' } elseif ($ed -match 'Professional') { 'Pro' } else { $ed })
  $virtOk = $hv -or $fw
  $win11 = $build -ge 22000
  @(
    @{ id = 'win'; t = 'Windows 11'; ok = $(if ($win11) { 'ok' } else { 'no' })
       d = $(if ($win11) { (T 'Versão {0}').Replace('{0}', "$build") } else { T 'Este PC tem uma versão anterior. O Sandbox Launcher precisa do Windows 11.' }) }
    @{ id = 'ed'; t = 'Edição com o Windows Sandbox'; ok = $(if ($isHome) { 'no' } else { 'ok' })
       d = $(if ($isHome) { T 'O Windows 11 Home não tem o Sandbox. Ele vem no Pro, Enterprise ou Education.' } else { "Windows $edName" }) }
    @{ id = 'virt'; t = 'Virtualização'; ok = $(if ($virtOk) { 'ok' } else { 'warn' })
       d = $(if ($virtOk) { T 'Ligada' } else { T 'Parece desligada. Se o Sandbox não abrir, ligue Intel VT-x ou AMD-V na BIOS.' }) }
    @{ id = 'sb'; t = 'Windows Sandbox'; ok = $(if ($isHome) { 'no' } elseif ($hasSb) { 'ok' } else { 'warn' })
       d = $(if ($isHome) { T 'Não disponível nesta edição' } elseif ($hasSb) { T 'Ativado' } else { T 'Desligado. O instalador pode ativar para você.' }) }
  )
}

# ---------- Install ----------
function Install-Files($desk) {
  New-Item -ItemType Directory -Force $dest | Out-Null
  # On update, clear the previous version's files first (some were renamed between versions); user data lives elsewhere
  Get-ChildItem $dest -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
  Copy-Item "$src\*" $dest -Recurse -Force
  Copy-Item (Join-Path $PSScriptRoot 'uninstall.ps1') $dest -Force
  # Remove the "downloaded from the internet" mark from the copied files, so Windows doesn't block the program later
  Get-ChildItem $dest -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
  $ws = New-Object -ComObject WScript.Shell
  $links = @((Join-Path ([Environment]::GetFolderPath('Programs')) "$name.lnk"))
  if ($desk) { $links += (Join-Path ([Environment]::GetFolderPath('Desktop')) "$name.lnk") }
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
}
$enableCmd = 'Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All -NoRestart'

# SANDBOX_LAUNCHER_SILENT=1 installs without a window, with the default options (tests and unattended installs)
if ($env:SANDBOX_LAUNCHER_SILENT) {
  $bad = @(Get-Checks | Where-Object { $_.ok -eq 'no' }); if ($bad) { Write-Host "Bloqueado: $($bad[0].d)"; exit 1 }
  Install-Files $false; Write-Host 'Instalado'; exit 0
}

# ---------- Window ----------
$dark = $false; try { $dark = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction Stop).AppsUseLightTheme -eq 0 } catch {}
if ($env:SANDBOX_INSTALL_DARK) { $dark = $env:SANDBOX_INSTALL_DARK -eq '1' }
$P = $(if ($dark) { @{ Bg = '#202020'; Card = '#2B2B2B'; Line = '#3A3A3A'; Fg = '#FFFFFF'; Sub = '#C5C5C5'; Acc = '#4CC2FF'; AccFg = '#000000'; Btn = '#373737'; Ok = '#6CCB5F'; Warn = '#FCE100'; No = '#FF99A4'; WarnBg = '#433519'; NoBg = '#442726' } }
             else { @{ Bg = '#F3F3F3'; Card = '#FFFFFF'; Line = '#E5E5E5'; Fg = '#1A1A1A'; Sub = '#5F5F5F'; Acc = '#005FB8'; AccFg = '#FFFFFF'; Btn = '#FBFBFB'; Ok = '#0F7B0F'; Warn = '#9D5D00'; No = '#C42B1C'; WarnBg = '#FFF4CE'; NoBg = '#FDE7E9' } })
function Br($h) { New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($h)) }

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Width="480" SizeToContent="Height" ResizeMode="NoResize" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI Variable Text, Segoe UI" Background="$($P.Bg)" Foreground="$($P.Fg)" UseLayoutRounding="True">
  <Grid x:Name="Root" Background="$($P.Bg)">
    <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <StackPanel Margin="28,24,28,22">
      <StackPanel Orientation="Horizontal" Margin="0,0,0,20">
        <Image x:Name="Logo" Width="40" Height="40" Margin="0,0,14,0" VerticalAlignment="Center"/>
        <StackPanel VerticalAlignment="Center" MaxWidth="350">
          <TextBlock x:Name="Title" FontSize="22" FontWeight="SemiBold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
          <TextBlock x:Name="Sub" FontSize="12" Foreground="$($P.Sub)" Margin="0,2,0,0" TextWrapping="Wrap"/>
        </StackPanel>
      </StackPanel>
      <StackPanel x:Name="Page"/>
    </StackPanel>
    <Border Grid.Row="1" Background="$($P.Card)" BorderBrush="$($P.Line)" BorderThickness="0,1,0,0" Padding="28,16">
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button x:Name="B2" MinWidth="110" Height="32" Margin="0,0,8,0" Background="$($P.Btn)" Foreground="$($P.Fg)" BorderBrush="$($P.Line)"/>
        <Button x:Name="B1" MinWidth="130" Height="32" Background="$($P.Acc)" Foreground="$($P.AccFg)" BorderBrush="$($P.Acc)" FontWeight="SemiBold"/>
      </StackPanel>
    </Border>
  </Grid>
</Window>
"@
$w = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$c = @{}; foreach ($n in 'Root', 'Logo', 'Title', 'Sub', 'Page', 'B1', 'B2') { $c[$n] = $w.FindName($n) }
$w.Title = (T 'Instalar o Sandbox Launcher')
try { $ico = [Uri](Join-Path $src 'icone.ico'); $dec = New-Object Windows.Media.Imaging.IconBitmapDecoder $ico, 'None', 'OnLoad'; $big = $dec.Frames | Sort-Object PixelWidth -Descending | Select-Object -First 1; $c.Logo.Source = $big; $w.Icon = $big } catch {}
# Rounded buttons in the Windows 11 style
$tpl = '<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button"><Border x:Name="bd" CornerRadius="4" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="16,0"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.88"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.45"/></Trigger></ControlTemplate.Triggers></ControlTemplate>'
foreach ($b in $c.B1, $c.B2) { $b.Template = [Windows.Markup.XamlReader]::Parse($tpl); $b.Cursor = 'Hand' }

function Txt($t, $size = 13, $col = $null, $bold = $false) { $x = New-Object Windows.Controls.TextBlock; $x.Text = $t; $x.FontSize = $size; $x.TextWrapping = 'Wrap'; if ($col) { $x.Foreground = Br $col }; if ($bold) { $x.FontWeight = 'SemiBold' }; $x }
function Glyph($g, $col, $size = 16) { $x = New-Object Windows.Controls.TextBlock; $x.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $x.Text = [string][char]$g; $x.FontSize = $size; $x.Foreground = Br $col; $x }
function Card { $b = New-Object Windows.Controls.Border; $b.Background = Br $P.Card; $b.BorderBrush = Br $P.Line; $b.BorderThickness = 1; $b.CornerRadius = 8; $b }
function Check($text, $on) { $cb = New-Object Windows.Controls.CheckBox; $cb.IsChecked = $on; $cb.Margin = '0,0,0,10'; $cb.Foreground = Br $P.Fg; $cb.VerticalContentAlignment = 'Center'; $tb = Txt $text 13; $tb.Margin = '4,0,0,0'; $cb.Content = $tb; $cb.Cursor = 'Hand'; $cb }
function Note($text, $kind) {
  $b = New-Object Windows.Controls.Border; $b.CornerRadius = 6; $b.Padding = '12,10'; $b.Margin = '0,14,0,0'; $b.Background = Br $(if ($kind -eq 'no') { $P.NoBg } else { $P.WarnBg })
  $dp = New-Object Windows.Controls.DockPanel; $g = Glyph $(if ($kind -eq 'no') { 0xEA39 } else { 0xE7BA }) $P[$(if ($kind -eq 'no') { 'No' } else { 'Warn' })] 16; $g.Margin = '0,1,10,0'; $g.VerticalAlignment = 'Top'; [Windows.Controls.DockPanel]::SetDock($g, 'Left'); [void]$dp.Children.Add($g)
  [void]$dp.Children.Add((Txt $text 12)); $b.Child = $dp; $b
}

# Page 1: what was checked, and the options
function Show-Check {
  $c.Title.Text = 'Sandbox Launcher'; $c.Sub.Text = T 'Abre o Windows Sandbox já configurado: um Windows descartável dentro do seu PC.'
  $c.Page.Children.Clear()
  $h = Txt (T 'Verificamos o seu PC') 14 $null $true; $h.Margin = '0,0,0,8'; [void]$c.Page.Children.Add($h)
  $script:checks = Get-Checks
  $card = Card; $list = New-Object Windows.Controls.StackPanel; $card.Child = $list; $i = 0
  foreach ($k in $script:checks) {
    if ($i++) { $sep = New-Object Windows.Controls.Border; $sep.Height = 1; $sep.Background = Br $P.Line; $sep.Margin = '46,0,0,0'; [void]$list.Children.Add($sep) }
    $row = New-Object Windows.Controls.DockPanel; $row.Margin = '14,10'
    $g = Glyph (@{ ok = 0xE73E; warn = 0xE7BA; no = 0xE711 }[$k.ok]) $P[(@{ ok = 'Ok'; warn = 'Warn'; no = 'No' }[$k.ok])] 16; $g.Width = 32; $g.VerticalAlignment = 'Top'; $g.Margin = '0,2,0,0'; [Windows.Controls.DockPanel]::SetDock($g, 'Left'); [void]$row.Children.Add($g)
    $sp = New-Object Windows.Controls.StackPanel; [void]$sp.Children.Add((Txt (T $k.t) 13)); [void]$sp.Children.Add((Txt $k.d 12 $P.Sub)); [void]$row.Children.Add($sp)
    [void]$list.Children.Add($row)
  }
  [void]$c.Page.Children.Add($card)
  $script:blocked = @($script:checks | Where-Object { $_.ok -eq 'no' })
  $sbOff = ($script:checks | Where-Object { $_.id -eq 'sb' }).ok -eq 'warn'
  if ($script:blocked.Count) {
    [void]$c.Page.Children.Add((Note (T 'Este PC não consegue rodar o Windows Sandbox, então o Sandbox Launcher não vai funcionar aqui. Nada foi instalado nem alterado.') 'no'))
    $c.B1.Content = T 'Fechar'; $c.B2.Visibility = 'Collapsed'; $script:b1 = { $w.Close() }
    return
  }
  $opt = New-Object Windows.Controls.StackPanel; $opt.Margin = '0,18,0,0'
  $script:cbDesk = Check (T 'Criar atalho na Área de Trabalho') $true; [void]$opt.Children.Add($script:cbDesk)
  $script:cbEnable = $null
  if ($sbOff) { $script:cbEnable = Check (T 'Ativar o Windows Sandbox (pede permissão de administrador e reinício)') $true; [void]$opt.Children.Add($script:cbEnable) }
  [void]$c.Page.Children.Add($opt)
  $n = Txt (T 'Instala só para o seu usuário, sem mexer no sistema. Dá para desinstalar em Configurações › Aplicativos.') 12 $P.Sub; $n.Margin = '0,4,0,0'; [void]$c.Page.Children.Add($n)
  $c.B1.Content = T 'Instalar'; $c.B2.Content = T 'Cancelar'; $c.B2.Visibility = 'Visible'
  $script:b1 = { Start-Install }; $script:b2 = { $w.Close() }
}

# Page 2: progress
function Show-Progress($text) {
  $c.Page.Children.Clear(); $c.Title.Text = T 'Instalando'; $c.Sub.Text = ''
  $script:progTxt = Txt $text 13; $script:progTxt.Margin = '0,0,0,12'; [void]$c.Page.Children.Add($script:progTxt)
  $pb = New-Object Windows.Controls.ProgressBar; $pb.IsIndeterminate = $true; $pb.Height = 4; $pb.Foreground = Br $P.Acc; $pb.Background = Br $P.Line; $pb.BorderThickness = 0; $pb.Margin = '0,0,0,8'; [void]$c.Page.Children.Add($pb)
  $c.B1.IsEnabled = $false; $c.B2.Visibility = 'Collapsed'
}
function Pump { $f = New-Object Windows.Threading.DispatcherFrame; [void][Windows.Threading.Dispatcher]::CurrentDispatcher.BeginInvoke('Background', [Action] { $f.Continue = $false }.GetNewClosure()); [Windows.Threading.Dispatcher]::PushFrame($f) }

function Start-Install {
  $desk = [bool]$script:cbDesk.IsChecked; $enable = $script:cbEnable -and $script:cbEnable.IsChecked
  Show-Progress (T 'Copiando os arquivos...'); Pump
  try { Install-Files $desk } catch { Show-Done 'fail' "$_"; return }
  if (-not $enable) { Show-Done $(if ($script:cbEnable) { 'nosb' } else { 'ok' }); return }
  $script:progTxt.Text = T 'Ativando o Windows Sandbox. Confirme a permissão de administrador; isso pode levar alguns minutos.'
  try { $script:proc = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-Command', $enableCmd }
  catch { Show-Done 'nosb'; return }
  $script:tm = New-Object Windows.Threading.DispatcherTimer; $script:tm.Interval = [TimeSpan]::FromMilliseconds(500)
  $script:tm.Add_Tick({ if ($script:proc.HasExited) { $script:tm.Stop(); Show-Done 'restart' } }); $script:tm.Start()
}

# Page 3: result
function Show-Done($kind, $err = '') {
  $c.Page.Children.Clear(); $c.B1.IsEnabled = $true; $c.B2.Visibility = 'Collapsed'
  $ok = $kind -ne 'fail'
  $msg = @{
    ok      = @('Pronto!', 'O Sandbox Launcher está no menu Iniciar.')
    restart = @('Quase pronto', 'Reinicie o PC para terminar de ativar o Windows Sandbox. Depois, procure Sandbox Launcher no menu Iniciar.')
    nosb    = @('Instalado, mas o Sandbox continua desligado', 'Quando quiser usar, abra o Sandbox Launcher: ele oferece ativar o Windows Sandbox.')
    fail    = @('A instalação falhou', 'Tente de novo. Se continuar, abra um problema na página do projeto no GitHub.')
  }[$kind]
  $c.Title.Text = T $msg[0]; $c.Sub.Text = ''
  $hd = New-Object Windows.Controls.DockPanel; $hd.Margin = '0,0,0,6'
  $g = Glyph $(if ($ok) { 0xE930 } else { 0xEA39 }) $(if ($ok) { $P.Ok } else { $P.No }) 26; $g.Margin = '0,0,14,0'; $g.VerticalAlignment = 'Top'; [Windows.Controls.DockPanel]::SetDock($g, 'Left'); [void]$hd.Children.Add($g)
  [void]$hd.Children.Add((Txt (T $msg[1]) 13)); [void]$c.Page.Children.Add($hd)
  if ($err) { $e = Txt $err 11 $P.Sub; $e.Margin = '40,10,0,0'; $e.FontFamily = 'Consolas'; [void]$c.Page.Children.Add($e) }
  switch ($kind) {
    'ok'      { $c.B1.Content = T 'Abrir agora'; $script:b1 = { Start-Process $conhost $run; $w.Close() }; $c.B2.Content = T 'Fechar'; $c.B2.Visibility = 'Visible'; $script:b2 = { $w.Close() } }
    'restart' { $c.B1.Content = T 'Reiniciar agora'; $script:b1 = { Restart-Computer -Force }; $c.B2.Content = T 'Reiniciar depois'; $c.B2.Visibility = 'Visible'; $script:b2 = { $w.Close() } }
    default   { $c.B1.Content = T 'Fechar'; $script:b1 = { $w.Close() } }
  }
}

$c.B1.Add_Click({ & $script:b1 }); $c.B2.Add_Click({ & $script:b2 })
Show-Check
if ($env:SANDBOX_INSTALL_TEST) { . $env:SANDBOX_INSTALL_TEST; return }
[void]$w.ShowDialog()
