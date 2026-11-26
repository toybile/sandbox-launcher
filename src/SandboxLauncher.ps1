Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class Dwm {
  [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);
  [StructLayout(LayoutKind.Sequential)] struct M { public int l, r, t, b; }
  [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref M m);
  [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
  public static void Apply(IntPtr h, bool dark, int backdrop) {
    SetWindowLong(h, -16, GetWindowLong(h, -16) & ~0x00080000);
    int d = dark ? 1 : 0; DwmSetWindowAttribute(h, 20, ref d, 4);
    M m = new M { l = -1, r = -1, t = -1, b = -1 }; DwmExtendFrameIntoClientArea(h, ref m);
    int b = backdrop; DwmSetWindowAttribute(h, 38, ref b, 4);
    int c = 2; DwmSetWindowAttribute(h, 33, ref c, 4);
  }
}
"@

$cfgDir   = $PSScriptRoot
$dataDir  = Join-Path $env:LOCALAPPDATA 'Sandbox Launcher'
New-Item -ItemType Directory -Force $dataDir | Out-Null
$presetsF = "$dataDir\predefinicoes.json"
$lastF    = "$dataDir\ultima-escolha.json"
$settingsF = "$dataDir\config.json"
$shareDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Sandbox Compartilhado'
try { $cfgJ = Get-Content $settingsF -Raw -Encoding utf8 | ConvertFrom-Json; if ($cfgJ.pastaCompartilhada) { $shareDir = $cfgJ.pastaCompartilhada } } catch {}
$statusD  = Join-Path $env:LOCALAPPDATA 'Sandbox Launcher\status'
$totalGB  = [math]::Floor((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
$maxGB    = [math]::Max(4, $totalGB - 4)

$catalog = @(
  @{ n = 'Firefox';      d = 'Navegador leve, já configurado' }
  @{ n = 'Chrome';       d = 'Navegador do Google, sem telas iniciais' }
  @{ n = '7-Zip';        d = 'Abrir arquivos compactados' }
  @{ n = 'WinRAR';       d = 'Arquivos .rar' }
  @{ n = 'VLC';          d = 'Vídeo e áudio' }
  @{ n = 'Notepad++';    d = 'Editor de texto' }
  @{ n = 'Sysinternals'; d = 'Process Explorer, Process Monitor, Autoruns, TCPView' }
  @{ n = 'Python';       d = 'Python com pip, no PATH' }
  @{ n = 'Git';          d = 'Git e Git Bash' }
  @{ n = 'Node.js';      d = 'Node.js LTS com npm' }
  @{ n = 'Obsidian';     d = 'Notas em Markdown' }
  @{ n = 'Discord';      d = 'Chat de voz e texto' }
)

# Tema
$light = 1
try { $light = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').AppsUseLightTheme } catch {}
$dark = ($light -eq 0)
if ($dark) { $T = @{ Card = '#0FFFFFFF'; Hover = '#0DFFFFFF'; Line = '#1AFFFFFF'; Fg = '#FFFFFF'; Sub = '#B8FFFFFF'; Acc = '#60CDFF'; AccFg = '#000000'; Off = '#A0FFFFFF'; Seg = '#14FFFFFF'; Btn = '#14FFFFFF'; Foot = '#08FFFFFF'; Toast = '#F2303030'; Input = '#1AFFFFFF' } }
else       { $T = @{ Card = '#B3FFFFFF'; Hover = '#0A000000'; Line = '#14000000'; Fg = '#1A1A1A'; Sub = '#5F5F5F'; Acc = '#0067C0'; AccFg = '#FFFFFF'; Off = '#8A8A8A'; Seg = '#0D000000'; Btn = '#B3FFFFFF'; Foot = '#66FFFFFF'; Toast = '#F7FFFFFF'; Input = '#CCFFFFFF' } }

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Title="Sandbox Launcher" Width="580" Height="840" MinWidth="500" MinHeight="500" WindowStartupLocation="CenterScreen"
  Background="Transparent" Foreground="$($T.Fg)" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="14" ResizeMode="CanResizeWithGrip" UseLayoutRounding="True" TextOptions.TextFormattingMode="Display">
  <WindowChrome.WindowChrome><WindowChrome CaptionHeight="40" GlassFrameThickness="-1" ResizeBorderThickness="6" UseAeroCaptionButtons="False" CornerRadius="0"/></WindowChrome.WindowChrome>
  <Window.Resources>
    <CubicEase x:Key="Ez" EasingMode="EaseOut"/>
    <Style TargetType="TextBlock"><Setter Property="Foreground" Value="$($T.Fg)"/></Style>
    <Style x:Key="Sub" TargetType="TextBlock"><Setter Property="Foreground" Value="$($T.Sub)"/><Setter Property="FontSize" Value="12"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
    <Style x:Key="Sw" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border Background="Transparent"><Grid Width="40" Height="20">
          <Border x:Name="tr" CornerRadius="10" BorderThickness="1" Background="#00000000" BorderBrush="$($T.Off)"/>
          <Ellipse x:Name="kn" Width="12" Height="12" Fill="$($T.Off)" HorizontalAlignment="Left" Margin="4,0,0,0"/>
        </Grid></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True">
            <Trigger.EnterActions><BeginStoryboard><Storyboard>
              <ThicknessAnimation Storyboard.TargetName="kn" Storyboard.TargetProperty="Margin" To="24,0,0,0" Duration="0:0:0.22" EasingFunction="{StaticResource Ez}"/>
              <ColorAnimation Storyboard.TargetName="tr" Storyboard.TargetProperty="(Border.Background).(SolidColorBrush.Color)" To="$($T.Acc)" Duration="0:0:0.22"/>
              <ColorAnimation Storyboard.TargetName="tr" Storyboard.TargetProperty="(Border.BorderBrush).(SolidColorBrush.Color)" To="$($T.Acc)" Duration="0:0:0.22"/>
              <ColorAnimation Storyboard.TargetName="kn" Storyboard.TargetProperty="(Ellipse.Fill).(SolidColorBrush.Color)" To="$($T.AccFg)" Duration="0:0:0.22"/>
            </Storyboard></BeginStoryboard></Trigger.EnterActions>
            <Trigger.ExitActions><BeginStoryboard><Storyboard>
              <ThicknessAnimation Storyboard.TargetName="kn" Storyboard.TargetProperty="Margin" To="4,0,0,0" Duration="0:0:0.22" EasingFunction="{StaticResource Ez}"/>
              <ColorAnimation Storyboard.TargetName="tr" Storyboard.TargetProperty="(Border.Background).(SolidColorBrush.Color)" To="#00000000" Duration="0:0:0.22"/>
              <ColorAnimation Storyboard.TargetName="tr" Storyboard.TargetProperty="(Border.BorderBrush).(SolidColorBrush.Color)" To="$($T.Off)" Duration="0:0:0.22"/>
              <ColorAnimation Storyboard.TargetName="kn" Storyboard.TargetProperty="(Ellipse.Fill).(SolidColorBrush.Color)" To="$($T.Off)" Duration="0:0:0.22"/>
            </Storyboard></BeginStoryboard></Trigger.ExitActions>
          </Trigger>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="kn" Property="Width" Value="14"/><Setter TargetName="kn" Property="Height" Value="14"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.35"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="Button">
      <Setter Property="Background" Value="$($T.Btn)"/><Setter Property="Foreground" Value="$($T.Fg)"/><Setter Property="BorderBrush" Value="$($T.Line)"/>
      <Setter Property="Padding" Value="12,5"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.82"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.65"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Seg" TargetType="Button">
      <Setter Property="Foreground" Value="$($T.Fg)"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="Transparent" CornerRadius="13" Padding="14,5"><ContentPresenter HorizontalAlignment="Center"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="$($T.Hover)"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Cap" TargetType="Button">
      <Setter Property="Width" Value="46"/><Setter Property="Height" Value="40"/><Setter Property="Foreground" Value="$($T.Fg)"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/><Setter Property="FontSize" Value="10"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="Transparent"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="$($T.Hover)"/></Trigger>
          <MultiTrigger><MultiTrigger.Conditions><Condition Property="IsMouseOver" Value="True"/><Condition Property="Tag" Value="x"/></MultiTrigger.Conditions>
            <Setter TargetName="b" Property="Background" Value="#C42B1C"/><Setter Property="Foreground" Value="#FFFFFF"/></MultiTrigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Foreground" Value="$($T.Fg)"/><Setter Property="CaretBrush" Value="$($T.Fg)"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TextBox">
        <Border x:Name="bd" Background="$($T.Input)" BorderBrush="$($T.Line)" BorderThickness="1,1,1,2" CornerRadius="5"><ScrollViewer x:Name="PART_ContentHost" Margin="8,4"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="$($T.Acc)"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="CheckBox"><Setter Property="Foreground" Value="$($T.Sub)"/><Setter Property="FontSize" Value="12"/><Setter Property="VerticalContentAlignment" Value="Center"/><Setter Property="Focusable" Value="False"/></Style>
    <Style x:Key="ThinBar" TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
        <Track x:Name="PART_Track" IsDirectionReversed="True"><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb">
          <Border Background="Transparent"><Border x:Name="t" Width="2" CornerRadius="1" Background="$($T.Acc)" HorizontalAlignment="Right" Margin="0,4,3,4"/></Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="Width" Value="5"/><Setter TargetName="t" Property="CornerRadius" Value="2.5"/></Trigger>
            <Trigger Property="IsDragging" Value="True"><Setter TargetName="t" Property="Width" Value="5"/><Setter TargetName="t" Property="CornerRadius" Value="2.5"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>

  <Grid x:Name="Root" RenderTransformOrigin="0.5,0.5" Opacity="0">
    <Grid.RenderTransform><ScaleTransform x:Name="RootScale" ScaleX="0.97" ScaleY="0.97"/></Grid.RenderTransform>
    <Grid.RowDefinitions><RowDefinition Height="40"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

    <DockPanel Grid.Row="0">
      <Button x:Name="BX" DockPanel.Dock="Right" Style="{StaticResource Cap}" Tag="x" Content="&#xE8BB;"/>
      <Button x:Name="BMin" DockPanel.Dock="Right" Style="{StaticResource Cap}" Content="&#xE921;"/>
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
        <Image x:Name="AppIco" Width="16" Height="16"/>
        <TextBlock Text="Sandbox Launcher" FontSize="12" Margin="10,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
    </DockPanel>

    <ScrollViewer x:Name="SV" Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Focusable="False">
      <ScrollViewer.Template><ControlTemplate TargetType="ScrollViewer"><Grid>
        <ScrollContentPresenter CanContentScroll="False"/>
        <ScrollBar x:Name="PART_VerticalScrollBar" Style="{StaticResource ThinBar}" HorizontalAlignment="Right" Opacity="0"
          Maximum="{TemplateBinding ScrollableHeight}" Value="{TemplateBinding VerticalOffset}" ViewportSize="{TemplateBinding ViewportHeight}"
          Visibility="{TemplateBinding ComputedVerticalScrollBarVisibility}"/>
      </Grid></ControlTemplate></ScrollViewer.Template>
      <StackPanel x:Name="Body" Margin="24,4,24,24"/>
    </ScrollViewer>

    <Border x:Name="Toast" Grid.Row="1" UseLayoutRounding="True" TextOptions.TextFormattingMode="Display" VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,16" CornerRadius="8" Padding="14,9"
      Background="$($T.Toast)" BorderBrush="$($T.Line)" BorderThickness="1" Opacity="0" IsHitTestVisible="False">
      <Border.RenderTransform><TranslateTransform x:Name="ToastY" Y="10"/></Border.RenderTransform>
      <StackPanel Orientation="Horizontal">
        <TextBlock x:Name="ToastIco" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" Text="&#xE73E;" Foreground="#0F7B0F" VerticalAlignment="Center"/>
        <TextBlock x:Name="ToastTxt" FontSize="13" Margin="8,0,0,0" VerticalAlignment="Center"/>
      </StackPanel>
    </Border>

    <Border Grid.Row="2" Background="$($T.Foot)" BorderBrush="$($T.Line)" BorderThickness="0,1,0,0" Padding="24,14">
      <StackPanel>
        <TextBlock x:Name="Resumo" Style="{StaticResource Sub}" Margin="0,0,0,10"/>
        <StackPanel x:Name="ProgBox" Margin="0,0,0,12" Visibility="Collapsed">
          <TextBlock x:Name="ProgTxt" FontSize="12" Margin="0,0,0,6"/>
          <Border x:Name="ProgTrack" Height="4" CornerRadius="2" Background="$($T.Line)">
            <Border x:Name="ProgFill" HorizontalAlignment="Left" Width="0" CornerRadius="2" Background="$($T.Acc)" ClipToBounds="True">
              <Rectangle Width="70" HorizontalAlignment="Left">
                <Rectangle.RenderTransform><TranslateTransform x:Name="Shine" X="-70"/></Rectangle.RenderTransform>
                <Rectangle.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                  <GradientStop Color="#00FFFFFF" Offset="0"/><GradientStop Color="#AAFFFFFF" Offset="0.5"/><GradientStop Color="#00FFFFFF" Offset="1"/>
                </LinearGradientBrush></Rectangle.Fill>
              </Rectangle>
            </Border>
          </Border>
        </StackPanel>
        <DockPanel>
          <Button x:Name="BClose" DockPanel.Dock="Left" Content="Fechar Sandbox aberto" Visibility="Collapsed"/>
          <Grid HorizontalAlignment="Right">
            <Border x:Name="GlowBd" CornerRadius="5" Background="$($T.Acc)" Opacity="0" Margin="2"><Border.Effect><BlurEffect Radius="16"/></Border.Effect></Border>
            <Button x:Name="BGo" Background="$($T.Acc)" Foreground="$($T.AccFg)" BorderBrush="$($T.Acc)" Padding="24,8" FontWeight="SemiBold">
              <TextBlock x:Name="BGoTxt" Text="Abrir Sandbox" Foreground="$($T.AccFg)"/>
            </Button>
          </Grid>
        </DockPanel>
      </StackPanel>
    </Border>
  </Grid>
</Window>
"@
$w = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$c = @{}; $xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object { $n = $_.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml'); $o = $w.FindName($n); if ($o) { $c[$n] = $o } }


# Utilitários
function Col($hex) { [Windows.Media.ColorConverter]::ConvertFromString($hex) }
function Br($hex) { New-Object Windows.Media.SolidColorBrush (Col $hex) }
$ez = New-Object Windows.Media.Animation.CubicEase; $ez.EasingMode = 'EaseOut'
function Anim($target, $prop, $to, $ms = 220, $from = $null, $begin = 0) {
  $a = New-Object Windows.Media.Animation.DoubleAnimation
  $a.To = $to; $a.Duration = [TimeSpan]::FromMilliseconds($ms); $a.EasingFunction = $ez
  if ($null -ne $from) { $a.From = $from }
  if ($begin) { $a.BeginTime = [TimeSpan]::FromMilliseconds($begin) }
  $target.BeginAnimation($prop, $a)
}
function CAnim($brush, $hexOrColor, $ms = 280) {
  $a = New-Object Windows.Media.Animation.ColorAnimation
  $a.To = $(if ($hexOrColor -is [string]) { Col $hexOrColor } else { $hexOrColor }); $a.Duration = [TimeSpan]::FromMilliseconds($ms)
  $brush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $a)
}
$OP = [Windows.UIElement]::OpacityProperty
$subStyle = $w.FindResource('Sub'); $swStyle = $w.FindResource('Sw'); $segStyle = $w.FindResource('Seg')

try {
  $ico = [System.Drawing.Icon]::ExtractAssociatedIcon("$env:WINDIR\System32\WindowsSandbox.exe")
  $c.AppIco.Source = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ico.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
} catch {}

# Seletor em pílula
function New-Seg([string[]]$items, [scriptblock]$changed) {
  $seg = @{ Index = -1; Buttons = (New-Object Collections.ArrayList); Changed = $changed }
  $outer = New-Object Windows.Controls.Border; $outer.CornerRadius = 15; $outer.Background = Br $T.Seg; $outer.Padding = 3; $outer.HorizontalAlignment = 'Left'
  $grid = New-Object Windows.Controls.Grid
  $ind = New-Object Windows.Controls.Border; $ind.CornerRadius = 12; $ind.Background = Br $T.Acc; $ind.HorizontalAlignment = 'Left'; $ind.Opacity = 0
  $tt = New-Object Windows.Media.TranslateTransform; $ind.RenderTransform = $tt
  $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
  [void]$grid.Children.Add($ind); [void]$grid.Children.Add($sp); $outer.Child = $grid
  $seg.Root = $outer; $seg.Ind = $ind; $seg.TT = $tt; $seg.Panel = $sp
  foreach ($i in $items) { Add-SegItem $seg $i }
  $seg
}
function Add-SegItem($seg, $text) {
  $b = New-Object Windows.Controls.Button; $b.Style = $segStyle; $b.Content = $text; $b.Tag = $seg
  $b.Add_Click({ param($s, $e) $sg = $s.Tag; $i = $sg.Buttons.IndexOf($s); $prev = $sg.Index; Select-Seg $sg $i $true; & $sg.Changed $i $prev })
  [void]$seg.Buttons.Add($b); [void]$seg.Panel.Children.Add($b)
}
function Clear-Seg($seg) { $seg.Buttons.Clear(); $seg.Panel.Children.Clear(); $seg.Index = -1; $seg.Ind.Opacity = 0 }
function Select-Seg($seg, [int]$i, $anim) {
  $seg.Index = $i
  for ($k = 0; $k -lt $seg.Buttons.Count; $k++) { $seg.Buttons[$k].Foreground = Br $(if ($k -eq $i) { $T.AccFg } else { $T.Fg }) }
  if ($i -lt 0 -or $i -ge $seg.Buttons.Count) { Anim $seg.Ind $OP 0 180; return }
  $b = $seg.Buttons[$i]
  if ($b.ActualWidth -le 0) { return }
  $x = $b.TranslatePoint((New-Object Windows.Point 0, 0), $seg.Panel).X
  $seg.Ind.Height = $b.ActualHeight
  if ($anim -and $seg.Ind.Opacity -gt 0.5) {
    Anim $seg.TT ([Windows.Media.TranslateTransform]::XProperty) $x 260
    Anim $seg.Ind ([Windows.FrameworkElement]::WidthProperty) $b.ActualWidth 260
  } else {
    $seg.TT.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $null); $seg.TT.X = $x
    $seg.Ind.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $null); $seg.Ind.Width = $b.ActualWidth
  }
  Anim $seg.Ind $OP 1 180
}

# Seções e linhas
$sections = New-Object Collections.ArrayList
function Add-Section($title) {
  $sec = New-Object Windows.Controls.StackPanel
  if ($title) { $h = New-Object Windows.Controls.TextBlock; $h.Text = $title; $h.FontSize = 14; $h.FontWeight = 'SemiBold'; $h.Margin = '4,20,0,8'; [void]$sec.Children.Add($h) }
  $card = New-Object Windows.Controls.Border; $card.Background = Br $T.Card; $card.BorderBrush = Br $T.Line; $card.BorderThickness = 1; $card.CornerRadius = 8; $card.Padding = '6,4'
  $inner = New-Object Windows.Controls.StackPanel; $card.Child = $inner
  [void]$sec.Children.Add($card); [void]$c.Body.Children.Add($sec); [void]$sections.Add($sec)
  @{ Sec = $sec; Card = $card; Rows = $inner; First = $true }
}
function Add-Row($s, $title, $desc, $right, $panel = $null) {
  $target = if ($panel) { $panel } else { $s.Rows }
  if ($target.Children.Count -gt 0) {
    $sep = New-Object Windows.Controls.Border; $sep.Height = 1; $sep.Background = Br $T.Line; $sep.Margin = '10,0'; [void]$target.Children.Add($sep)
  }
  $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 6; $bd.Padding = '10,10'; $bd.Background = Br '#00000000'
  $bd.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 160 }); $bd.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 260 })
  $g = New-Object Windows.Controls.DockPanel
  [Windows.Controls.DockPanel]::SetDock($right, 'Right'); $right.VerticalAlignment = 'Center'; $right.Margin = '12,0,0,0'
  [void]$g.Children.Add($right)
  $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
  $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $title; $t1.Foreground = Br $T.Fg; [void]$sp.Children.Add($t1)
  $t2 = New-Object Windows.Controls.TextBlock; $t2.Style = $subStyle; $t2.Text = $desc; if (-not $desc) { $t2.Visibility = 'Collapsed' }; [void]$sp.Children.Add($t2)
  [void]$g.Children.Add($sp); $bd.Child = $g; [void]$target.Children.Add($bd)
  $t2
}
function New-Sw { $x = New-Object Windows.Controls.CheckBox; $x.Style = $swStyle; $x }
function New-Panel { $p = New-Object Windows.Controls.StackPanel; $p.LayoutTransform = New-Object Windows.Media.ScaleTransform 1, 1; $p }
function Set-Shown($el, [bool]$show, $instant = $false) {
  $st = $el.LayoutTransform; $to = $(if ($show) { 1 } else { 0 })
  if ($instant) { $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $null); $st.ScaleY = $to; $el.BeginAnimation($OP, $null); $el.Opacity = $to }
  else { Anim $st ([Windows.Media.ScaleTransform]::ScaleYProperty) $to 280; Anim $el $OP $to $(if ($show) { 340 } else { 180 }) }
  $el.IsHitTestVisible = $show
}

# Cabeçalho
$hd = New-Object Windows.Controls.StackPanel; $hd.Margin = '4,8,0,0'
$hdTop = New-Object Windows.Controls.DockPanel
$shield = New-Object Windows.Controls.Border; $shield.CornerRadius = 16; $shield.Padding = '14,7'; $shield.BorderThickness = 1; $shield.BorderBrush = Br '#00000000'; $shield.VerticalAlignment = 'Center'; $shield.Background = Br '#000F7B0F'
[Windows.Controls.DockPanel]::SetDock($shield, 'Right')
$shSp = New-Object Windows.Controls.StackPanel; $shSp.Orientation = 'Horizontal'
$shIco = New-Object Windows.Controls.TextBlock; $shIco.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $shIco.FontSize = 16; $shIco.VerticalAlignment = 'Center'; $shIco.Foreground = Br '#0F7B0F'
$shTxt = New-Object Windows.Controls.TextBlock; $shTxt.FontSize = 14; $shTxt.FontWeight = 'SemiBold'; $shTxt.Margin = '7,0,0,0'; $shTxt.VerticalAlignment = 'Center'; $shTxt.Foreground = Br '#0F7B0F'
[void]$shSp.Children.Add($shIco); [void]$shSp.Children.Add($shTxt); $shield.Child = $shSp
$ttl = New-Object Windows.Controls.TextBlock; $ttl.Text = 'Abrir o Sandbox'; $ttl.FontSize = 28; $ttl.FontWeight = 'SemiBold'
[void]$hdTop.Children.Add($shield); [void]$hdTop.Children.Add($ttl)
$sub = New-Object Windows.Controls.TextBlock; $sub.Style = $subStyle; $sub.Text = 'Escolha como ele abre. Tudo lá dentro some quando você fecha.'; $sub.Margin = '0,2,0,0'
[void]$hd.Children.Add($hdTop); [void]$hd.Children.Add($sub)
[void]$c.Body.Children.Add($hd); [void]$sections.Add($hd)

# Predefinição
$sP = Add-Section 'Predefinição'
$sP.Card.Padding = '14,12'
$presetSeg = New-Seg @() { param($i, $prev) Apply-Preset $i }
$psv = New-Object Windows.Controls.ScrollViewer; $psv.HorizontalScrollBarVisibility = 'Hidden'; $psv.VerticalScrollBarVisibility = 'Disabled'; $psv.Content = $presetSeg.Root; $psv.Focusable = $false
$psv.Add_PreviewMouseWheel({ param($s, $e) $s.ScrollToHorizontalOffset($s.HorizontalOffset - $e.Delta / 3); $e.Handled = $true })
[void]$sP.Rows.Children.Add($psv)
$pBar = New-Object Windows.Controls.DockPanel; $pBar.Margin = '0,10,0,0'
$pState = New-Object Windows.Controls.TextBlock; $pState.Style = $subStyle; $pState.VerticalAlignment = 'Center'
$bDel = New-Object Windows.Controls.Button; $bDel.Content = 'Excluir'; $bDel.Margin = '6,0,0,0'; $bDel.Visibility = 'Collapsed'
$bSave = New-Object Windows.Controls.Button; $bSave.Content = 'Salvar como...'
[Windows.Controls.DockPanel]::SetDock($bDel, 'Right'); [Windows.Controls.DockPanel]::SetDock($bSave, 'Right')
[void]$pBar.Children.Add($bDel); [void]$pBar.Children.Add($bSave); [void]$pBar.Children.Add($pState)
[void]$sP.Rows.Children.Add($pBar)
$savePanel = New-Panel; $savePanel.Margin = '0,10,0,0'
$sv2 = New-Object Windows.Controls.DockPanel
$bOk = New-Object Windows.Controls.Button; $bOk.Content = 'Salvar'; $bOk.Margin = '6,0,0,0'; $bOk.Background = Br $T.Acc; $bOk.Foreground = Br $T.AccFg; $bOk.BorderBrush = Br $T.Acc
$bCancel = New-Object Windows.Controls.Button; $bCancel.Content = 'Cancelar'; $bCancel.Margin = '6,0,0,0'
[Windows.Controls.DockPanel]::SetDock($bCancel, 'Right'); [Windows.Controls.DockPanel]::SetDock($bOk, 'Right')
$tbName = New-Object Windows.Controls.TextBox
[void]$sv2.Children.Add($bCancel); [void]$sv2.Children.Add($bOk); [void]$sv2.Children.Add($tbName)
$saveErr = New-Object Windows.Controls.TextBlock; $saveErr.FontSize = 12; $saveErr.Foreground = Br '#C42B1C'; $saveErr.Margin = '2,4,0,0'; $saveErr.Visibility = 'Collapsed'
[void]$savePanel.Children.Add($sv2); [void]$savePanel.Children.Add($saveErr)
[void]$sP.Rows.Children.Add($savePanel)

# Sistema
$sS = Add-Section 'Sistema'
$ramP = New-Object Windows.Controls.StackPanel; $ramP.Orientation = 'Horizontal'
$sl = New-Object Windows.Controls.Slider; $sl.Minimum = 2; $sl.Maximum = $maxGB; $sl.Width = 190; $sl.IsSnapToTickEnabled = $true; $sl.TickFrequency = 1; $sl.VerticalAlignment = 'Center'; $sl.Focusable = $false
$ramL = New-Object Windows.Controls.TextBlock; $ramL.Width = 50; $ramL.TextAlignment = 'Right'; $ramL.FontWeight = 'SemiBold'; $ramL.VerticalAlignment = 'Center'
[void]$ramP.Children.Add($sl); [void]$ramP.Children.Add($ramL)
[void](Add-Row $sS 'Memória RAM' "Seu PC tem $totalGB GB" $ramP)
$sNet = New-Sw;  [void](Add-Row $sS 'Internet' 'Sem ela os apps não podem ser baixados' $sNet)
$sGpu = New-Sw;  [void](Add-Row $sS 'Placa de vídeo' 'Mais fluido; desligue para isolar mais' $sGpu)
$sClip = New-Sw; [void](Add-Row $sS 'Copiar e colar com o PC' $null $sClip)

# Pasta
$sF = Add-Section 'Pasta compartilhada'
$sShare = New-Sw; [void](Add-Row $sF 'Usar pasta compartilhada' 'Aparece como "Compartilhado" na Área de Trabalho' $sShare)
$shareSub = New-Panel; [void]$sF.Rows.Children.Add($shareSub)
$sRO = New-Sw; [void](Add-Row $sF 'Só leitura' 'O Sandbox vê os arquivos, mas não altera nada no seu PC' $sRO $shareSub)
$fBtns = New-Object Windows.Controls.StackPanel; $fBtns.Orientation = 'Horizontal'
$bPick = New-Object Windows.Controls.Button; $bPick.Content = 'Trocar...'; $bPick.Margin = '0,0,6,0'
$bOpen = New-Object Windows.Controls.Button; $bOpen.Content = 'Abrir pasta'
[void]$fBtns.Children.Add($bPick); [void]$fBtns.Children.Add($bOpen)
$shareDesc = Add-Row $sF 'Pasta no seu PC' $shareDir $fBtns $shareSub

# Aparência
$sA = Add-Section 'Aparência'
$script:wallFile = $null
$wallSeg = New-Seg @('Meu PC', 'Windows', 'Imagem...') {
  param($i, $prev)
  if ($i -eq 2) {
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Imagens|*.jpg;*.jpeg;*.png;*.bmp'
    if ($d.ShowDialog()) { $script:wallFile = $d.FileName } elseif (-not $script:wallFile) { Select-Seg $wallSeg $prev $true }
  }
  Update-Ui
}
$wallDesc = Add-Row $sA 'Wallpaper' '' $wallSeg.Root
$sIcons = New-Sw; [void](Add-Row $sA 'Ícones na Área de Trabalho' $null $sIcons)

# Apps
$sAp = Add-Section 'Apps'
$appNote = New-Panel
$nt = New-Object Windows.Controls.TextBlock; $nt.Style = $subStyle; $nt.Margin = '10,10'; $nt.Text = 'Ligue a Internet para escolher apps.'
[void]$appNote.Children.Add($nt); [void]$sAp.Rows.Children.Add($appNote)
$appPanel = New-Panel; [void]$sAp.Rows.Children.Add($appPanel)
$buscaSeg = New-Seg @('Google', 'DuckDuckGo') { param($i, $prev) Update-Ui }
[void](Add-Row $sAp 'Buscador dos navegadores' 'Firefox e Chrome abrem direto nele, sem telas de boas-vindas' $buscaSeg.Root $appPanel)
$appSw = @{}; $pinCb = @{}
foreach ($a in $catalog) {
  $p = New-Object Windows.Controls.StackPanel; $p.Orientation = 'Horizontal'
  $pin = New-Object Windows.Controls.CheckBox; $pin.Content = 'Fixar na barra'; $pin.Margin = '0,0,14,0'; $pin.VerticalAlignment = 'Center'
  if ($a.n -eq 'Node.js') { $pin.Visibility = 'Hidden' }
  $s = New-Sw
  [void]$p.Children.Add($pin); [void]$p.Children.Add($s)
  [void](Add-Row $sAp $a.n $a.d $p $appPanel)
  $appSw[$a.n] = $s; $pinCb[$a.n] = $pin
}

# Limpeza
$sLim = Add-Section 'Limpeza da Microsoft'
$sEdge = New-Sw; [void](Add-Row $sLim 'Esconder o Edge' 'Tira da barra e da Área de Trabalho' $sEdge)
$sBar = New-Sw;  [void](Add-Row $sLim 'Barra de tarefas limpa' 'Sem Pesquisa, Visão de Tarefas, Widgets e Chat' $sBar)
$sTips = New-Sw; [void](Add-Row $sLim 'Sem dicas e sugestões' 'Sem anúncios no Iniciar e notificações de boas-vindas' $sTips)
$sDef = New-Sw;  [void](Add-Row $sLim 'Desligar o Defender' 'Mais leve, mas arquivos suspeitos não são barrados lá dentro' $sDef)

# Aviso
function Show-Toast($text, $glyph = [char]0xE73E, $color = '#0F7B0F') {
  $c.ToastTxt.Text = $text; $c.ToastIco.Text = $glyph; $c.ToastIco.Foreground = Br $color
  $k = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
  foreach ($f in @(@(0, 0), @(200, 1), @(2400, 1), @(2700, 0))) { [void]$k.KeyFrames.Add((New-Object Windows.Media.Animation.EasingDoubleKeyFrame($f[1], [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($f[0]))))) }
  $c.Toast.BeginAnimation($OP, $k)
  Anim $c.ToastY ([Windows.Media.TranslateTransform]::YProperty) 0 260 10
}

# Estado
function Get-State {
  [ordered]@{
    ram = [int]$sl.Value; net = [bool]$sNet.IsChecked; gpu = [bool]$sGpu.IsChecked; clip = [bool]$sClip.IsChecked
    share = [bool]$sShare.IsChecked; ro = [bool]$sRO.IsChecked
    wall = [int]$wallSeg.Index; wallFile = $script:wallFile; icones = [bool]$sIcons.IsChecked
    busca = @('Google', 'DuckDuckGo')[[math]::Max(0, $buscaSeg.Index)]
    apps = @($catalog | Where-Object { $appSw[$_.n].IsChecked } | ForEach-Object { $_.n })
    fixar = @($catalog | Where-Object { $pinCb[$_.n].IsChecked } | ForEach-Object { $_.n })
    semEdge = [bool]$sEdge.IsChecked; barraLimpa = [bool]$sBar.IsChecked; semDicas = [bool]$sTips.IsChecked; semDefender = [bool]$sDef.IsChecked
  }
}
function Set-State($s) {
  $script:loading = $true
  $sl.Value = [math]::Min($maxGB, [int]$s.ram); $sNet.IsChecked = [bool]$s.net; $sGpu.IsChecked = [bool]$s.gpu; $sClip.IsChecked = [bool]$s.clip
  $sShare.IsChecked = [bool]$s.share; $sRO.IsChecked = [bool]$s.ro
  $script:wallFile = $s.wallFile
  $wi = [int]$s.wall; if ($wi -eq 2 -and -not ($s.wallFile -and (Test-Path $s.wallFile))) { $wi = 0 }
  Select-Seg $wallSeg $wi $true
  $sIcons.IsChecked = [bool]$s.icones
  Select-Seg $buscaSeg $(if ($s.busca -eq 'DuckDuckGo') { 1 } else { 0 }) $true
  foreach ($a in $catalog) { $appSw[$a.n].IsChecked = (@($s.apps) -contains $a.n); $pinCb[$a.n].IsChecked = (@($s.fixar) -contains $a.n) }
  $sEdge.IsChecked = [bool]$s.semEdge; $sBar.IsChecked = [bool]$s.barraLimpa; $sTips.IsChecked = [bool]$s.semDicas; $sDef.IsChecked = [bool]$s.semDefender
  $script:loading = $false
  Update-Ui
}

$builtin = [ordered]@{
  'Completo' = @{ ram = 16; net = $true; gpu = $true; clip = $true; share = $true; ro = $false; wall = 0; icones = $true; busca = 'Google'; apps = @('Firefox', '7-Zip'); fixar = @('Firefox'); semEdge = $true; barraLimpa = $true; semDicas = $true; semDefender = $false }
  'Navegar'  = @{ ram = 8;  net = $true; gpu = $true; clip = $false; share = $false; ro = $false; wall = 0; icones = $false; busca = 'DuckDuckGo'; apps = @('Firefox'); fixar = @('Firefox'); semEdge = $true; barraLimpa = $true; semDicas = $true; semDefender = $false }
  'Isolado'  = @{ ram = 4;  net = $false; gpu = $false; clip = $false; share = $false; ro = $true; wall = 1; icones = $true; busca = 'Google'; apps = @(); fixar = @(); semEdge = $false; barraLimpa = $true; semDicas = $true; semDefender = $false }
}
function Read-Json($f) { try { if (Test-Path $f) { Get-Content $f -Raw -Encoding utf8 | ConvertFrom-Json } } catch { $null } }
function Get-UserPresets { $j = Read-Json $presetsF; $h = [ordered]@{}; if ($j) { $j.PSObject.Properties | ForEach-Object { $h[$_.Name] = $_.Value } }; $h }
$script:presetNames = @()
function Fill-Presets {
  Clear-Seg $presetSeg
  $script:presetNames = @($builtin.Keys) + @((Get-UserPresets).Keys)
  foreach ($n in $script:presetNames) { Add-SegItem $presetSeg $n }
}
function Set-PresetLabel([int]$i) {
  $script:presetIdx = $i
  $isUser = $i -ge $builtin.Count
  $bDel.Visibility = $(if ($isUser) { 'Visible' } else { 'Collapsed' })
  $pState.Text = $(if ($i -lt 0) { 'Personalizado' } elseif ($isUser) { 'Sua predefinição' } else { 'Predefinição pronta' })
}
function Apply-Preset([int]$i) {
  $n = $script:presetNames[$i]
  $p = if ($builtin.Contains($n)) { $builtin[$n] } else { (Get-UserPresets)[$n] }
  if (-not $p) { return }
  $script:applying = $true; Set-State $p; $script:applying = $false
  Set-PresetLabel $i
}

$script:lastRisk = -1
function Update-Ui {
  if ($script:loading) { return }
  $ramL.Text = "$([int]$sl.Value) GB"
  $net = [bool]$sNet.IsChecked
  foreach ($a in $catalog) {
    if (-not $net) { $appSw[$a.n].IsChecked = $false }
    $pinCb[$a.n].IsEnabled = [bool]$appSw[$a.n].IsChecked
  }
  if ($script:netShown -ne $net) { Set-Shown $appPanel $net (-not $script:ready); Set-Shown $appNote (-not $net) (-not $script:ready); $script:netShown = $net }
  $sh = [bool]$sShare.IsChecked
  if ($script:shareShown -ne $sh) { Set-Shown $shareSub $sh (-not $script:ready); $script:shareShown = $sh }
  $buscaSeg.Root.IsEnabled = [bool]($appSw['Firefox'].IsChecked -or $appSw['Chrome'].IsChecked)
  $buscaSeg.Root.Opacity = $(if ($buscaSeg.Root.IsEnabled) { 1 } else { 0.4 })
  $wallDesc.Text = switch ($wallSeg.Index) { 0 { 'Usa o papel de parede atual' } 1 { 'O papel de parede padrão do Sandbox' } 2 { if ($script:wallFile) { Split-Path $script:wallFile -Leaf } else { 'Nenhuma imagem escolhida' } } default { '' } }
  $wallDesc.Visibility = 'Visible'
  # Isolamento
  $risk = 0
  if ($net) { $risk += 3 }
  if ($sh) { $risk += $(if ($sRO.IsChecked) { 1 } else { 3 }) }
  if ($sClip.IsChecked) { $risk += 1 }
  if ($sGpu.IsChecked) { $risk += 1 }
  if ($sDef.IsChecked) { $risk += 1 }
  if ($risk -le 1) { $lv = 'Isolamento alto'; $col = '#0F7B0F'; $ico = [char]0xEA18 }
  elseif ($risk -le 4) { $lv = 'Isolamento médio'; $col = '#9D5D00'; $ico = [char]0xE7BA }
  else { $lv = 'Isolamento baixo'; $col = '#C42B1C'; $ico = [char]0xE783 }
  if ($dark) { $col = @{ '#0F7B0F' = '#6CCB5F'; '#9D5D00' = '#FCE100'; '#C42B1C' = '#FF99A4' }[$col] }
  $shTxt.Text = $lv; $shIco.Text = $ico; $shield.ToolTip = 'Quanto mais isolado, menos o Sandbox consegue afetar o seu PC. Internet, pasta gravável, copiar e colar e placa de vídeo diminuem o isolamento.'
  $cc = Col $col; $fgc = Col $(if ($dark) { '#000000' } else { '#FFFFFF' })
  CAnim $shTxt.Foreground $fgc; CAnim $shIco.Foreground $fgc; CAnim $shield.Background $cc
  CAnim $shield.BorderBrush ([Windows.Media.Color]::FromArgb(0x55, $cc.R, $cc.G, $cc.B))
  $pulse = New-Object Windows.Media.Animation.DoubleAnimation(1.08, 1, [TimeSpan]::FromMilliseconds(420)); $pulse.EasingFunction = $ez
  if (-not ($shield.RenderTransform -is [Windows.Media.ScaleTransform])) { $shield.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1; $shield.RenderTransformOrigin = '1,0.5' }
  if ($script:lastLv -and $script:lastLv -ne $lv) { $shield.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $pulse); $shield.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $pulse) }
  $script:lastLv = $lv
  # Resumo
  $s = Get-State
  $parts = @("$($s.ram) GB", $(if ($s.net) { 'internet' } else { 'sem internet' }))
  if ($s.share) { $parts += $(if ($s.ro) { 'pasta só leitura' } else { 'pasta compartilhada' }) } else { $parts += 'sem pasta' }
  if ($s.clip) { $parts += 'copiar e colar' }
  if ($s.apps.Count) { $parts += ($s.apps -join ', ') }
  $c.Resumo.Text = 'Vai abrir com: ' + ($parts -join ' · ')
  if (-not $script:applying -and $presetSeg.Index -ge 0) { Select-Seg $presetSeg -1 $true; Set-PresetLabel -1 }
}

$all = @($sNet, $sGpu, $sClip, $sShare, $sRO, $sIcons, $sEdge, $sBar, $sTips, $sDef) + @($appSw.Values) + @($pinCb.Values)
foreach ($x in $all) { $x.Add_Click({ Update-Ui }) }
$sl.Add_ValueChanged({ Update-Ui })

# Salvar inline
function Close-Save { Set-Shown $savePanel $false; $saveErr.Visibility = 'Collapsed' }
$bSave.Add_Click({ $tbName.Text = ''; $saveErr.Visibility = 'Collapsed'; Set-Shown $savePanel $true; $tbName.Focus() | Out-Null })
$bCancel.Add_Click({ Close-Save })
$doSave = {
  $n = $tbName.Text.Trim()
  if (-not $n) { $saveErr.Text = 'Digite um nome.'; $saveErr.Visibility = 'Visible'; return }
  if ($builtin.Contains($n)) { $saveErr.Text = 'Esse nome já é de uma predefinição pronta.'; $saveErr.Visibility = 'Visible'; return }
  $u = Get-UserPresets; $u[$n] = Get-State
  $u | ConvertTo-Json -Depth 5 | Set-Content $presetsF -Encoding utf8
  Fill-Presets; $w.UpdateLayout()
  $i = [array]::IndexOf($script:presetNames, $n); Select-Seg $presetSeg $i $false; Set-PresetLabel $i
  Close-Save; Show-Toast "Predefinição `"$n`" salva"
}
$bOk.Add_Click($doSave)
$tbName.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { & $doSave } elseif ($e.Key -eq 'Escape') { Close-Save } })
$tbName.Add_TextChanged({ $saveErr.Visibility = 'Collapsed' })
$bDel.Add_Click({
  $n = $script:presetNames[$script:presetIdx]
  $u = Get-UserPresets; $u.Remove($n)
  $u | ConvertTo-Json -Depth 5 | Set-Content $presetsF -Encoding utf8
  Fill-Presets; Set-PresetLabel -1; Show-Toast "Predefinição `"$n`" excluída" ([char]0xE74D) $T.Sub
})
$bPick.Add_Click({
  $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = 'Pasta que o Sandbox vai ver'; $d.SelectedPath = $shareDir
  if ($d.ShowDialog() -eq 'OK') { $script:shareDir = $d.SelectedPath; $shareDesc.Text = $d.SelectedPath; @{ pastaCompartilhada = $d.SelectedPath } | ConvertTo-Json | Set-Content $settingsF -Encoding utf8; Show-Toast 'Pasta compartilhada trocada' }
})
$bOpen.Add_Click({ New-Item -ItemType Directory -Force $shareDir | Out-Null; Start-Process explorer $shareDir })

# Barra de título
$c.BX.Add_Click({ $w.Close() })
$c.BMin.Add_Click({ $w.WindowState = 'Minimized' })

# Botão principal com brilho
$c.BGo.Add_MouseEnter({ if ($c.BGo.IsEnabled) { Anim $c.GlowBd $OP 0.55 220 } })
$c.BGo.Add_MouseLeave({ Anim $c.GlowBd $OP 0 300 })

# Rolagem suave e barra que some
$script:target = 0; $script:animScroll = $false
$c.SV.Add_PreviewMouseWheel({ param($s, $e)
  if (-not $script:animScroll) { $script:target = $c.SV.VerticalOffset }
  $script:target = [math]::Max(0, [math]::Min($c.SV.ScrollableHeight, $script:target - $e.Delta * 0.9))
  $script:animScroll = $true; $e.Handled = $true
})
[Windows.Media.CompositionTarget]::add_Rendering({
  if (-not $script:animScroll) { return }
  $cur = $c.SV.VerticalOffset; $d = $script:target - $cur
  if ([math]::Abs($d) -lt 0.5) { $c.SV.ScrollToVerticalOffset($script:target); $script:animScroll = $false } else { $c.SV.ScrollToVerticalOffset($cur + $d * 0.16) }
})
$hideBar = New-Object Windows.Threading.DispatcherTimer; $hideBar.Interval = [TimeSpan]::FromMilliseconds(900)
$hideBar.Add_Tick({
  $hideBar.Stop()
  if ($script:bar -and -not $script:bar.IsMouseOver -and -not ($script:bar.Track -and $script:bar.Track.Thumb.IsDragging)) { Anim $script:bar $OP 0 450 } else { $hideBar.Start() }
})
function Show-Bar { if ($script:bar) { Anim $script:bar $OP 1 150; $hideBar.Stop(); $hideBar.Start() } }
$c.SV.Add_ScrollChanged({ param($s, $e) if ($e.VerticalChange -ne 0) { Show-Bar } })

# Sandbox aberto?
function Test-Open { [bool](Get-Process WindowsSandboxRemoteSession, WindowsSandboxClient -ErrorAction SilentlyContinue) }
$c.BClose.Add_Click({
  if ([Windows.MessageBox]::Show('Fechar o Sandbox aberto? Tudo o que estiver dentro dele será perdido.', 'Sandbox', 'YesNo', 'Warning') -ne 'Yes') { return }
  Get-Process WindowsSandboxRemoteSession, WindowsSandboxClient, WindowsSandbox -ErrorAction SilentlyContinue | Stop-Process -Force
  Show-Toast 'Sandbox fechado' ([char]0xE711) $T.Sub
})
function Set-Prog($pct) { $tw = $c.ProgTrack.ActualWidth; if ($tw -gt 0) { Anim $c.ProgFill ([Windows.FrameworkElement]::WidthProperty) ($tw * $pct / 100) 500 } }
$timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromSeconds(1.2)
$timer.Add_Tick({
  $open = Test-Open
  $c.BClose.Visibility = $(if ($open) { 'Visible' } else { 'Collapsed' })
  $c.BGo.IsEnabled = -not $open
  $c.BGoTxt.Text = $(if ($open) { 'Sandbox já aberto' } else { 'Abrir Sandbox' })
  if ($script:watching) {
    $f = Join-Path $statusD 'status.txt'
    if (Test-Path $f) {
      $l = (Get-Content $f -ErrorAction SilentlyContinue | Select-Object -First 1) -split '\|', 2
      if ($l.Count -eq 2) { Set-Prog ([int]$l[0]); $c.ProgTxt.Text = $l[1] }
      if ($l[0] -eq '100') { $script:watching = $false; $c.ProgTxt.Text = 'Pronto. O Sandbox está preparado.'; Show-Toast 'Sandbox pronto' }
    }
    if (-not $open -and $script:launched -and ((Get-Date) - $script:launched).TotalSeconds -gt 20) { $script:watching = $false; Set-Shown $c.ProgBox $false }
  }
})

# Abrir
$c.BGo.Add_Click({
  if (Test-Open) { return }
  $s = Get-State
  $s | ConvertTo-Json -Depth 5 | Set-Content $lastF -Encoding utf8
  $on = { param($b) if ($b) { 'Enable' } else { 'Disable' } }
  $run = Join-Path $dataDir 'run'
  Remove-Item $run, $statusD -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force $run, $statusD | Out-Null
  Copy-Item "$cfgDir\preparar.ps1" $run
  $wantWall = $false
  if ($s.wall -eq 0) { Copy-Item "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper" "$run\wallpaper.jpg" -ErrorAction SilentlyContinue; $wantWall = $true }
  elseif ($s.wall -eq 2 -and $s.wallFile -and (Test-Path $s.wallFile)) { Copy-Item $s.wallFile "$run\wallpaper.jpg"; $wantWall = $true }
  $opts = @{ wallpaper = $wantWall; icones = $s.icones; busca = $s.busca; apps = @($s.apps); fixar = @($s.fixar); share = $s.share
             semEdge = $s.semEdge; barraLimpa = $s.barraLimpa; semDicas = $s.semDicas; semDefender = $s.semDefender }
  $opts | ConvertTo-Json -Depth 4 | Set-Content "$run\opcoes.json" -Encoding utf8
  $maps = "<MappedFolder><HostFolder>$run</HostFolder><SandboxFolder>C:\Config</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder>"
  $maps += "<MappedFolder><HostFolder>$statusD</HostFolder><SandboxFolder>C:\Status</SandboxFolder><ReadOnly>false</ReadOnly></MappedFolder>"
  if ($s.share) {
    New-Item -ItemType Directory -Force $shareDir | Out-Null
    $maps += "<MappedFolder><HostFolder>$shareDir</HostFolder><SandboxFolder>C:\Users\WDAGUtilityAccount\Desktop\Compartilhado</SandboxFolder><ReadOnly>$($s.ro.ToString().ToLower())</ReadOnly></MappedFolder>"
  }
  $wsb = @"
<Configuration>
  <VGpu>$(& $on $s.gpu)</VGpu>
  <Networking>$(& $on $s.net)</Networking>
  <ClipboardRedirection>$(& $on $s.clip)</ClipboardRedirection>
  <AudioInput>Disable</AudioInput>
  <VideoInput>Disable</VideoInput>
  <PrinterRedirection>Disable</PrinterRedirection>
  <MemoryInMB>$($s.ram * 1024)</MemoryInMB>
  <MappedFolders>$maps</MappedFolders>
  <LogonCommand><Command>powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Config\preparar.ps1</Command></LogonCommand>
</Configuration>
"@
  $p = Join-Path $dataDir 'Sandbox.wsb'
  Set-Content $p $wsb -Encoding utf8
  Start-Process $p
  $script:launched = Get-Date; $script:watching = $true
  $c.ProgBox.Visibility = 'Visible'; if (-not $c.ProgBox.LayoutTransform -or $c.ProgBox.LayoutTransform -isnot [Windows.Media.ScaleTransform]) { $c.ProgBox.LayoutTransform = New-Object Windows.Media.ScaleTransform 1, 0 }
  Set-Shown $c.ProgBox $true
  $c.ProgFill.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $null); $c.ProgFill.Width = 0; $c.ProgTxt.Text = 'Iniciando o Sandbox...'
  Show-Toast 'Abrindo o Sandbox' ([char]0xE768) $T.Acc
})

# Vidro (Mica Alt)
$w.Add_SourceInitialized({
  try {
    $h = (New-Object Windows.Interop.WindowInteropHelper $w).Handle
    [Windows.Interop.HwndSource]::FromHwnd($h).CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Transparent
    [Dwm]::Apply($h, $dark, 4)
  } catch { $w.Background = Br $(if ($dark) { '#202020' } else { '#F3F3F3' }) }
})

# Entrada
$w.Add_Loaded({
  $script:bar = $c.SV.Template.FindName('PART_VerticalScrollBar', $c.SV)
  if ($script:bar) { $script:bar.Add_MouseEnter({ Show-Bar }) }
  Anim $c.Root $OP 1 260 0
  Anim $c.RootScale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 320 0.97
  Anim $c.RootScale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 320 0.97
  $i = 0
  foreach ($s in $sections) {
    $s.Opacity = 0; $tt = New-Object Windows.Media.TranslateTransform 0, 14; $s.RenderTransform = $tt
    Anim $s $OP 1 380 0 (90 + $i * 55); Anim $tt ([Windows.Media.TranslateTransform]::YProperty) 0 420 14 (90 + $i * 55); $i++
  }
  $sh = New-Object Windows.Media.Animation.DoubleAnimation(-70, 600, [TimeSpan]::FromMilliseconds(1600)); $sh.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
  $c.Shine.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $sh)
  foreach ($sg in $presetSeg, $wallSeg, $buscaSeg) { Select-Seg $sg $sg.Index $false }
  $script:ready = $true
  $timer.Start()
})

# Início: última escolha
Fill-Presets
$last = Read-Json $lastF
$script:applying = $true
if ($last) { Set-State $last; $script:applying = $false; Set-PresetLabel -1 }
else { Set-State $builtin['Completo']; $script:applying = $false; $presetSeg.Index = 0; Select-Seg $presetSeg 0 $false; Set-PresetLabel 0 }
Set-Shown $savePanel $false $true
if ($env:SANDBOX_UI_TEST) { . $env:SANDBOX_UI_TEST; return }
[void]$w.ShowDialog()
