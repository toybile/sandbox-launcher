# -Abrir "Nome" abre direto com essa predefinição (usado pelos atalhos de predefinição)
param([string]$Abrir)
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
# Modo portátil: com um portatil.txt ao lado do script, os dados ficam nesta mesma pasta
$dataDir  = if (Test-Path (Join-Path $cfgDir 'portatil.txt')) { $cfgDir } else { Join-Path $env:LOCALAPPDATA 'Sandbox Launcher' }
New-Item -ItemType Directory -Force $dataDir | Out-Null
$presetsF = "$dataDir\predefinicoes.json"
$lastF    = "$dataDir\ultima-escolha.json"
$settingsF = "$dataDir\config.json"
$shareDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Sandbox Compartilhado'
try { $cfgJ = Get-Content $settingsF -Raw -Encoding utf8 -ErrorAction Stop | ConvertFrom-Json; if ($cfgJ.pastaCompartilhada) { $shareDir = $cfgJ.pastaCompartilhada } } catch {}
# O Windows Sandbox não abre um .wsb nem compartilha pastas de dentro do AppData (erros 0x80070002/0x80070003 ao abrir).
# Por isso o .wsb e as pastas entregues a ele (configuração e progresso) ficam numa pasta oculta no perfil do usuário.
$bridgeD  = if ($dataDir -eq $cfgDir) { $dataDir } else { Join-Path $env:USERPROFILE '.sandbox-launcher' }
if (-not (Test-Path $bridgeD)) { try { (New-Item -ItemType Directory -Force $bridgeD).Attributes += 'Hidden' } catch {} }
function Test-AppData($path) { $path -and ($path -like "$env:USERPROFILE\AppData\*") }
$statusD  = Join-Path $bridgeD 'status'
$totalGB  = [math]::Floor((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
$maxGB    = [math]::Max(4, $totalGB - 4)

$catalog = @(
  @{ n = 'Firefox';      d = 'Navegador leve, já configurado' }
  @{ n = 'Chrome';       d = 'Navegador do Google, sem telas iniciais' }
  @{ n = 'WinRAR';       d = 'Abrir .zip, .rar e .7z' }
)

# Tema
$light = 1
try { $light = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').AppsUseLightTheme } catch {}
$dark = ($light -eq 0)
if ($dark) { $T = @{ Card = '#0FFFFFFF'; Hover = '#0DFFFFFF'; Line = '#1AFFFFFF'; Fg = '#FFFFFF'; Sub = '#B8FFFFFF'; Acc = '#60CDFF'; AccFg = '#000000'; Off = '#A0FFFFFF'; Seg = '#14FFFFFF'; Btn = '#14FFFFFF'; Foot = '#08FFFFFF'; Toast = '#F2303030'; Input = '#1AFFFFFF'; Sheet = '#FF2C2C2C' } }
else       { $T = @{ Card = '#B3FFFFFF'; Hover = '#0A000000'; Line = '#14000000'; Fg = '#1A1A1A'; Sub = '#5F5F5F'; Acc = '#0067C0'; AccFg = '#FFFFFF'; Off = '#8A8A8A'; Seg = '#0D000000'; Btn = '#B3FFFFFF'; Foot = '#66FFFFFF'; Toast = '#F7FFFFFF'; Input = '#CCFFFFFF'; Sheet = '#FFF9F9F9' } }
# Cor de destaque do Windows (a mesma que o Windows 11 usa em botões e interruptores)
try {
  $uiS = [Windows.UI.ViewManagement.UISettings, Windows.UI.ViewManagement, ContentType = WindowsRuntime]::new()
  $cv = $uiS.GetColorValue([Windows.UI.ViewManagement.UIColorType]$(if ($dark) { 'AccentLight2' } else { 'AccentDark1' }))
  $T.Acc = '#{0:X2}{1:X2}{2:X2}' -f $cv.R, $cv.G, $cv.B
  $T.AccFg = $(if ((0.299 * $cv.R + 0.587 * $cv.G + 0.114 * $cv.B) -gt 150) { '#000000' } else { '#FFFFFF' })
} catch {}
$iconF = Join-Path $cfgDir 'icone.ico'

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
        <Button x:Name="ToastAct" Content="Desfazer" Margin="14,-3,-6,-3" Padding="10,3" FontWeight="SemiBold" Foreground="$($T.Acc)" Background="Transparent" BorderBrush="Transparent" Visibility="Collapsed"/>
      </StackPanel>
    </Border>

    <!-- Modo compacto: só o essencial enquanto o Sandbox prepara ou está aberto -->
    <Grid x:Name="Mini" Grid.Row="1" Grid.RowSpan="2" Visibility="Collapsed" Opacity="0" Margin="24,10,24,20" VerticalAlignment="Top">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <StackPanel>
        <StackPanel Orientation="Horizontal">
          <Border Width="44" Height="44" CornerRadius="10" Background="$($T.Seg)">
            <TextBlock x:Name="MiniIco" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="20" Foreground="$($T.Acc)" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Margin="14,0,0,0" VerticalAlignment="Center">
            <TextBlock x:Name="MiniName" FontSize="18" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" MaxWidth="250"/>
            <StackPanel Orientation="Horizontal" Margin="0,2,0,0">
              <Ellipse x:Name="MiniDot" Width="8" Height="8" Fill="#9D5D00" VerticalAlignment="Center" Margin="0,0,6,0"/>
              <TextBlock x:Name="MiniState" Style="{StaticResource Sub}" FontSize="12"/>
            </StackPanel>
          </StackPanel>
        </StackPanel>
        <Border x:Name="MiniTrack" Height="4" CornerRadius="2" Background="$($T.Line)" Margin="0,16,0,0">
          <Border x:Name="MiniFill" HorizontalAlignment="Left" Width="0" CornerRadius="2" Background="$($T.Acc)"/>
        </Border>
        <TextBlock x:Name="MiniStep" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0" TextTrimming="CharacterEllipsis"/>
      </StackPanel>
      <Button x:Name="MiniClose" Grid.Row="1" Margin="0,18,0,0" Padding="16,9" FontWeight="SemiBold" Background="#C42B1C" BorderBrush="#C42B1C" Foreground="#FFFFFF">
        <StackPanel Orientation="Horizontal">
          <TextBlock FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" Text="&#xE71A;" FontSize="12" VerticalAlignment="Center" Margin="0,0,8,0" Foreground="#FFFFFF"/>
          <TextBlock Text="Fechar Sandbox" Foreground="#FFFFFF"/>
        </StackPanel>
      </Button>
    </Grid>

    <Border x:Name="Foot" Grid.Row="2" Background="$($T.Foot)" BorderBrush="$($T.Line)" BorderThickness="0,1,0,0" Padding="24,14">
      <StackPanel>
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
          <Button x:Name="BMore" DockPanel.Dock="Right" Padding="10,0" Margin="2,0,0,0" Background="$($T.Acc)" Foreground="$($T.AccFg)" BorderBrush="$($T.Acc)" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="10" Content="&#xE70E;" ToolTip="Mais opções"/>
          <Grid DockPanel.Dock="Right" HorizontalAlignment="Right">
            <Border x:Name="GlowBd" CornerRadius="5" Background="$($T.Acc)" Opacity="0" Margin="2"><Border.Effect><BlurEffect Radius="16"/></Border.Effect></Border>
            <Button x:Name="BGo" Foreground="$($T.AccFg)" Padding="20,8" FontWeight="SemiBold">
              <StackPanel Orientation="Horizontal">
                <TextBlock x:Name="BGoIco" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" Text="&#xE768;" FontSize="12" VerticalAlignment="Center" Margin="0,0,8,0" Foreground="$($T.AccFg)"/>
                <TextBlock x:Name="BGoTxt" Text="Abrir Sandbox" Foreground="$($T.AccFg)"/>
              </StackPanel>
            </Button>
          </Grid>
          <StackPanel x:Name="FootInfo" VerticalAlignment="Center" Margin="0,0,16,0">
            <TextBlock x:Name="FootName" FontWeight="SemiBold" FontSize="13" TextTrimming="CharacterEllipsis"/>
            <WrapPanel x:Name="FootIcons" Margin="0,3,0,0"/>
            <TextBlock x:Name="Resumo" Visibility="Collapsed"/>
          </StackPanel>
        </DockPanel>
      </StackPanel>
    </Border>

    <!-- Folha de opções que sobe do rodapé -->
    <Grid x:Name="Sheet" Grid.RowSpan="3" Visibility="Collapsed">
      <Border x:Name="SheetDim" Background="#59000000" Opacity="0"/>
      <Border x:Name="SheetCard" VerticalAlignment="Bottom" Background="$($T.Sheet)" BorderBrush="$($T.Line)" BorderThickness="1,1,1,0" CornerRadius="12,12,0,0" Padding="14,8,14,16">
        <Border.RenderTransform><TranslateTransform x:Name="SheetY" Y="320"/></Border.RenderTransform>
        <StackPanel>
          <Border Width="36" Height="4" CornerRadius="2" Background="$($T.Off)" Opacity="0.6" Margin="0,0,0,10"/>
          <TextBlock x:Name="SheetTitle" FontWeight="SemiBold" FontSize="14" Margin="6,0,0,8"/>
          <UniformGrid x:Name="SheetItems" Columns="2"/>
        </StackPanel>
      </Border>
    </Grid>

    <!-- Caixa central no estilo do Windows 11 -->
    <Grid x:Name="Dlg" Grid.RowSpan="3" Visibility="Collapsed">
      <Border x:Name="DlgDim" Background="#59000000" Opacity="0"/>
      <Border x:Name="DlgCard" MaxWidth="400" Margin="16" VerticalAlignment="Center" HorizontalAlignment="Stretch" Background="$($T.Sheet)" BorderBrush="$($T.Line)" BorderThickness="1" CornerRadius="8" RenderTransformOrigin="0.5,0.5" Opacity="0">
        <Border.RenderTransform><ScaleTransform x:Name="DlgScale" ScaleX="1.04" ScaleY="1.04"/></Border.RenderTransform>
        <StackPanel>
          <StackPanel Margin="24,22,24,22">
            <TextBlock x:Name="DlgTitle" FontSize="20" FontWeight="SemiBold" Margin="0,0,0,14"/>
            <ContentControl x:Name="DlgContent" Focusable="False" IsTabStop="False"/>
          </StackPanel>
          <Border Background="$($T.Foot)" BorderBrush="$($T.Line)" BorderThickness="0,1,0,0" CornerRadius="0,0,8,8" Padding="24,18">
            <UniformGrid Columns="2">
              <Button x:Name="DlgOk" Margin="0,0,4,0" Padding="12,6" FontWeight="SemiBold"/>
              <Button x:Name="DlgCancel" Content="Cancelar" Margin="4,0,0,0" Padding="12,6"/>
            </UniformGrid>
          </Border>
        </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
"@
$w = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$c = @{}; $xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object { $n = $_.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml'); $o = $w.FindName($n); if ($o) { $c[$n] = $o } }


# Utilitários
function Col($hex) { [Windows.Media.ColorConverter]::ConvertFromString($hex) }
function Br($hex) { New-Object Windows.Media.SolidColorBrush (Col $hex) }
# Idiomas: a interface é escrita em português; uma passada pela árvore troca os textos pelo idioma escolhido (idiomas.tsv)
$langF = "$dataDir\idioma.txt"
$langs = [ordered]@{ pt = 'Português'; en = 'English'; es = 'Español'; fr = 'Français'; de = 'Deutsch'; it = 'Italiano' }
$script:lang = $(if (Test-Path $langF) { ([IO.File]::ReadAllText($langF)).Trim() } else { 'sistema' })
function Get-LangCode { if ($script:lang -ne 'sistema') { return $script:lang }; $k = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName; if ($langs.Contains($k)) { $k } else { 'en' } }
$script:tr = @{}; $script:trRx = @()
function Load-Lang {
  $script:tr = New-Object "Collections.Generic.Dictionary[string,string]"; $script:trRx = @(); $code = Get-LangCode; if ($code -eq 'pt') { return }
  $col = [array]::IndexOf(@('en', 'es', 'fr', 'de', 'it'), $code) + 1; $f = Join-Path $cfgDir 'idiomas.tsv'
  if ($col -lt 1 -or -not (Test-Path $f)) { return }
  foreach ($ln in [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8)) { $p = $ln.Split("`t"); if ($p.Count -lt 6) { continue }
    if ($p[0].StartsWith('#rx ')) { $script:trRx += , @($p[0].Substring(4), $p[$col]) } else { $script:tr[$p[0]] = $p[$col] } }
}
function Tr([string]$s) {
  if (-not $s -or -not $script:tr.Count) { return $s }
  if ($script:tr.ContainsKey($s)) { return $script:tr[$s] }
  foreach ($r in $script:trRx) { if ($s -cmatch $r[0]) { $m = $matches; $o = $r[1]
      for ($i = $m.Count - 1; $i -ge 1; $i--) { $v = $m[$i]; if ($v.Contains(' · ') -or $script:tr.ContainsKey($v)) { $v = Tr $v }; $o = $o.Replace("`$$i", $v) }; return $o } }
  if ($s.Contains(' · ')) { return ((($s -split ' · ') | ForEach-Object { Tr $_ }) -join ' · ') }
  $s
}
# Guarda o original de cada texto trocado, para poder voltar ao português ou mudar de idioma sem reabrir
$script:trT = @{}; $script:trC = @{}; $script:trTip = @{}
function Tr-Val($map, $el, $cur) { $src = $cur; $e = $map[$el]; if ($e -and $e[1] -ceq $cur) { $src = $e[0] }; $n = Tr $src; if ($n -cne $cur) { $map[$el] = @($src, $n) }; $n }
function Tr-Tree($el) {
  if ($el -is [Windows.Controls.TextBox]) { return }
  if ($el -is [Windows.Controls.TextBlock]) { $o = $el.Text; if ($o) { $n = Tr-Val $script:trT $el $o; if ($n -cne $o) { $el.Text = $n } } }
  elseif ($el -is [Windows.Controls.ContentControl] -and $el.Content -is [string]) { $o = $el.Content; $n = Tr-Val $script:trC $el $o; if ($n -cne $o) { $el.Content = $n } }
  if ($el -is [Windows.FrameworkElement] -and $el.ToolTip -is [string]) { $o = $el.ToolTip; $n = Tr-Val $script:trTip $el $o; if ($n -cne $o) { $el.ToolTip = $n } }
  if ($el -is [Windows.Controls.TextBlock]) { return }
  foreach ($ch in [Windows.LogicalTreeHelper]::GetChildren($el)) { if ($ch -is [Windows.DependencyObject]) { Tr-Tree $ch } }
}
$script:trOn = $false
function Tr-Now { if ($script:trOn) { Tr-Tree $w } }
Load-Lang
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
  $dec = New-Object Windows.Media.Imaging.IconBitmapDecoder((New-Object Uri $iconF), 'None', 'OnLoad')
  $w.Icon = $dec.Frames | Sort-Object { $_.PixelWidth } -Descending | Select-Object -First 1
  $c.AppIco.Source = $dec.Frames | Where-Object { $_.PixelWidth -eq 32 } | Select-Object -First 1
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
[Windows.Controls.DockPanel]::SetDock($shield, 'Right'); $shield.Cursor = 'Hand'
$shield.Add_MouseLeftButtonUp({ Show-IsoInfo })
$shSp = New-Object Windows.Controls.StackPanel; $shSp.Orientation = 'Horizontal'
$shIco = New-Object Windows.Controls.TextBlock; $shIco.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $shIco.FontSize = 16; $shIco.VerticalAlignment = 'Center'; $shIco.Foreground = Br '#0F7B0F'
$shTxt = New-Object Windows.Controls.TextBlock; $shTxt.FontSize = 14; $shTxt.FontWeight = 'SemiBold'; $shTxt.Margin = '7,0,0,0'; $shTxt.VerticalAlignment = 'Center'; $shTxt.Foreground = Br '#0F7B0F'
[void]$shSp.Children.Add($shIco); [void]$shSp.Children.Add($shTxt); $shield.Child = $shSp
$ttl = New-Object Windows.Controls.TextBlock; $ttl.Text = 'Abrir o Sandbox'; $ttl.FontSize = 28; $ttl.FontWeight = 'SemiBold'
# Idioma: botãozinho discreto ao lado do medidor
$bLang = New-Object Windows.Controls.Border; $bLang.CornerRadius = 16; $bLang.Padding = '10,7'; $bLang.Margin = '0,0,8,0'; $bLang.VerticalAlignment = 'Center'; $bLang.Cursor = 'Hand'; $bLang.Background = Br '#00000000'; $bLang.ToolTip = 'Idioma'
[Windows.Controls.DockPanel]::SetDock($bLang, 'Right')
$blSp = New-Object Windows.Controls.StackPanel; $blSp.Orientation = 'Horizontal'
$blIco = New-Object Windows.Controls.ContentControl; $blIco.VerticalAlignment = 'Center'; $blIco.Focusable = $false
$blTxt = New-Object Windows.Controls.TextBlock; $blTxt.FontSize = 12; $blTxt.Margin = '6,0,0,0'; $blTxt.VerticalAlignment = 'Center'; $blTxt.Foreground = Br $T.Sub; $blTxt.Text = (Get-LangCode).ToUpper()
[void]$blSp.Children.Add($blIco); [void]$blSp.Children.Add($blTxt); $bLang.Child = $blSp
$script:langFlagCode = @{ pt = 'br'; en = 'us'; es = 'es'; fr = 'fr'; de = 'de'; it = 'it' }
$bLang.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $bLang.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 200 })
$bLang.Add_MouseLeftButtonUp({ Show-LangMenu })
[void]$hdTop.Children.Add($shield); [void]$hdTop.Children.Add($bLang); [void]$hdTop.Children.Add($ttl)
$sub = New-Object Windows.Controls.TextBlock; $sub.Style = $subStyle; $sub.Text = 'Escolha como ele abre. Tudo lá dentro some quando você fecha.'; $sub.Margin = '0,2,0,0'
[void]$hd.Children.Add($hdTop); [void]$hd.Children.Add($sub)
[void]$c.Body.Children.Add($hd); [void]$sections.Add($hd)

# Predefinição
$sP = Add-Section 'Predefinição'
$sP.Card.Padding = '14,12'
# Duas linhas fixas: as prontas em blocos (ícone, nome e resumo) e as suas em etiquetas com contorno, que rolam para o lado
$rowBuilt = New-Object Windows.Controls.Primitives.UniformGrid; $rowBuilt.Rows = 1
[void]$sP.Rows.Children.Add($rowBuilt)
# Suas: grade de 3 colunas como as prontas; cresce para baixo em vez de cortar
$rowUser = New-Object Windows.Controls.Primitives.UniformGrid; $rowUser.Columns = 3; $rowUser.Margin = '0,8,0,0'; $userStrip = $rowUser
[void]$sP.Rows.Children.Add($rowUser)
function New-Tile($glyph, $title, $desc, [scriptblock]$click) {
  $bd = New-Object Windows.Controls.Border; $bd.Margin = '0,0,6,0'; $bd.CornerRadius = 8; $bd.BorderThickness = 1
  $bd.BorderBrush = Br '#00000000'; $bd.Background = Br $T.Seg; $bd.Padding = '12,9'; $bd.Cursor = 'Hand'
  $dp = New-Object Windows.Controls.DockPanel
  $ie = New-IconEl ([string]$glyph) 18; $gi = $ie.Tb; $gi.Foreground = Br $T.Acc; $gi.VerticalAlignment = 'Center'
  [Windows.Controls.DockPanel]::SetDock($ie.El, 'Left'); [void]$dp.Children.Add($ie.El)
  $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '10,0,0,0'; $sp.VerticalAlignment = 'Center'
  $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $title; $t1.FontSize = 13; $t1.FontWeight = 'SemiBold'; $t1.TextTrimming = 'CharacterEllipsis'
  $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $desc; $t2.FontSize = 11; $t2.Foreground = Br $T.Sub; $t2.TextTrimming = 'CharacterEllipsis'
  [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$dp.Children.Add($sp); $bd.Child = $dp
  $bd.Tag = @{ Sel = $false; Click = $click; Glyph = $gi; GlyphEl = $ie.El; Panel = $sp; Text = $t1; Rest = $T.Seg; RestBorder = '#00000000' }
  $bd.Add_MouseEnter({ param($x) if (-not $x.Tag.Sel) { CAnim $x.Background $T.Hover 160 } })
  $bd.Add_MouseLeave({ param($x) if (-not $x.Tag.Sel) { CAnim $x.Background $x.Tag.Rest 260 } })
  $bd.Add_MouseLeftButtonUp({ param($x) & $x.Tag.Click $x })
  $bd
}
$script:presetCards = New-Object Collections.ArrayList; $script:presetSel = -1
$accC = Col $T.Acc; $accTint = [Windows.Media.Color]::FromArgb(0x26, $accC.R, $accC.G, $accC.B)
function New-Card($glyph, $title, $desc, [scriptblock]$click) {
  $bd = New-Object Windows.Controls.Border; $bd.Margin = '0,0,6,6'; $bd.CornerRadius = 6; $bd.BorderThickness = 1
  $bd.BorderBrush = Br '#00000000'; $bd.Background = Br $T.Seg; $bd.Padding = '10,6,12,6'; $bd.Cursor = 'Hand'; $bd.ToolTip = $desc
  $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
  $gi = New-Object Windows.Controls.TextBlock; $gi.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $gi.FontSize = 14; $gi.Text = $glyph; $gi.Foreground = Br $T.Acc; $gi.VerticalAlignment = 'Center'
  $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $title; $t1.FontSize = 13; $t1.Margin = '8,0,0,0'; $t1.VerticalAlignment = 'Center'; $t1.MaxWidth = 160; $t1.TextTrimming = 'CharacterEllipsis'
  [void]$sp.Children.Add($gi); [void]$sp.Children.Add($t1); $bd.Child = $sp
  $bd.Tag = @{ Sel = $false; Click = $click; Glyph = $gi; Panel = $sp; Text = $t1; Rest = $T.Seg; RestBorder = '#00000000' }
  $bd.Add_MouseEnter({ param($x) if (-not $x.Tag.Sel) { CAnim $x.Background $T.Hover 160 } })
  $bd.Add_MouseLeave({ param($x) if (-not $x.Tag.Sel) { CAnim $x.Background $x.Tag.Rest 260 } })
  $bd.Add_MouseLeftButtonUp({ param($x) & $x.Tag.Click $x })
  $bd
}
function Get-PresetSummary($p) {
  $a = @("$($p.ram) GB", $(if ($p.net) { 'internet' } else { 'offline' }))
  ($a -join ' · ')
}
function Select-Preset([int]$i) {
  $script:presetSel = $i
  for ($k = 0; $k -lt $script:presetCards.Count; $k++) {
    $cd = $script:presetCards[$k]; $on = ($k -eq $i); $cd.Tag.Sel = $on
    # Selecionada preenchida com o destaque; as outras só com fundo suave, sem borda
    CAnim $cd.Background $(if ($on) { $T.Acc } else { $cd.Tag.Rest }) 220
    CAnim $cd.BorderBrush $(if ($on) { $T.Acc } else { $cd.Tag.RestBorder }) 220
    $fg = $(if ($on) { $T.AccFg } else { $T.Fg })
    $cd.Tag.Text.Foreground = Br $fg; $cd.Tag.Glyph.Foreground = Br $(if ($on) { $T.AccFg } else { $T.Acc })
    foreach ($ch in $cd.Tag.Panel.Children) { if ($ch -ne $cd.Tag.Text -and $ch -ne $cd.Tag.Glyph) { $ch.Foreground = Br $(if ($on) { $T.AccFg } else { $T.Sub }) } }
    if ($cd.Tag.Dots) { $cd.Tag.Dots.Foreground = Br $(if ($on) { $T.AccFg } else { $T.Fg }) }
  }
}
# Nome em destaque + detalhes em etiquetas
$pBar = New-Object Windows.Controls.WrapPanel; $pBar.Margin = '2,6,0,2'
$pKind = New-Object Windows.Controls.TextBlock; $pKind.Style = $subStyle; $pKind.VerticalAlignment = 'Center'; $pKind.Margin = '0,0,6,0'
$pName = New-Object Windows.Controls.TextBlock; $pName.FontWeight = 'SemiBold'; $pName.FontSize = 14; $pName.VerticalAlignment = 'Center'; $pName.Margin = '0,0,10,0'
$pChips = New-Object Windows.Controls.WrapPanel; $pChips.VerticalAlignment = 'Center'
[void]$pBar.Children.Add($pKind); [void]$pBar.Children.Add($pName); [void]$pBar.Children.Add($pChips)
# (linha com nome e detalhes não aparece mais: o rodapé já mostra isso)
function Set-Chips($panel, [string[]]$items) {
  $panel.Children.Clear()
  foreach ($chipTxt in $items) {
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 4; $b.Background = Br $T.Seg; $b.Padding = '6,1'; $b.Margin = '0,2,4,2'
    $x = New-Object Windows.Controls.TextBlock; $x.Text = $chipTxt; $x.FontSize = 11; $x.Foreground = Br $T.Sub; $b.Child = $x; [void]$panel.Children.Add($b)
  }
}
# Conteúdo da caixa de salvar/editar predefinição (mostrado dentro de Show-Dlg)
# Ícone pode ser um símbolo do Windows (Segoe Fluent Icons) ou um emoji (Segoe UI Emoji)
function Test-Glyph($g) { [bool]($g -and $g.Length -eq 1 -and [int][char]$g -ge 0xE000 -and [int][char]$g -le 0xF8FF) }
function Set-IconText($tb, $g) { $tb.Text = $g; $tb.FontFamily = $(if (Test-Glyph $g) { 'Segoe Fluent Icons, Segoe MDL2 Assets' } else { 'Segoe UI Emoji' }) }
function Get-EmoHex($e) { $h = @(); for ($i = 0; $i -lt $e.Length; $i++) { $cp = [char]::ConvertToUtf32($e, $i); if ($cp -gt 0xFFFF) { $i++ }; $h += '{0:x}' -f $cp }; $h }
function New-IconEl($g, [double]$size) {
  $gr = New-Object Windows.Controls.Grid; $gr.VerticalAlignment = 'Center'
  $tb = New-Object Windows.Controls.TextBlock; $tb.FontSize = $size; $tb.HorizontalAlignment = 'Center'; $tb.VerticalAlignment = 'Center'; Set-IconText $tb $g; [void]$gr.Children.Add($tb)
  if (-not (Test-Glyph $g)) {
    $im = New-Object Windows.Controls.Image; $im.Width = $size * 1.25; $im.Height = $size * 1.25; [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality'); [void]$gr.Children.Add($im)
    $hx = @(Get-EmoHex $g); $full = $hx -join '-'; $nofe = @($hx | Where-Object { $_ -ne 'fe0f' }) -join '-'; $key = "emo-$full"
    if (-not $script:webImgs[$key]) { $script:webImgs[$key] = New-Object Collections.ArrayList }; [void]$script:webImgs[$key].Add($im)
    $f = Get-IcoFile $key
    if (Test-Path $f) { $im.Source = Load-Bmp $f; if ($im.Source) { $tb.Visibility = 'Hidden' } }
    elseif (-not $script:icoAsked[$key]) {
      $script:icoAsked[$key] = $true
      [void]$script:icoQueue.Add(@{ key = $key; file = $f; urls = @("https://cdn.jsdelivr.net/npm/@lobehub/fluent-emoji-3d/assets/$full.webp", "https://cdn.jsdelivr.net/npm/@lobehub/fluent-emoji-3d/assets/$nofe.webp", "https://cdn.jsdelivr.net/gh/jdecked/twemoji@15.1.0/assets/72x72/$nofe.png") })
      $icoKick.Stop(); $icoKick.Start()
    }
  }
  @{ El = $gr; Tb = $tb }
}
function Get-PresetIcon($p) { if ($p.emoji) { [string]$p.emoji } elseif ($p.icone) { [string][char][int]$p.icone } else { [string][char]0xE734 } }
if (-not ('EmoKey' -as [type])) { Add-Type 'using System; using System.Runtime.InteropServices; public static class EmoKey { [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr e); public static void Open() { keybd_event(0x5B,0,0,UIntPtr.Zero); keybd_event(0xBE,0,0,UIntPtr.Zero); keybd_event(0xBE,0,2,UIntPtr.Zero); keybd_event(0x5B,0,2,UIntPtr.Zero); } }' }
$editContent = New-Object Windows.Controls.StackPanel
function New-Lbl($t) { $l = New-Object Windows.Controls.TextBlock; $l.Text = $t; $l.FontSize = 13; $l.Margin = '0,0,0,6'; $l }
# Linha de cima: prévia grande do ícone ao lado do nome
$topG = New-Object Windows.Controls.DockPanel
$prevB = New-Object Windows.Controls.Border; $prevB.Width = 64; $prevB.Height = 64; $prevB.CornerRadius = 12; $prevB.Background = New-Object Windows.Media.SolidColorBrush $accTint; $prevB.BorderThickness = 1; $prevB.BorderBrush = Br $T.Acc; $prevB.Margin = '0,0,14,0'; $prevB.VerticalAlignment = 'Bottom'
$prevT = New-Object Windows.Controls.TextBlock
[Windows.Controls.DockPanel]::SetDock($prevB, 'Left'); [void]$topG.Children.Add($prevB)
$nameSp = New-Object Windows.Controls.StackPanel; $nameSp.VerticalAlignment = 'Bottom'
[void]$nameSp.Children.Add((New-Lbl 'Nome'))
$tbName = New-Object Windows.Controls.TextBox; $tbName.Height = 34; $tbName.VerticalContentAlignment = 'Center'; [void]$nameSp.Children.Add($tbName)
[void]$topG.Children.Add($nameSp); [void]$editContent.Children.Add($topG)
$saveErr = New-Object Windows.Controls.TextBlock; $saveErr.FontSize = 12; $saveErr.Foreground = Br '#C42B1C'; $saveErr.Margin = '78,6,0,0'; $saveErr.Visibility = 'Collapsed'; [void]$editContent.Children.Add($saveErr)
# Abas: símbolos do Windows ou emojis
$icoHead = New-Object Windows.Controls.DockPanel; $icoHead.Margin = '0,18,0,8'
$icoL = New-Lbl 'Ícone'; $icoL.Margin = '0'; $icoL.VerticalAlignment = 'Center'
$icoTabs = New-Seg @('Símbolos', 'Emojis') { param($i, $prev) Show-IcoTab $i }
[Windows.Controls.DockPanel]::SetDock($icoTabs.Root, 'Right'); [void]$icoHead.Children.Add($icoTabs.Root); [void]$icoHead.Children.Add($icoL)
[void]$editContent.Children.Add($icoHead)
$script:icoBtns = New-Object Collections.ArrayList; $script:saveGlyph = [string][char]0xE734
function New-IcoGrid($list, [bool]$emoji) {
  $gr = New-Object Windows.Controls.Primitives.UniformGrid; $gr.Columns = 8; $gr.HorizontalAlignment = 'Center'
  foreach ($g in $list) {
    $ib = New-Object Windows.Controls.Border; $ib.Width = 40; $ib.Height = 38; $ib.CornerRadius = 6; $ib.Margin = '2'; $ib.Cursor = 'Hand'; $ib.BorderThickness = 1; $ib.BorderBrush = Br $T.Line; $ib.Background = Br $T.Seg
    $ie = New-IconEl $g $(if ($emoji) { 18 } else { 16 }); $ie.El.HorizontalAlignment = 'Center'; $ib.Child = $ie.El; $ib.Resources['tb'] = $ie.Tb
    $ib.Tag = $g; $ib.Add_MouseLeftButtonUp({ param($x) Set-SaveGlyph $x.Tag })
    $ib.Add_MouseEnter({ param($x) if ($x.Tag -ne $script:saveGlyph) { CAnim $x.Background $T.Hover 120 } }); $ib.Add_MouseLeave({ param($x) if ($x.Tag -ne $script:saveGlyph) { CAnim $x.Background $T.Seg 200 } })
    [void]$script:icoBtns.Add($ib); [void]$gr.Children.Add($ib)
  }
  $gr
}
$symList = @(0xE734, 0xEB51, 0xE7FC, 0xE943, 0xE8D6, 0xE714, 0xE8F1, 0xE77B, 0xE7C3, 0xE945, 0xE913, 0xEA18, 0xE774, 0xE72E, 0xE7F4, 0xE8EF, 0xE8B7, 0xE80F, 0xE821, 0xE722, 0xE7B8, 0xE90F, 0xE9D9, 0xE8C8) | ForEach-Object { [string][char]$_ }
$emoList = @(0x1F9EA, 0x1F6E1, 0x1F680, 0x1F3AE, 0x1F4BB, 0x1F310, 0x1F512, 0x1F9F0, 0x1F41E, 0x1F525, 0x2B50, 0x1F4E6, 0x1F3B5, 0x1F3AC, 0x1F4DA, 0x1F4BC, 0x1F527, 0x1F9E0, 0x1F47E, 0x1F575, 0x1F52C, 0x1F3E0, 0x1F4F7, 0x2764) | ForEach-Object { [char]::ConvertFromUtf32($_) }
$symGrid = New-IcoGrid $symList $false; [void]$editContent.Children.Add($symGrid)
$emoBox = New-Object Windows.Controls.StackPanel; $emoBox.Visibility = 'Collapsed'
$emoHold = New-Object Windows.Controls.ContentControl; $emoHold.Focusable = $false; [void]$emoBox.Children.Add($emoHold)
$emoOther = New-Object Windows.Controls.DockPanel; $emoOther.Margin = '4,10,4,0'
$emoL = New-Object Windows.Controls.TextBlock; $emoL.Text = 'Outro emoji:'; $emoL.VerticalAlignment = 'Center'; $emoL.Margin = '0,0,8,0'; [Windows.Controls.DockPanel]::SetDock($emoL, 'Left'); [void]$emoOther.Children.Add($emoL)
$bEmoPanel = New-Object Windows.Controls.Button; $bEmoPanel.Content = 'Abrir emojis do Windows'; $bEmoPanel.Margin = '8,0,0,0'; $bEmoPanel.Padding = '10,4'; [Windows.Controls.DockPanel]::SetDock($bEmoPanel, 'Right'); [void]$emoOther.Children.Add($bEmoPanel)
$tbEmo = New-Object Windows.Controls.TextBox; $tbEmo.Height = 30; $tbEmo.VerticalContentAlignment = 'Center'; $tbEmo.FontFamily = 'Segoe UI Emoji'; $tbEmo.FontSize = 15; [void]$emoOther.Children.Add($tbEmo)
[void]$emoBox.Children.Add($emoOther)
$emoHint = New-Object Windows.Controls.TextBlock; $emoHint.Style = $subStyle; $emoHint.FontSize = 11; $emoHint.Margin = '4,6,4,0'; $emoHint.TextWrapping = 'Wrap'; $emoHint.Text = 'Dica: com o cursor na caixa, Windows + ponto (.) abre o painel de emojis.'
[void]$emoBox.Children.Add($emoHint)
[void]$editContent.Children.Add($emoBox)
$tbEmo.Add_TextChanged({ $t = $tbEmo.Text.Trim(); if ($t) { $e = [Globalization.StringInfo]::GetNextTextElement($t); if (-not (Test-Glyph $e)) { Set-SaveGlyph $e } } })
$bEmoPanel.Add_Click({ $tbEmo.Focus() | Out-Null; $tbEmo.Text = ''; $w.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action]{ [EmoKey]::Open() }) | Out-Null })
function Show-IcoTab([int]$i) { $symGrid.Visibility = $(if ($i -eq 0) { 'Visible' } else { 'Collapsed' }); $emoBox.Visibility = $(if ($i -eq 1) { 'Visible' } else { 'Collapsed' }) }
function Set-SaveGlyph($g) {
  $script:saveGlyph = [string]$g; $pe = New-IconEl $script:saveGlyph 28; $pe.Tb.Foreground = Br $T.Acc; $pe.El.HorizontalAlignment = 'Center'; $prevB.Child = $pe.El
  foreach ($b in $script:icoBtns) { $on = ($b.Tag -eq $g); CAnim $b.Background $(if ($on) { $accTint } else { Col $T.Seg }) 160; CAnim $b.BorderBrush $(if ($on) { $T.Acc } else { $T.Line }) 160; if (Test-Glyph $b.Tag) { $b.Resources['tb'].Foreground = Br $(if ($on) { $T.Acc } else { $T.Fg }) } }
}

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
$rowOf = @{}
# Busca
$srchG = New-Object Windows.Controls.Grid; $srchG.Margin = '10,10,10,6'
$tbFind = New-Object Windows.Controls.TextBox; $tbFind.Padding = '20,0,0,0'
$fGl = New-Object Windows.Controls.TextBlock; $fGl.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $fGl.Text = [char]0xE721; $fGl.FontSize = 12; $fGl.Foreground = Br $T.Sub; $fGl.Margin = '10,0,0,0'; $fGl.VerticalAlignment = 'Center'; $fGl.IsHitTestVisible = $false
$fPh = New-Object Windows.Controls.TextBlock; $fPh.Text = 'Buscar app'; $fPh.FontSize = 13; $fPh.Foreground = Br $T.Sub; $fPh.Margin = '30,0,0,0'; $fPh.VerticalAlignment = 'Center'; $fPh.IsHitTestVisible = $false
[void]$srchG.Children.Add($tbFind); [void]$srchG.Children.Add($fGl); [void]$srchG.Children.Add($fPh)
[void]$sAp.Rows.Children.Add($srchG)
$findEmpty = New-Object Windows.Controls.TextBlock; $findEmpty.Style = $subStyle; $findEmpty.Margin = '10,6,10,8'; $findEmpty.Visibility = 'Collapsed'
[void]$sAp.Rows.Children.Add($findEmpty)
# Sugestões rápidas sob a busca (só as que ainda não estão na lista)
$suggBox = New-Object Windows.Controls.WrapPanel; $suggBox.Margin = '36,2,10,4'
function New-GroupTitle($title, $sub, $glyph) {
  $g = New-Object Windows.Controls.DockPanel; $g.Margin = '10,12,10,4'
  $ic = New-Object Windows.Controls.TextBlock; $ic.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $ic.Text = $glyph; $ic.FontSize = 16; $ic.Foreground = Br $T.Acc; $ic.Margin = '0,1,10,0'; $ic.VerticalAlignment = 'Top'
  [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$g.Children.Add($ic)
  $sp = New-Object Windows.Controls.StackPanel
  $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $title; $t1.FontSize = 14; $t1.FontWeight = 'SemiBold'; [void]$sp.Children.Add($t1)
  $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.Style = $subStyle; $t2.FontSize = 12; $t2.TextWrapping = 'Wrap'; [void]$sp.Children.Add($t2)
  [void]$g.Children.Add($sp); $g
}
[void]$sAp.Rows.Children.Add((New-GroupTitle 'Baixados dentro do Sandbox' 'Instalados na versão mais recente toda vez que o Sandbox abre. Precisam de internet.' ([char]0xE896)))
[void]$sAp.Rows.Children.Add($suggBox)
# Sem internet: a lista continua visível (apagada) e um aviso diz por que nada será instalado
$appNote = New-Panel
$netWarn = New-Object Windows.Controls.Border; $netWarn.CornerRadius = 8; $netWarn.Padding = '12,10'; $netWarn.Margin = '8,4,8,6'; $netWarn.BorderThickness = 1
$wc = Col $(if ($dark) { '#FCE100' } else { '#9D5D00' }); $netWarn.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x1A, $wc.R, $wc.G, $wc.B)); $netWarn.BorderBrush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x66, $wc.R, $wc.G, $wc.B))
$nwD = New-Object Windows.Controls.DockPanel
$bNetOn = New-Object Windows.Controls.Button; $bNetOn.Content = 'Ligar a Internet'; $bNetOn.Padding = '12,4'; $bNetOn.VerticalAlignment = 'Center'; $bNetOn.Margin = '10,0,0,0'
[Windows.Controls.DockPanel]::SetDock($bNetOn, 'Right'); [void]$nwD.Children.Add($bNetOn)
$nwI = New-Object Windows.Controls.TextBlock; $nwI.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $nwI.Text = [char]0xE7BA; $nwI.FontSize = 16; $nwI.Foreground = New-Object Windows.Media.SolidColorBrush $wc; $nwI.Margin = '0,1,10,0'; $nwI.VerticalAlignment = 'Top'
[Windows.Controls.DockPanel]::SetDock($nwI, 'Left'); [void]$nwD.Children.Add($nwI)
$nt = New-Object Windows.Controls.TextBlock; $nt.TextWrapping = 'Wrap'; $nt.FontSize = 12; $nt.Text = 'A Internet está desligada, então nenhum app desta lista será instalado. Você pode escolher os apps agora; eles só entram quando a Internet estiver ligada.'
[void]$nwD.Children.Add($nt); $netWarn.Child = $nwD; [void]$appNote.Children.Add($netWarn); [void]$sAp.Rows.Children.Add($appNote)
$bNetOn.Add_Click({ $sNet.IsChecked = $true; Update-Ui; Show-Toast 'Internet ligada' })
$appPanel = New-Panel; [void]$sAp.Rows.Children.Add($appPanel)
$buscaSeg = New-Seg @('Google', 'DuckDuckGo') { param($i, $prev) Update-Ui }
$bRow = Add-Row $sAp 'Buscador dos navegadores' 'Firefox e Chrome abrem direto nele, sem telas de boas-vindas' $buscaSeg.Root $appPanel
$buscaRow = $bRow.Parent.Parent.Parent
function Test-Extra($a) { [bool]($a.id -and -not $a.pasta -and -not $a.arquivo) }

# Ícones dos apps: favicon do site oficial, guardado em "icones" (baixado em segundo plano, uma vez)
$icoDir = Join-Path $dataDir 'icones'
$script:webImgs = @{}; $script:icoQueue = New-Object Collections.ArrayList; $script:icoAsked = @{}
function Get-IcoFile($key) { Join-Path $icoDir (($key -replace '[^\w\.-]', '_') + '.png') }
function Load-Bmp($f) { try { $b = New-Object Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.UriSource = [Uri]$f; $b.CacheOption = 'OnLoad'; $b.DecodePixelWidth = 32; $b.EndInit(); $b.Freeze(); $b } catch { $null } }
function New-WebIcon($key, $dom, $id, $url = $null) {
  $g = New-Object Windows.Controls.Grid; $g.Width = 16; $g.Height = 16; $g.VerticalAlignment = 'Center'
  $fb = New-Object Windows.Controls.TextBlock; $fb.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $fb.Text = [char]0xE74C; $fb.FontSize = 14; $fb.Foreground = Br $T.Sub; [void]$g.Children.Add($fb)
  $im = New-Object Windows.Controls.Image; $im.Width = 16; $im.Height = 16; [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality'); [void]$g.Children.Add($im)
  if (-not $script:webImgs[$key]) { $script:webImgs[$key] = New-Object Collections.ArrayList }; [void]$script:webImgs[$key].Add($im)
  $f = Get-IcoFile $key
  if (Test-Path $f) { $im.Source = Load-Bmp $f; if ($im.Source) { $fb.Visibility = 'Collapsed' } }
  elseif (-not $script:icoAsked[$key]) { $script:icoAsked[$key] = $true; [void]$script:icoQueue.Add(@{ key = $key; dom = $dom; id = $id; file = $f; url = $url }); $icoKick.Stop(); $icoKick.Start() }
  $g
}
$icoScript = { param($items, $dir)
  [Console]::OutputEncoding = [Text.Encoding]::UTF8; [Net.ServicePointManager]::SecurityProtocol = 'Tls12'; Add-Type -AssemblyName PresentationCore
  function Test-Img($f) { try { $st = [IO.File]::OpenRead($f); try { $d = [Windows.Media.Imaging.BitmapDecoder]::Create($st, 'None', 'OnLoad'); $d.Frames.Count -gt 0 } finally { $st.Close() } } catch { $false } }
  New-Item -ItemType Directory -Force $dir | Out-Null
  foreach ($it in $items) {
    if ($it.urls) { $ok = $false; foreach ($u in $it.urls) { try { Invoke-WebRequest $u -OutFile $it.file -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop; if (Test-Img $it.file) { $ok = $true; break } } catch {} }; if (-not $ok) { Remove-Item $it.file -ErrorAction SilentlyContinue }; @{ key = $it.key; dom = $null; ok = $ok }; continue }
    if ($it.url) { try { Invoke-WebRequest $it.url -OutFile $it.file -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop; @{ key = $it.key; dom = $null; ok = $true }; continue } catch {} }
    $dom = $it.dom
    if (-not $dom -and $it.id) {
      $info = @(winget show --id $it.id --exact --source winget --accept-source-agreements --disable-interactivity 2>$null)
      $u = ($info | Where-Object { $_ -match '^\s*(Homepage|Página inicial|Publisher Url|URL do editor):\s*(https?://\S+)' } | Select-Object -First 1)
      if ($u -match '(https?://\S+)') { try { $dom = ([Uri]$matches[1]).Host } catch {} }
    }
    if (-not $dom) { @{ key = $it.key; dom = $null; ok = $false }; continue }
    $ok = $false
    $srcs = @("https://$dom/apple-touch-icon.png", "https://www.google.com/s2/favicons?domain=$dom&sz=64"); if ($dom -match "chrome\.com$|google\.com$") { [array]::Reverse($srcs) }
    foreach ($src in $srcs) {
      try { Invoke-WebRequest $src -OutFile $it.file -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop; if ((Get-Item $it.file).Length -gt 200) { $ok = $true; break } } catch {}
    }
    @{ key = $it.key; dom = $dom; ok = $ok }
  }
}
$icoKick = New-Object Windows.Threading.DispatcherTimer; $icoKick.Interval = [TimeSpan]::FromMilliseconds(400)
$icoPoll = New-Object Windows.Threading.DispatcherTimer; $icoPoll.Interval = [TimeSpan]::FromMilliseconds(400)
$icoKick.Add_Tick({
  $icoKick.Stop(); if ($script:icoPs -or -not $script:icoQueue.Count) { return }
  $items = @($script:icoQueue); $script:icoQueue.Clear()
  $script:icoPs = [PowerShell]::Create().AddScript($icoScript).AddArgument($items).AddArgument($icoDir); $script:icoH = $script:icoPs.BeginInvoke(); $icoPoll.Start()
})
$icoPoll.Add_Tick({
  if (-not $script:icoH.IsCompleted) { return }; $icoPoll.Stop()
  try { $res = @($script:icoPs.EndInvoke($script:icoH)) } catch { $res = @() }; $script:icoPs.Dispose(); $script:icoPs = $null
  $chg = $false
  foreach ($r in $res) {
    if ($r.dom) { foreach ($a in $script:pcApps) { if ($a.id -eq $r.key -and -not $a.dom) { $a.dom = $r.dom; $chg = $true } } }
    if (-not $r.ok) { continue }
    $bmp = Load-Bmp (Get-IcoFile $r.key); if (-not $bmp) { continue }
    foreach ($im in @($script:webImgs[$r.key])) { if ($im) { $im.Source = $bmp; $im.Parent.Children[0].Visibility = 'Hidden' } }
  }
  if ($chg) { Save-PcApps }
  if ($script:icoQueue.Count) { $icoKick.Start() }
})

# Linha compacta de app: ícone, nome, tempo estimado, alfinete e chave (a descrição fica na dica)
$estSecs = @{ 'Firefox' = 40; 'Chrome' = 45; 'WinRAR' = 15 }
function New-AppRow($name, $desc, $icon, $pin, $sw, [int]$secs) {
  $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 5; $bd.Padding = '10,5'; $bd.Background = Br '#00000000'; $bd.ToolTip = $desc; $bd.Tag = $name
  $bd.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 160 }); $bd.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 260 })
  $dp = New-Object Windows.Controls.DockPanel
  $right = New-Object Windows.Controls.StackPanel; $right.Orientation = 'Horizontal'; $right.VerticalAlignment = 'Center'
  $et = New-Object Windows.Controls.TextBlock; $et.Text = "~$secs s"; $et.FontSize = 11; $et.Foreground = Br $T.Sub; $et.VerticalAlignment = 'Center'; $et.Margin = '0,0,14,0'; $et.ToolTip = 'Tempo estimado para instalar lá dentro'
  $pin.VerticalAlignment = 'Center'; $pin.Margin = '0,0,12,0'; $pin.ToolTip = 'Fixar na barra de tarefas'
  $pg = New-Object Windows.Controls.TextBlock; $pg.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $pg.Text = [char]0xE718; $pg.FontSize = 12; $pin.Content = $pg
  [void]$right.Children.Add($et); [void]$right.Children.Add($pin); [void]$right.Children.Add($sw)
  [Windows.Controls.DockPanel]::SetDock($right, 'Right'); [void]$dp.Children.Add($right)
  $left = New-Object Windows.Controls.StackPanel; $left.Orientation = 'Horizontal'; $left.VerticalAlignment = 'Center'
  [void]$left.Children.Add($icon)
  $nt = New-Object Windows.Controls.TextBlock; $nt.Text = $name; $nt.Margin = '10,0,0,0'; $nt.VerticalAlignment = 'Center'; $nt.TextTrimming = 'CharacterEllipsis'; [void]$left.Children.Add($nt)
  [void]$dp.Children.Add($left); $bd.Child = $dp
  $bd
}
# Lista única: cabeçalho com o que vai e o tempo de preparo, apps fixos, os do winget e, recolhido, "Do seu PC"
$sep0 = New-Object Windows.Controls.Border; $sep0.Height = 1; $sep0.Background = Br $T.Line; $sep0.Margin = '10,0'; [void]$appPanel.Children.Add($sep0)
$listHdr = New-Object Windows.Controls.TextBlock; $listHdr.FontSize = 12; $listHdr.FontWeight = 'SemiBold'; $listHdr.Foreground = Br $T.Sub; $listHdr.Margin = '10,10,10,4'
[void]$appPanel.Children.Add($listHdr)
$appSw = @{}; $pinCb = @{}
$catDom = @{ 'Firefox' = 'www.firefox.com'; 'Chrome' = 'chrome.com'; 'WinRAR' = 'www.win-rar.com' }
foreach ($a in $catalog) {
  $pin = New-Object Windows.Controls.CheckBox; $s = New-Sw
  $row = New-AppRow $a.n ($a.d + ' (botão direito: opções)') (New-WebIcon "cat-$($a.n)" $catDom[$a.n] $null) $pin $s $estSecs[$a.n]
  $row.Add_MouseRightButtonUp({ param($x, $e) $e.Handled = $true; Show-AppMenu $x.Tag })
  [void]$appPanel.Children.Add($row)
  $appSw[$a.n] = $s; $pinCb[$a.n] = $pin; $rowOf[$a.n] = $row
}
$extraPanel = New-Object Windows.Controls.StackPanel; [void]$appPanel.Children.Add($extraPanel)
$suggest = @(
  @{ n = 'VLC'; id = 'VideoLAN.VLC'; dom = 'www.videolan.org' }
  @{ n = '7-Zip'; id = '7zip.7zip'; dom = 'www.7-zip.org' }
  @{ n = 'Brave'; id = 'Brave.Brave'; dom = 'brave.com' }
  @{ n = 'Python'; id = 'Python.Python.3.12'; dom = 'www.python.org' }
  @{ n = 'VS Code'; id = 'Microsoft.VisualStudioCode'; dom = 'code.visualstudio.com' }
  @{ n = 'Notepad++'; id = 'Notepad++.Notepad++'; dom = 'notepad-plus-plus.org' }
  @{ n = 'Discord'; id = 'Discord.Discord'; dom = 'discord.com' }
  @{ n = 'Spotify'; id = 'Spotify.Spotify'; dom = 'www.spotify.com' }
  @{ n = 'Git'; id = 'Git.Git'; dom = 'git-scm.com' }
)
function Add-Extra($r) {
  if (Add-PcApp @{ n = $r.n; id = $r.id; dom = $r.dom }) { Save-PcApps; Render-PcApps; $pcSw[$r.n].IsChecked = $true; Update-Ui; Show-Toast "$($r.n) adicionado" }
}
function Render-Sugg {
  $suggBox.Children.Clear()
  $left = @($suggest | Where-Object { $id = $_.id; -not ($script:pcApps | Where-Object { $_.id -eq $id }) } | Select-Object -First 6)
  if (-not $left.Count) { $suggBox.Visibility = 'Collapsed'; return }
  $lb = New-Object Windows.Controls.TextBlock; $lb.Text = 'Sugestões'; $lb.Style = $subStyle; $lb.FontSize = 12; $lb.Margin = '0,4,8,6'; $lb.VerticalAlignment = 'Center'; [void]$suggBox.Children.Add($lb)
  foreach ($r in $left) {
    $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 12; $ch.Padding = '8,3,10,3'; $ch.Margin = '0,0,6,6'; $ch.Background = Br $T.Seg; $ch.Cursor = 'Hand'; $ch.Tag = $r; $ch.ToolTip = 'Adicionar à lista'
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
    $ic = New-WebIcon $r.id $r.dom $r.id; $ic.Width = 14; $ic.Height = 14; [void]$sp.Children.Add($ic)
    $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $r.n; $tt.FontSize = 12; $tt.Margin = '6,0,0,0'; $tt.VerticalAlignment = 'Center'; [void]$sp.Children.Add($tt)
    $ch.Child = $sp
    $ch.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $ch.Add_MouseLeave({ param($x) CAnim $x.Background $T.Seg 200 })
    $ch.Add_MouseLeftButtonUp({ param($x) Add-Extra $x.Tag })
    [void]$suggBox.Children.Add($ch)
  }
  $suggBox.Visibility = $(if ($tbFind.Text.Trim()) { 'Collapsed' } else { 'Visible' })
}

# Apps do seu PC (começa vazio; o usuário adiciona ou procura)
$pcFile = "$dataDir\apps-pc.json"
$script:pcApps = New-Object Collections.ArrayList
try { $pcJ = Get-Content $pcFile -Raw -Encoding utf8 -ErrorAction Stop | ConvertFrom-Json; foreach ($x in $pcJ) { if ($x.n) { [void]$script:pcApps.Add(@{ n = $x.n; id = $x.id; pasta = $x.pasta; exe = $x.exe; arquivo = $x.arquivo; ico = $x.ico; cat = $x.cat; dom = $x.dom }) } } } catch {}
$pcSw = @{}; $pcPin = @{}
$pcBox = New-Object Windows.Controls.Border; $pcBox.CornerRadius = 8; $pcBox.Margin = '4,18,4,4'; $pcBox.Padding = '4'; $pcBox.Background = Br $T.Seg
$pcBoxSp = New-Object Windows.Controls.StackPanel; $pcBox.Child = $pcBoxSp
$pcHead = New-Object Windows.Controls.Border; $pcHead.CornerRadius = 6; $pcHead.Padding = '8,8'; $pcHead.Background = Br '#00000000'; $pcHead.Cursor = 'Hand'
$pcHead.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 160 }); $pcHead.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 260 })
$phD = New-Object Windows.Controls.DockPanel
$chev = New-Object Windows.Controls.TextBlock; $chev.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $chev.Text = [char]0xE70D; $chev.FontSize = 12; $chev.VerticalAlignment = 'Top'; $chev.Margin = '12,4,2,0'
$chev.RenderTransformOrigin = '0.5,0.5'; $chevRot = New-Object Windows.Media.RotateTransform; $chev.RenderTransform = $chevRot
[Windows.Controls.DockPanel]::SetDock($chev, 'Right'); [void]$phD.Children.Add($chev)
$phSp = New-Object Windows.Controls.DockPanel
$phG = New-Object Windows.Controls.TextBlock; $phG.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $phG.Text = [char]0xE7F4; $phG.FontSize = 16; $phG.Foreground = Br $T.Acc; $phG.Margin = '0,1,10,0'; $phG.VerticalAlignment = 'Top'
[Windows.Controls.DockPanel]::SetDock($phG, 'Left'); [void]$phSp.Children.Add($phG)
$phTx = New-Object Windows.Controls.StackPanel
$phL1 = New-Object Windows.Controls.StackPanel; $phL1.Orientation = 'Horizontal'
$phT = New-Object Windows.Controls.TextBlock; $phT.Text = 'Apps do seu PC'; $phT.FontSize = 14; $phT.FontWeight = 'SemiBold'; $phT.VerticalAlignment = 'Center'
$pcCount = New-Object Windows.Controls.TextBlock; $pcCount.Style = $subStyle; $pcCount.FontSize = 12; $pcCount.Margin = '10,0,0,0'; $pcCount.VerticalAlignment = 'Center'
[void]$phL1.Children.Add($phT); [void]$phL1.Children.Add($pcCount); [void]$phTx.Children.Add($phL1)
$phSub = New-Object Windows.Controls.TextBlock; $phSub.Style = $subStyle; $phSub.FontSize = 12; $phSub.TextWrapping = 'Wrap'; $phSub.Text = 'Programas que já estão instalados no seu PC. Funcionam até sem internet: o Sandbox usa a pasta deles, só leitura.'
[void]$phTx.Children.Add($phSub); [void]$phSp.Children.Add($phTx); [void]$phD.Children.Add($phSp); $pcHead.Child = $phD
[void]$pcBoxSp.Children.Add($pcHead)
$pcBody = New-Panel; [void]$pcBoxSp.Children.Add($pcBody)
[void]$sAp.Rows.Children.Add($pcBox)
$pcBtns = New-Object Windows.Controls.WrapPanel; $pcBtns.Margin = '10,2,10,6'
$bAddPc = New-Object Windows.Controls.Button; $bAddPc.Content = 'Adicionar app...'; $bAddPc.Margin = '0,0,6,4'
$bScan = New-Object Windows.Controls.Button; $bScan.Content = 'Procurar apps relevantes'; $bScan.Margin = '0,0,6,4'
[void]$pcBtns.Children.Add($bAddPc); [void]$pcBtns.Children.Add($bScan); [void]$pcBody.Children.Add($pcBtns)
$pcStatus = New-Object Windows.Controls.TextBlock; $pcStatus.Style = $subStyle; $pcStatus.Margin = '10,0,10,6'
$pcStatus.Text = 'Use "Adicionar app..." para escolher um programa ou instalador, ou "Procurar apps relevantes" para o launcher achar os principais. Com internet, o app é baixado de novo lá dentro; sem internet, usa a pasta do seu PC.'
[void]$pcBody.Children.Add($pcStatus)
$pcList = New-Object Windows.Controls.StackPanel; [void]$pcBody.Children.Add($pcList)
$script:pcOpen = $false
$pcHead.Add_MouseLeftButtonUp({ Set-PcOpen (-not $script:pcOpen) })
function Set-PcOpen([bool]$open) {
  $script:pcOpen = $open; Set-Shown $pcBody $open (-not $script:ready)
  $a = New-Object Windows.Media.Animation.DoubleAnimation; $a.To = $(if ($open) { 180 } else { 0 }); $a.Duration = [TimeSpan]::FromMilliseconds(260); $a.EasingFunction = $ez
  $chevRot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
}
function Get-PcDesc($a) {
  if ($a.arquivo) { 'Abre o instalador lá dentro' }
  elseif ($a.id -and $a.pasta) { 'Baixa de novo lá dentro; se falhar, usa a pasta do seu PC' }
  elseif ($a.id) { 'Baixa de novo lá dentro (precisa de internet)' }
  else { 'Usa a pasta do seu PC, só leitura' }
}
function Save-PcApps { ConvertTo-Json -InputObject @($script:pcApps) -Depth 3 | Set-Content $pcFile -Encoding utf8 }
# Categoria automática pelo nome e pelo id do winget; o usuário corrige pelo botão direito
$pcCats = @('Jogos', 'Programação', 'Escritório', 'Internet', 'Mídia', 'Outros')
function Get-PcCat($a) {
  if ($a.cat -and $pcCats -contains $a.cat) { return $a.cat }
  $k = "$($a.n) $($a.id)"
  if ($k -match 'game|epic|steam|osu|bluestacks|riot|gog|rivatuner|rtss|minecraft|roblox|ubisoft|ea\.|battle\.net') { 'Jogos' }
  elseif ($k -match 'git|code|studio|python|node|jdk|java|temurin|eclipse|godot|cli\b|sdk|ollama|antigravity|docker|terminal|powertoys|unity|unreal|blender') { 'Programação' }
  elseif ($k -match 'office|libreoffice|outlook|word|excel|pdf|notion|obsidian|drive|onenote|evernote') { 'Escritório' }
  elseif ($k -match 'chrome|firefox|browser|brave|opera|discord|telegram|whatsapp|zoom|chatgpt|teams|slack|openbot|claude') { 'Internet' }
  elseif ($k -match 'vlc|ffmpeg|obs|spotify|gimp|audacity|photo|video|music|krita|paint|media|player') { 'Mídia' }
  else { 'Outros' }
}
$script:icoCache = @{}
function Get-PcIcon($a) {
  $path = $(if ($a.ico) { $a.ico } elseif ($a.pasta -and $a.exe) { Join-Path $a.pasta $a.exe } elseif ($a.arquivo) { $a.arquivo })
  if (-not $path -or -not (Test-Path $path)) { return $null }
  if (-not $script:icoCache.Contains($path)) {
    $script:icoCache[$path] = try { $ic = [System.Drawing.Icon]::ExtractAssociatedIcon($path); [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromWidthAndHeight(32, 32)) } catch { $null }
  }
  $script:icoCache[$path]
}
$script:pcFilter = 0
$pcFilterSeg = New-Seg @('Todos', 'Ligados') { param($i, $prev) $script:pcFilter = $i; Apply-Find }; $pcFilterSeg.Index = 0
$pcFilterSeg.Root.Margin = '0,0,0,4'; $pcFilterSeg.Root.VerticalAlignment = 'Center'
$pcBtns.Children.Insert(0, $pcFilterSeg.Root); $pcFilterSeg.Root.Margin = '0,0,10,4'
$catGlyph = @{ 'Jogos' = [char]0xE7FC; 'Programação' = [char]0xE943; 'Escritório' = [char]0xE8A5; 'Internet' = [char]0xE774; 'Mídia' = [char]0xE8B2; 'Outros' = [char]0xE74C }
function Show-CatMenu($anchor, $n) {
  $cur = Get-PcCat ($script:pcApps | Where-Object { $_.n -eq $n } | Select-Object -First 1)
  $items = foreach ($ct in $pcCats) {
    @{ g = $catGlyph[$ct]; t = $ct; d = $(if ($ct -eq $cur) { 'Categoria atual' } else { 'Mover para cá' }); off = ($ct -eq $cur); v = @($n, $ct)
       a = { param($v) $a = $script:pcApps | Where-Object { $_.n -eq $v[0] } | Select-Object -First 1; $a.cat = $v[1]; Save-PcApps; Render-PcApps; Update-Ui } }
  }
  $items = @($items) + @(@{ g = [char]0xE718; t = $(if ($pcPin[$n].IsChecked) { 'Desafixar da barra' } else { 'Fixar na barra de tarefas' }); d = 'Barra de tarefas do Sandbox'; v = $n; a = { param($v) $pcPin[$v].IsChecked = -not $pcPin[$v].IsChecked; Update-Ui } }) + @(@{ g = [char]0xE74D; t = 'Tirar da lista'; d = 'Não aparece mais aqui'; danger = $true; v = $n; a = { param($v) Remove-PcApp $v } })
  Show-Sheet $n $items
}
function Show-AppMenu($n) {
  $sw = $(if ($appSw[$n]) { $appSw[$n] } else { $pcSw[$n] }); $pn = $(if ($pinCb[$n]) { $pinCb[$n] } else { $pcPin[$n] })
  $items = @(
    @{ g = [char]0xE73E; t = $(if ($sw.IsChecked) { 'Não levar para o Sandbox' } else { 'Levar para o Sandbox' }); d = 'O mesmo que a chave da linha'; v = $sw; a = { param($v) $v.IsChecked = -not $v.IsChecked; Update-Ui } }
    @{ g = [char]0xE718; t = $(if ($pn.IsChecked) { 'Desafixar da barra' } else { 'Fixar na barra de tarefas' }); d = 'Barra de tarefas do Sandbox'; v = $pn; a = { param($v) $v.IsChecked = -not $v.IsChecked; Update-Ui } }
  )
  if (-not $appSw[$n]) { $items += @{ g = [char]0xE74D; t = 'Tirar da lista'; d = 'Não aparece mais aqui'; danger = $true; v = $n; a = { param($v) Remove-PcApp $v } } }
  Show-Sheet $n $items
}
function Remove-PcApp($n) { $script:pcApps.Remove(($script:pcApps | Where-Object { $_.n -eq $n } | Select-Object -First 1)); Save-PcApps; Render-PcApps; Update-Ui }
$script:pcHdrs = @{}
function Render-PcApps {
  $keep = @{}; foreach ($k in $pcSw.Keys) { $keep[$k] = @([bool]$pcSw[$k].IsChecked, [bool]$pcPin[$k].IsChecked) }
  foreach ($k in @($rowOf.Keys)) { if ($k -like 'pc:*') { $rowOf.Remove($k) } }
  $pcList.Children.Clear(); $pcSw.Clear(); $pcPin.Clear(); $script:pcHdrs = @{}
  foreach ($ct in $pcCats) {
    # Ligados primeiro dentro de cada categoria
    $grp = @($script:pcApps | Where-Object { -not (Test-Extra $_) -and (Get-PcCat $_) -eq $ct } | Sort-Object @{ e = { -not ($keep[$_.n] -and $keep[$_.n][0]) } }, @{ e = { $_.n } })
    if (-not $grp.Count) { continue }
    $hdr = New-Object Windows.Controls.TextBlock; $hdr.Text = $ct; $hdr.FontSize = 12; $hdr.FontWeight = 'SemiBold'; $hdr.Foreground = Br $T.Sub; $hdr.Margin = '10,10,0,2'
    [void]$pcList.Children.Add($hdr); $script:pcHdrs[$ct] = @{ H = $hdr; Names = @($grp | ForEach-Object { $_.n }) }
    foreach ($a in $grp) {
      $pin = New-Object Windows.Controls.CheckBox; $s = New-Sw
      $src = Get-PcIcon $a
      if ($src) { $icon = New-Object Windows.Controls.Image; $icon.Source = $src; $icon.Width = 16; $icon.Height = 16; $icon.VerticalAlignment = 'Center'; [Windows.Media.RenderOptions]::SetBitmapScalingMode($icon, 'HighQuality') }
      else { $icon = New-Object Windows.Controls.TextBlock; $icon.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $icon.Text = [char]0xE74C; $icon.FontSize = 14; $icon.Width = 16; $icon.Foreground = Br $T.Sub; $icon.VerticalAlignment = 'Center' }
      $secs = $(if ($a.arquivo) { 60 } elseif ($a.id) { 60 } else { 5 })
      $bd = New-AppRow $a.n ((Get-PcDesc $a) + ' (botão direito: opções)') $icon $pin $s $secs
      $bd.Add_MouseRightButtonUp({ param($x, $e) $e.Handled = $true; Show-CatMenu $x $x.Tag })
      [void]$pcList.Children.Add($bd)
      $rowOf["pc:$($a.n)"] = $bd
      if ($keep[$a.n]) { $s.IsChecked = $keep[$a.n][0]; $pin.IsChecked = $keep[$a.n][1] }
      $s.Add_Click({ Update-Ui }); $pin.Add_Click({ Update-Ui })
      $pcSw[$a.n] = $s; $pcPin[$a.n] = $pin
    }
  }
  # Os do winget, na lista principal, logo abaixo dos fixos
  $extraPanel.Children.Clear()
  foreach ($a in @($script:pcApps | Where-Object { Test-Extra $_ } | Sort-Object { $_.n })) {
    $pin = New-Object Windows.Controls.CheckBox; $s = New-Sw
    $row = New-AppRow $a.n "Do winget: $($a.id) (botão direito: opções)" (New-WebIcon $a.id $a.dom $a.id) $pin $s 60
    $row.Add_MouseRightButtonUp({ param($x, $e) $e.Handled = $true; Show-AppMenu $x.Tag })
    [void]$extraPanel.Children.Add($row); $rowOf["pc:$($a.n)"] = $row
    if ($keep[$a.n]) { $s.IsChecked = $keep[$a.n][0]; $pin.IsChecked = $keep[$a.n][1] }
    $s.Add_Click({ Update-Ui }); $pin.Add_Click({ Update-Ui })
    $pcSw[$a.n] = $s; $pcPin[$a.n] = $pin
  }
  Render-Sugg
  $n = @($script:pcApps | Where-Object { -not (Test-Extra $_) }).Count
  $pcCount.Text = $(if ($n) { "$n $(if ($n -eq 1) { 'app' } else { 'apps' })" } else { 'adicione os seus' })
  Apply-Find
}
function Add-PcApp($a) {
  if ($script:pcApps | Where-Object { $_.n -eq $a.n -or ($a.id -and $_.id -eq $a.id) }) { return $false }
  [void]$script:pcApps.Add($a); $true
}

# Procura em segundo plano: winget (para baixar de novo) + registro do Windows (pasta e executável)
$scanScript = {
  [Console]::OutputEncoding = [Text.Encoding]::UTF8
  $reg = foreach ($r in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') {
    Get-ItemProperty $r -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and -not $_.SystemComponent }
  }
  function Find-Exe($e) {
    $exe = $null; $dir = $null
    if ($e.DisplayIcon) { $ic = ($e.DisplayIcon -replace ',\s*-?\d+$', '').Trim('"', ' '); if ($ic -match '\.exe$' -and (Test-Path $ic)) { $exe = $ic } }
    if ($e.InstallLocation -and (Test-Path $e.InstallLocation.Trim('"'))) { $dir = $e.InstallLocation.Trim('"').TrimEnd('\') }
    if (-not $dir -and $exe) { $dir = Split-Path $exe }
    if ($dir -and $exe -and -not $exe.StartsWith($dir, 'OrdinalIgnoreCase')) { $exe = $null }
    if ($dir -and -not $exe) { $exe = (Get-ChildItem $dir -Filter *.exe -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'unins|setup|update|crash|helper' } | Sort-Object Length -Descending | Select-Object -First 1).FullName }
    if ($dir -and $exe) { @{ pasta = $dir; exe = $exe.Substring($dir.Length).TrimStart('\') } }
  }
  $lines = @(winget list --source winget --accept-source-agreements --disable-interactivity 2>$null)
  $di = -1; for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^-{10,}') { $di = $i; break } }
  $out = @()
  if ($di -gt 0) {
    $h = $lines[$di - 1]; $cols = @([regex]::Matches($h, '\S+') | ForEach-Object { $_.Index })
    for ($i = $di + 1; $i -lt $lines.Count; $i++) {
      $l = $lines[$i]; if ($l.Length -le $cols[2]) { continue }
      $name = $l.Substring(0, $cols[1]).Trim(); $id = $l.Substring($cols[1], $cols[2] - $cols[1]).Trim()
      if (-not $id -or $id -match '\s') { continue }
      $e = $reg | Where-Object { $_.DisplayName -eq $name } | Select-Object -First 1
      if (-not $e) { $e = $reg | Where-Object { $_.DisplayName -like "$name*" } | Select-Object -First 1 }
      $f = if ($e) { Find-Exe $e }
      $icp = if ($e -and $e.DisplayIcon) { ($e.DisplayIcon -replace ',\s*-?\d+$', '').Trim('"', ' ') }; if ($icp -and -not ($icp -match '\.(exe|ico)$' -and (Test-Path $icp))) { $icp = $null }
      $nm = $name -replace '\s+v?\d+(\.\d+)+.*$', ''
      do { $old = $nm; $nm = $nm -replace '\s+(version|x64|x86|\(x64\)|\(x86\)|\(64-bit\)|64-bit)$', '' } while ($nm -ne $old)
      $out += @{ n = $nm; id = $id; pasta = $f.pasta; exe = $f.exe; ico = $icp }
    }
  }
  $out
}
$skipId = '^(Microsoft\.(VCRedist|VCLibs|DotNet|WindowsAppRuntime|UI\.Xaml|AppInstaller|Edge|EdgeWebView|WebView2|WindowsTerminal|Teams|OneDrive|Office)|Intel\.|NVIDIA\.|AMD\.|Realtek\.|EPSON\.|HP\.|Canon\.|Logitech\.|Mozilla\.Firefox|Google\.Chrome|7zip\.|RARLab\.|VideoLAN\.|Notepad\+\+\.|Python\.|Git\.Git$|OpenJS\.|Obsidian\.|Discord\.)'
$skipName = 'Runtime|Redistributable|Driver|Updater|SDK|Services|Event Manager|Helper|Bootstrapper|Language Pack|Tools for|Visual C\+\+'
$script:scanAll = $null
$scanTimer = New-Object Windows.Threading.DispatcherTimer; $scanTimer.Interval = [TimeSpan]::FromMilliseconds(300)
function Start-Scan([bool]$addRelevant) {
  if ($script:scanPs) { return }
  $script:scanAdd = $addRelevant
  if ($addRelevant) { $bScan.IsEnabled = $false; $bScan.Content = 'Procurando...'; $pcStatus.Text = 'Procurando os apps instalados no seu PC...' }
  $script:scanPs = [PowerShell]::Create().AddScript($scanScript); $script:scanH = $script:scanPs.BeginInvoke(); $scanTimer.Start()
}
function Finish-Scan {
  try { $script:scanAll = @($script:scanPs.EndInvoke($script:scanH)) } catch { $script:scanAll = @() }
  $script:scanPs.Dispose(); $script:scanPs = $null
  # Apps adicionados à mão ganham o id do winget quando a pasta bate
  foreach ($a in $script:pcApps) { if ($a.id -and -not $a.ico) { $m = $script:scanAll | Where-Object { $_.id -eq $a.id } | Select-Object -First 1; if ($m.ico) { $a.ico = $m.ico } } }
  foreach ($a in $script:pcApps) { if (-not $a.id -and $a.pasta) { $m = $script:scanAll | Where-Object { $_.pasta -and $_.pasta -eq $a.pasta } | Select-Object -First 1; if ($m) { $a.id = $m.id } } }
  if ($script:scanAdd) {
    $rel = @($script:scanAll | Where-Object { $_.id -notmatch $skipId -and $_.n -notmatch $skipName } | Sort-Object { $_.n } -Unique | Select-Object -First 40)
    $added = 0; foreach ($r in $rel) { if (Add-PcApp $r) { $added++ } }
    $bScan.IsEnabled = $true; $bScan.Content = 'Procurar apps relevantes'
    $pcStatus.Text = $(if ($added) { "$added $(if ($added -eq 1) { 'app encontrado' } else { 'apps encontrados' }). Ligue os que quiser levar para o Sandbox." } elseif ($script:scanAll.Count) { 'Nenhum app novo encontrado.' } else { 'Não consegui listar os apps (o winget não respondeu). Use "Adicionar app...".' })
    if ($added) { Show-Toast "$added apps encontrados" }
  }
  Save-PcApps; Render-PcApps; Update-Ui
}
$scanTimer.Add_Tick({ if ($script:scanH.IsCompleted) { $scanTimer.Stop(); Finish-Scan } })
$bScan.Add_Click({ Start-Scan $true })
function Add-PcFile($f) {
  if (-not (Test-Path $f)) { Show-Toast "Arquivo não encontrado" ([char]0xE783) '#C42B1C'; return }
  $vi = [Diagnostics.FileVersionInfo]::GetVersionInfo($f)
  $nm = @($vi.ProductName, $vi.FileDescription, [IO.Path]::GetFileNameWithoutExtension($f)) | Where-Object { $_ -and $_.Trim() } | Select-Object -First 1
  $nm = ($nm.Trim() -replace '\s+(Setup|Installer|Instalador)$', '')
  if ($f -match '\.msi$' -or (Split-Path $f -Leaf) -match 'setup|install|instal') { $a = @{ n = $nm; arquivo = $f } }
  else { $a = @{ n = $nm; pasta = (Split-Path $f); exe = (Split-Path $f -Leaf) } }
  if (-not (Add-PcApp $a)) { Show-Toast "$nm já está na lista" ([char]0xE946) $T.Sub; return }
  Save-PcApps; Render-PcApps; $pcSw[$nm].IsChecked = $true; Update-Ui; Show-Toast "$nm adicionado"
  if ($a.pasta) { Start-Scan $false }
}
$bAddPc.Add_Click({
  $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Title = 'Escolha o programa (.exe) ou o instalador (.exe, .msi)'; $d.Filter = 'Programas e instaladores|*.exe;*.msi'
  if ($d.ShowDialog()) { Add-PcFile $d.FileName }
})

# Filtro da busca
function Apply-Find {
  $q = $tbFind.Text.Trim(); $fPh.Visibility = $(if ($q) { 'Collapsed' } else { 'Visible' })
  $hits = 0; $pcHits = 0
  foreach ($k in @($rowOf.Keys)) {
    $show = (-not $q) -or (($k -replace '^pc:', '') -like "*$q*")
    $rowOf[$k].Visibility = $(if ($show) { 'Visible' } else { 'Collapsed' })
    if ($show) { $hits++; if ($k -like 'pc:*' -and $rowOf[$k].Parent -eq $pcList) { $pcHits++ } }
  }
  foreach ($ch in $appPanel.Children) { if ($ch.Height -eq 1) { $ch.Visibility = $(if ($q) { 'Collapsed' } else { 'Visible' }) } }
  # Filtro Ligados e cabeçalhos de categoria sem nada visível
  if ($script:pcFilter -eq 1) { foreach ($k in @($pcSw.Keys)) { if (-not $pcSw[$k].IsChecked -and $rowOf["pc:$k"].Parent -eq $pcList) { $rowOf["pc:$k"].Visibility = 'Collapsed' } } }
  foreach ($h in $script:pcHdrs.Values) { $h.H.Visibility = $(if (@($h.Names | Where-Object { $rowOf["pc:$_"].Visibility -eq 'Visible' }).Count) { 'Visible' } else { 'Collapsed' }) }
  $buscaRow.Visibility = $(if ($q) { 'Collapsed' } else { 'Visible' })
  if ($q -and $pcHits -and -not $script:pcOpen) { Set-PcOpen $true }
  $findEmpty.Visibility = 'Collapsed'; $suggBox.Visibility = $(if ($q -or -not $suggBox.Children.Count) { 'Collapsed' } else { 'Visible' })
}
$tbFind.Add_TextChanged({ Apply-Find; $wgDebounce.Stop(); if ($tbFind.Text.Trim().Length -ge 2) { $wgDebounce.Start() } else { $wgPop.IsOpen = $false } })
$wgCard = New-Object Windows.Controls.Border; $wgCard.CornerRadius = 8; $wgCard.BorderThickness = 1; $wgCard.BorderBrush = Br $T.Line; $wgCard.Background = Br $T.Sheet; $wgCard.Padding = '4,6'
$wgCard.SetValue([Windows.Documents.TextElement]::FontFamilyProperty, $w.FontFamily); $wgCard.SetValue([Windows.Documents.TextElement]::ForegroundProperty, (Br $T.Fg)); $wgCard.SetValue([Windows.Documents.TextElement]::FontSizeProperty, [double]13)
$wgSv = New-Object Windows.Controls.ScrollViewer; $wgSv.MaxHeight = 330; $wgSv.VerticalScrollBarVisibility = 'Auto'
$wgPanel = New-Object Windows.Controls.StackPanel; $wgSv.Content = $wgPanel; $wgCard.Child = $wgSv
$wgPop = New-Object Windows.Controls.Primitives.Popup; $wgPop.PlacementTarget = $tbFind; $wgPop.Placement = 'Bottom'; $wgPop.VerticalOffset = 4; $wgPop.StaysOpen = $false; $wgPop.AllowsTransparency = $true; $wgPop.Child = $wgCard

# Busca no catálogo do winget (qualquer app, mesmo que não esteja no seu PC): resultados viram apps do seu PC baixados lá dentro
$wgScript = { param($q)
  [Console]::OutputEncoding = [Text.Encoding]::UTF8
  $lines = @(winget search $q --source winget --accept-source-agreements --disable-interactivity 2>$null)
  $di = -1; for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^-{10,}') { $di = $i; break } }
  if ($di -lt 1) { return }
  $h = ($lines[$di - 1] -split "`r")[-1]; $h = $h.Substring([math]::Max(0, $h.IndexOf('N'))); $off = $lines[$di - 1].Length - $h.Length
  $cols = @([regex]::Matches($h, '\S+') | ForEach-Object { $_.Index })
  for ($i = $di + 1; $i -lt $lines.Count -and $i -le $di + 20; $i++) {
    $l = $lines[$i]; if ($l.Length -le $cols[2]) { continue }
    $nm = $l.Substring(0, $cols[1]).Trim(); $id = $l.Substring($cols[1], $cols[2] - $cols[1]).Trim()
    if ($id -and $id -notmatch '\s') { @{ n = ($nm -replace '\s*…$', ''); id = $id } }
  }
}
$wgDebounce = New-Object Windows.Threading.DispatcherTimer; $wgDebounce.Interval = [TimeSpan]::FromMilliseconds(700)
$wgPoll = New-Object Windows.Threading.DispatcherTimer; $wgPoll.Interval = [TimeSpan]::FromMilliseconds(250)
function Open-WgPop { $wgCard.Width = [math]::Max(260, $tbFind.ActualWidth); $wgPop.IsOpen = $true; if ($script:trOn) { Tr-Tree $wgCard } }
function Show-WgMsg($text) { $wgPanel.Children.Clear(); $t = New-Object Windows.Controls.TextBlock; $t.Style = $subStyle; $t.Margin = '10,6'; $t.TextWrapping = 'Wrap'; $t.Text = $text; [void]$wgPanel.Children.Add($t); Open-WgPop }
$wgDebounce.Add_Tick({
  $wgDebounce.Stop(); $q = $tbFind.Text.Trim(); if ($q.Length -lt 2) { return }
  if ($script:wgPs) { try { $script:wgPs.Stop(); $script:wgPs.Dispose() } catch {} }
  $script:wgQ = $q; $script:wgAll = $false; Show-WgMsg "Procurando `"$q`" no winget..."
  $script:wgPs = [PowerShell]::Create().AddScript($wgScript).AddArgument($q); $script:wgH = $script:wgPs.BeginInvoke(); $wgPoll.Start()
})
$wgPoll.Add_Tick({
  if (-not $script:wgH.IsCompleted) { return }; $wgPoll.Stop()
  try { $res = @($script:wgPs.EndInvoke($script:wgH)) } catch { $res = @() }; $script:wgPs.Dispose(); $script:wgPs = $null
  if ($script:wgQ -ne $tbFind.Text.Trim()) { return }
  $script:wgRes = @($res | Where-Object { $_ -and $_.id }); Render-WgResults
})
# Agrupa as versões do mesmo app (Opera.Opera, Opera.Opera.Beta...) e separa o que não parece ser o app procurado
function Get-WgGroups($list) {
  $grp = [ordered]@{}
  foreach ($r in $list) { $p = $r.id.Split('.'); $k = $(if ($p.Count -ge 2) { $p[0] + '.' + $p[1] } else { $r.id }); if (-not $grp.Contains($k)) { $grp[$k] = New-Object Collections.ArrayList }; [void]$grp[$k].Add($r) }
  foreach ($k in $grp.Keys) {
    $vs = @($grp[$k] | Sort-Object { $_.id.Length })
    $base = $vs[0]; $disp = ($base.n -replace '\s+(Stable|Estável|Beta|Dev|Developer|Nightly|Canary|Preview|Insider)$', '')
    $vars = foreach ($v in $vs) {
      $lab = $(if ($v.id -eq $k) { 'Estável' } else { ($v.id.Substring([math]::Min($v.id.Length, $k.Length + 1)) -replace '\.', ' ') }); if (-not $lab) { $lab = 'Estável' }
      @{ id = $v.id; lab = $lab; n = $(if ($lab -eq 'Estável') { $disp } else { "$disp $lab" }) }
    }
    @{ key = $k; disp = $disp; base = $base.id; vars = @($vars) }
  }
}
function Render-WgResults {
  $q = $script:wgQ.ToLower(); $res = $script:wgRes
  if (-not $res.Count) { Show-WgMsg "Nada encontrado no winget para `"$($script:wgQ)`"."; return }
  $groups = @(Get-WgGroups $res)
  $good = @(); $rest = @()
  foreach ($g in $groups) { $p = $g.key.ToLower().Split('.'); $fw = ($g.disp.ToLower() -split '\s+')[0]; if ($fw -eq $q -or $g.disp.ToLower() -eq $q -or $p[0] -eq $q -or ($p.Count -gt 1 -and $p[1] -eq $q) -or ($q.Contains(' ') -and $g.disp.ToLower().StartsWith($q))) { $good += $g } else { $rest += $g } }
  if (-not $good.Count) { $good = $groups; $rest = @() }
  $show = $(if ($script:wgAll) { @($good) + @($rest) } else { $good })
  $wgPanel.Children.Clear()
  $hd = New-Object Windows.Controls.TextBlock; $hd.Style = $subStyle; $hd.FontSize = 12; $hd.Margin = '10,2,10,4'; $hd.Text = 'No winget (baixado lá dentro)'; [void]$wgPanel.Children.Add($hd)
  foreach ($g in @($show | Select-Object -First 8)) {
    $row = New-Object Windows.Controls.Border; $row.CornerRadius = 5; $row.Padding = '8,5'; $row.Background = Br '#00000000'
    $row.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $row.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 200 })
    $dp = New-Object Windows.Controls.DockPanel
    $chips = New-Object Windows.Controls.StackPanel; $chips.Orientation = 'Horizontal'; $chips.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($chips, 'Right')
    foreach ($v in $g.vars) {
      $have = [bool]($script:pcApps | Where-Object { $_.id -eq $v.id })
      $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 10; $ch.Padding = '9,2'; $ch.Margin = '4,0,0,0'; $ch.Tag = $v
      $ct = New-Object Windows.Controls.TextBlock; $ct.FontSize = 12
      if ($have) { $ct.Text = [string][char]0x2713 + ' ' + $v.lab; $ct.Foreground = Br $T.Sub; $ch.Background = Br '#00000000'; $ch.ToolTip = 'Na lista' }
      else {
        $ct.Text = $(if ($g.vars.Count -eq 1) { '+ Adicionar' } else { '+ ' + $v.lab }); $ct.Foreground = Br $T.Acc; $ch.Background = Br $T.Seg; $ch.Cursor = 'Hand'; $ch.ToolTip = $v.id
        $ch.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $ch.Add_MouseLeave({ param($x) CAnim $x.Background $T.Seg 200 })
        $ch.Add_MouseLeftButtonUp({ param($x) $v = $x.Tag; Add-Extra @{ n = $v.n; id = $v.id; dom = $null }; Render-WgResults })
      }
      $ch.Child = $ct; [void]$chips.Children.Add($ch)
    }
    [void]$dp.Children.Add($chips)
    $left = New-Object Windows.Controls.StackPanel; $left.Orientation = 'Horizontal'; $left.VerticalAlignment = 'Center'
    [void]$left.Children.Add((New-WebIcon $g.base $null $g.base))
    $nm = New-Object Windows.Controls.TextBlock; $nm.Text = $g.disp; $nm.Margin = '10,0,0,0'; $nm.VerticalAlignment = 'Center'; $nm.TextTrimming = 'CharacterEllipsis'; $nm.ToolTip = $g.key; [void]$left.Children.Add($nm)
    [void]$dp.Children.Add($left); $row.Child = $dp; [void]$wgPanel.Children.Add($row)
  }
  if ($rest.Count -and -not $script:wgAll) {
    $more = New-Object Windows.Controls.TextBlock; $more.Text = "Mostrar outros $($rest.Count) resultados"; $more.FontSize = 12; $more.Foreground = Br $T.Acc; $more.Margin = '10,6,10,2'; $more.Cursor = 'Hand'
    $more.Add_MouseLeftButtonUp({ $script:wgAll = $true; Render-WgResults }); [void]$wgPanel.Children.Add($more)
  }
  Open-WgPop
}
$tbFind.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { if ($wgPop.IsOpen) { $wgPop.IsOpen = $false } else { $tbFind.Text = '' } } })

# Limpeza
$sLim = Add-Section 'Limpeza da Microsoft'
$sEdge = New-Sw; [void](Add-Row $sLim 'Esconder o Edge' 'Tira da barra e da Área de Trabalho' $sEdge)
$sBar = New-Sw;  [void](Add-Row $sLim 'Barra de tarefas limpa' 'Sem Pesquisa, Visão de Tarefas, Widgets e Chat' $sBar)
$sTips = New-Sw; [void](Add-Row $sLim 'Sem dicas e sugestões' 'Sem anúncios no Iniciar e notificações de boas-vindas' $sTips)
$sDef = New-Sw;  [void](Add-Row $sLim 'Desligar o Defender' 'Mais leve, mas arquivos suspeitos não são barrados lá dentro' $sDef)

# Aviso
# $undo: scriptblock opcional; mostra "Desfazer" e deixa o aviso mais tempo na tela
function Show-Toast($text, $glyph = [char]0xE73E, $color = '#0F7B0F', $undo = $null) {
  if ($script:miniOn -and -not $undo) { return }  # no modo compacto o próprio estado já informa
  $c.ToastTxt.Text = $text; $c.ToastIco.Text = $glyph; $c.ToastIco.Foreground = Br $color
  $script:toastUndo = $undo
  $c.ToastAct.Visibility = $(if ($undo) { 'Visible' } else { 'Collapsed' }); $c.Toast.IsHitTestVisible = [bool]$undo
  $hold = $(if ($undo) { 6000 } else { 2400 })
  $k = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
  foreach ($f in @(@(0, 0), @(200, 1), @($hold, 1), @(($hold + 300), 0))) { [void]$k.KeyFrames.Add((New-Object Windows.Media.Animation.EasingDoubleKeyFrame($f[1], [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($f[0]))))) }
  $k.Add_Completed({ $c.Toast.IsHitTestVisible = $false; $script:toastUndo = $null })
  $c.Toast.BeginAnimation($OP, $k)
  Anim $c.ToastY ([Windows.Media.TranslateTransform]::YProperty) 0 260 10
}
$c.ToastAct.Add_Click({ $u = $script:toastUndo; $script:toastUndo = $null; $c.Toast.BeginAnimation($OP, $null); Anim $c.Toast $OP 0 200; $c.Toast.IsHitTestVisible = $false; if ($u) { & $u } })

# Caixa central (Windows 11): título, conteúdo, botão principal e Cancelar
function Show-Dlg($title, $content, $okText, [scriptblock]$onOk, $danger = $false, $noCancel = $false) {
  $c.DlgCancel.Visibility = $(if ($noCancel) { 'Collapsed' } else { 'Visible' })
  $c.DlgTitle.Text = $title; $c.DlgTitle.TextWrapping = 'Wrap'; $c.DlgContent.Content = $content; $c.DlgOk.Content = $okText; $script:dlgOk = $onOk
  $bg = $(if ($danger) { '#C42B1C' } else { $T.Acc }); $c.DlgOk.Background = Br $bg; $c.DlgOk.BorderBrush = Br $bg; $c.DlgOk.Foreground = Br $(if ($danger) { '#FFFFFF' } else { $T.AccFg })
  $c.Dlg.Visibility = 'Visible'; $script:dlgOpen = $true
  if ($script:miniOn) { $c.DlgCard.Measure([Windows.Size]::new(380, [double]::PositiveInfinity)); $need = [math]::Ceiling($c.DlgCard.DesiredSize.Height + 40 + 8); if ($need -gt $w.ActualHeight) { Resize-Win 380 $need } }
  Anim $c.DlgDim $OP 1 180; Anim $c.DlgCard $OP 1 200 0
  Anim $c.DlgScale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 260 1.04; Anim $c.DlgScale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 260 1.04
}
function Close-Dlg {
  if (-not $script:dlgOpen) { return }; $script:dlgOpen = $false
  if ($script:miniOn) { Fit-Mini }
  Anim $c.DlgDim $OP 0 160; Anim $c.DlgCard $OP 0 140
  Anim $c.DlgScale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1.04 160; Anim $c.DlgScale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1.04 160
  $script:dlgHide = New-Object Windows.Threading.DispatcherTimer; $script:dlgHide.Interval = [TimeSpan]::FromMilliseconds(170)
  $script:dlgHide.Add_Tick({ $script:dlgHide.Stop(); if (-not $script:dlgOpen) { $c.Dlg.Visibility = 'Collapsed'; $c.DlgContent.Content = $null } }); $script:dlgHide.Start()
}
$c.DlgOk.Add_Click({ if ($script:dlgOk) { & $script:dlgOk } })
$c.DlgCancel.Add_Click({ Close-Dlg })
$c.DlgDim.Add_MouseLeftButtonUp({ Close-Dlg })

# Folha de opções que sobe do rodapé. Itens: @{ g = glifo; t = texto; d = descrição; k = atalho; a = { param($v) ... }; v = valor passado para a; off = $true; danger = $true }
function Show-Sheet($title, $items) {
  $c.SheetTitle.Text = $title; $c.SheetItems.Children.Clear()
  $c.SheetItems.Columns = $(if (@($items).Count -gt 3) { 2 } else { 1 })
  foreach ($it in $items) {
    $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 6; $bd.Padding = '10,9'; $bd.Margin = '2'; $bd.Background = Br '#00000000'; $bd.Cursor = 'Hand'
    $dp = New-Object Windows.Controls.DockPanel
    if ($it.img) { $gl = $it.img; $gl.VerticalAlignment = 'Center'; $gl.Margin = '0,0,4,0' }
    else { $gl = New-Object Windows.Controls.TextBlock; $gl.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $gl.Text = $it.g; $gl.FontSize = 16; $gl.Width = 22; $gl.VerticalAlignment = 'Center'; $gl.Foreground = Br $(if ($it.danger) { '#C42B1C' } else { $T.Acc }) }
    [Windows.Controls.DockPanel]::SetDock($gl, 'Left'); [void]$dp.Children.Add($gl)
    if ($it.k) { $kb = New-Object Windows.Controls.Border; $kb.CornerRadius = 4; $kb.BorderThickness = 1; $kb.BorderBrush = Br $T.Line; $kb.Padding = '5,0'; $kb.VerticalAlignment = 'Center'
      $kt = New-Object Windows.Controls.TextBlock; $kt.Text = $it.k; $kt.FontSize = 11; $kt.Foreground = Br $T.Sub; $kb.Child = $kt; [Windows.Controls.DockPanel]::SetDock($kb, 'Right'); [void]$dp.Children.Add($kb) }
    $tsp = New-Object Windows.Controls.StackPanel; $tsp.Margin = '8,0,6,0'; $tsp.VerticalAlignment = 'Center'
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $it.t; $t1.FontSize = 13; $t1.TextTrimming = 'CharacterEllipsis'; if ($it.danger) { $t1.Foreground = Br '#C42B1C' }; [void]$tsp.Children.Add($t1)
    if ($it.d) { $t2 = New-Object Windows.Controls.TextBlock; $t2.Style = $subStyle; $t2.FontSize = 11; $t2.Text = $it.d; $t2.TextTrimming = 'CharacterEllipsis'; $t2.TextWrapping = 'NoWrap'; [void]$tsp.Children.Add($t2) }
    [void]$dp.Children.Add($tsp); $bd.Child = $dp
    if ($it.off) { $bd.Opacity = 0.4; $bd.Cursor = 'Arrow' }
    else {
      $bd.Tag = $it
      $bd.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $bd.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 200 })
      $bd.Add_MouseLeftButtonUp({ param($x) $it = $x.Tag; Close-Sheet; & $it.a $it.v })
    }
    [void]$c.SheetItems.Children.Add($bd)
  }
  $c.Sheet.Visibility = 'Visible'; $script:sheetOpen = $true
  $c.SheetCard.UpdateLayout(); $h = [math]::Max(200, $c.SheetCard.ActualHeight + 20)
  Anim $c.SheetDim $OP 1 180; Anim $c.SheetY ([Windows.Media.TranslateTransform]::YProperty) 0 300 $h
}
function Close-Sheet {
  if (-not $script:sheetOpen) { return }; $script:sheetOpen = $false
  Anim $c.SheetDim $OP 0 160; Anim $c.SheetY ([Windows.Media.TranslateTransform]::YProperty) ([math]::Max(200, $c.SheetCard.ActualHeight + 20)) 200
  $script:sheetHide = New-Object Windows.Threading.DispatcherTimer; $script:sheetHide.Interval = [TimeSpan]::FromMilliseconds(210)
  $script:sheetHide.Add_Tick({ $script:sheetHide.Stop(); if (-not $script:sheetOpen) { $c.Sheet.Visibility = 'Collapsed' } }); $script:sheetHide.Start()
}
$c.SheetDim.Add_MouseLeftButtonUp({ Close-Sheet })

# Estado
function Get-State {
  [ordered]@{
    ram = [int]$sl.Value; net = [bool]$sNet.IsChecked; gpu = [bool]$sGpu.IsChecked; clip = [bool]$sClip.IsChecked
    share = [bool]$sShare.IsChecked; ro = [bool]$sRO.IsChecked
    wall = [int]$wallSeg.Index; wallFile = $script:wallFile; icones = [bool]$sIcons.IsChecked
    busca = @('Google', 'DuckDuckGo')[[math]::Max(0, $buscaSeg.Index)]
    apps = @($catalog | Where-Object { $appSw[$_.n].IsChecked } | ForEach-Object { $_.n })
    fixar = @(@($catalog | Where-Object { $pinCb[$_.n].IsChecked } | ForEach-Object { $_.n }) + @($pcPin.Keys | Where-Object { $pcPin[$_].IsChecked }))
    appsPc = @($pcSw.Keys | Where-Object { $pcSw[$_].IsChecked })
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
  foreach ($k in @($pcSw.Keys)) { $pcSw[$k].IsChecked = (@($s.appsPc) -contains $k); $pcPin[$k].IsChecked = (@($s.fixar) -contains $k) }
  $sEdge.IsChecked = [bool]$s.semEdge; $sBar.IsChecked = [bool]$s.barraLimpa; $sTips.IsChecked = [bool]$s.semDicas; $sDef.IsChecked = [bool]$s.semDefender
  $script:loading = $false
  Update-Ui
}

$builtin = [ordered]@{
  'Completo' = @{ ram = 16; net = $true; gpu = $true; clip = $true; share = $true; ro = $false; wall = 0; icones = $true; busca = 'Google'; apps = @('Firefox', 'WinRAR'); fixar = @('Firefox'); semEdge = $true; barraLimpa = $true; semDicas = $true; semDefender = $false }
  'Navegar'  = @{ ram = 8;  net = $true; gpu = $true; clip = $false; share = $false; ro = $false; wall = 0; icones = $false; busca = 'DuckDuckGo'; apps = @('Firefox'); fixar = @('Firefox'); semEdge = $true; barraLimpa = $true; semDicas = $true; semDefender = $false }
  'Isolado'  = @{ ram = 4;  net = $false; gpu = $false; clip = $false; share = $false; ro = $true; wall = 1; icones = $true; busca = 'Google'; apps = @(); fixar = @(); semEdge = $false; barraLimpa = $true; semDicas = $true; semDefender = $false }
}
function Read-Json($f) { try { if (Test-Path $f) { Get-Content $f -Raw -Encoding utf8 | ConvertFrom-Json } } catch { $null } }
function Get-UserPresets { $j = Read-Json $presetsF; $h = [ordered]@{}; if ($j) { $j.PSObject.Properties | ForEach-Object { $h[$_.Name] = $_.Value } }; $h }
$script:presetNames = @()
$presetGlyph = @{ 'Completo' = [char]0xE7F4; 'Navegar' = [char]0xE774; 'Isolado' = [char]0xE72E }
function Fill-Presets {
  $rowBuilt.Children.Clear(); $userStrip.Children.Clear(); $script:presetCards.Clear(); $script:presetSel = -1
  $u = Get-UserPresets
  $script:presetNames = @($builtin.Keys) + @($u.Keys)
  foreach ($n in $script:presetNames) {
    $p = if ($builtin.Contains($n)) { $builtin[$n] } else { $u[$n] }
    $g = if ($presetGlyph[$n]) { [string]$presetGlyph[$n] } else { Get-PresetIcon $p }
    $clk = { param($x) $i = $script:presetCards.IndexOf($x); Select-Preset $i; Apply-Preset $i }
    if ($builtin.Contains($n)) {
      $cd = New-Tile $g $n (Get-PresetSummary $p) $clk
      if ($n -eq @($builtin.Keys)[-1]) { $cd.Margin = '0' }
      [void]$script:presetCards.Add($cd); [void]$rowBuilt.Children.Add($cd); continue
    }
    # Suas: mesmo bloco das prontas, mas com contorno e sem fundo
    $cd = New-Tile $g $n (Get-PresetSummary $p) $clk
        $cd.Tag.Rest = '#00000000'; $cd.Tag.RestBorder = $T.Line; $cd.Background = Br '#00000000'; $cd.BorderBrush = Br $T.Line
    $cd.Tag.Text.Margin = '0,0,14,0'
    # Ícone clicável troca o ícone; "…" no canto aparece só ao passar o mouse (não ocupa espaço)
    $gl = $cd.Tag.GlyphEl; $gl.Background = Br '#00000000'; $gl.Cursor = 'Hand'; $gl.ToolTip = 'Trocar ícone'; $gl.Tag = $n
    $gl.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true; Open-Save $x.Tag $true })
    $inner = $cd.Child; $cd.Child = $null; $gr = New-Object Windows.Controls.Grid; [void]$gr.Children.Add($inner)
    $dots = New-Object Windows.Controls.Border; $dots.Width = 22; $dots.Height = 22; $dots.CornerRadius = 4; $dots.Background = Br '#00000000'
    $dots.HorizontalAlignment = 'Right'; $dots.VerticalAlignment = 'Top'; $dots.Margin = '0,-5,-7,0'; $dots.Cursor = 'Hand'; $dots.ToolTip = 'Opções (ou botão direito)'; $dots.Opacity = 0; $dots.Tag = $n
    $dt = New-Object Windows.Controls.TextBlock; $dt.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $dt.Text = [char]0xE712; $dt.FontSize = 11; $dt.HorizontalAlignment = 'Center'; $dt.VerticalAlignment = 'Center'; $dots.Child = $dt
    $dots.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $dots.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 200 })
    $dots.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true; Show-PresetMenu $x $x.Tag })
    [void]$gr.Children.Add($dots); $cd.Child = $gr; $cd.Tag.Dots = $dt; $cd.Tag.DotsBox = $dots
    $cd.Add_MouseEnter({ param($x) Anim $x.Tag.DotsBox $OP 1 140 }); $cd.Add_MouseLeave({ param($x) Anim $x.Tag.DotsBox $OP 0 200 })
    $cd.Add_MouseRightButtonUp({ param($x, $e) $e.Handled = $true; Show-PresetMenu $x $x.Tag.Name })
    $cd.Tag.Name = $n
    [void]$script:presetCards.Add($cd); [void]$userStrip.Children.Add($cd)
  }
  # Salvar: bloco "+" do mesmo tamanho, sempre na última casa
  $sc = New-Object Windows.Controls.Border; $sc.MinHeight = 52; $sc.CornerRadius = 8; $sc.Cursor = 'Hand'
  $sc.Background = Br '#00000000'; $sc.BorderThickness = 1; $sc.BorderBrush = Br $T.Line; $sc.ToolTip = 'Salvar a escolha atual como predefinição'
  $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Center'; $sp.VerticalAlignment = 'Center'
  $pl = New-Object Windows.Controls.TextBlock; $pl.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $pl.Text = [char]0xE710; $pl.FontSize = 14; $pl.Foreground = Br $T.Acc; $pl.VerticalAlignment = 'Center'; $pl.Margin = '0,0,8,0'
  $pt = New-Object Windows.Controls.TextBlock; $pt.Text = $(if ($u.Count) { 'Salvar atual' } else { 'Salvar a sua' }); $pt.Foreground = Br $T.Acc; $pt.VerticalAlignment = 'Center'
  [void]$sp.Children.Add($pl); [void]$sp.Children.Add($pt); $sc.Child = $sp
  $sc.Tag = @{ Sel = $true }
  $sc.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 160 }); $sc.Add_MouseLeave({ param($x) CAnim $x.Background '#00000000' 260 })
  $sc.Add_MouseLeftButtonUp({ Open-Save $null })
  $script:saveCard = $sc; [void]$userStrip.Children.Add($sc)
  if (-not $u.Count) {
    $hint = New-Object Windows.Controls.TextBlock; $hint.Text = 'Ajuste as opções e salve para criar a sua.'; $hint.Style = $subStyle; $hint.VerticalAlignment = 'Center'; $hint.TextWrapping = 'Wrap'; $hint.Margin = '6,0,0,0'
    [void]$userStrip.Children.Add($hint); [Windows.Controls.Grid]::SetColumnSpan($hint, 2)
  }
  # Espaço entre as casas: 6 à direita (menos na 3ª coluna) e 6 abaixo (menos na última linha)
  $kids = @($userStrip.Children); $last = [math]::Floor(($kids.Count - 1) / 3)
  for ($i = 0; $i -lt $kids.Count; $i++) { if ($kids[$i] -is [Windows.Controls.Border]) { $kids[$i].Margin = "0,0,$(if ($i % 3 -lt 2) { 6 } else { 0 }),$(if ([math]::Floor($i / 3) -lt $last) { 6 } else { 0 })" } }
}
function Set-PresetLabel([int]$i) {
  $script:presetIdx = $i
  $isUser = $i -ge $builtin.Count
  if ($i -ge 0) { $script:basedOn = $script:presetNames[$i] }
  if ($i -lt 0) { $pKind.Text = $(if ($script:basedOn) { "a partir de $($script:basedOn)" } else { '' }); $pName.Text = 'Personalizado'; $pBar.Children.Remove($pKind); $pBar.Children.Insert(1, $pKind) }
  else { $pKind.Text = $(if ($isUser) { 'Sua' } else { 'Pronta' }); $pName.Text = $script:presetNames[$i]; $pBar.Children.Remove($pKind); $pBar.Children.Insert(0, $pKind) }
  Update-Label
}
function Get-StateChips($s) {
  $a = @("$($s.ram) GB", $(if ($s.net) { 'internet' } else { 'offline' }))
  $a += $(if ($s.share) { if ($s.ro) { 'pasta só leitura' } else { 'pasta' } } else { 'sem pasta' })
  if ($s.clip) { $a += 'copiar e colar' }
  $n = @($s.apps).Count + @($s.appsPc).Count; if ($n) { $a += "$n $(if ($n -eq 1) { 'app' } else { 'apps' })" }
  $a
}
function Update-Label {
  if (-not $pChips) { return }
  $s = Get-State
  Set-Chips $pChips (Get-StateChips $s)
  # Rodapé: nome + ícones (RAM, internet, pasta, copiar e colar, apps)
  $c.FootName.Text = $pName.Text
  $fi = $c.FootIcons; $fi.Children.Clear()
  $n = @($s.apps).Count + @($s.appsPc).Count
  $items = @(, @([char]0xE950, "$($s.ram) GB", "$($s.ram) GB de RAM"))
  $items += , $(if ($s.net) { @([char]0xE701, '', 'Com internet') } else { @([char]0xEB5E, '', 'Sem internet') })
  if ($s.share) { $items += , @([char]0xE8B7, $(if ($s.ro) { 'leitura' } else { '' }), $(if ($s.ro) { 'Pasta compartilhada, só leitura' } else { 'Pasta compartilhada' })) }
  if ($s.clip) { $items += , @([char]0xE77F, '', 'Copiar e colar com o PC') }
  if ($n) { $items += , @([char]0xE74C, "$n", ((@($s.apps) + @($s.appsPc)) -join ', ')) }
  foreach ($it in $items) {
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.Margin = '0,0,12,0'; $sp.ToolTip = $it[2]; $sp.Background = Br '#00000000'
    $g = New-Object Windows.Controls.TextBlock; $g.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $g.Text = $it[0]; $g.FontSize = 12; $g.Foreground = Br $T.Sub; $g.VerticalAlignment = 'Center'
    [void]$sp.Children.Add($g)
    if ($it[1]) { $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $it[1]; $tx.FontSize = 12; $tx.Foreground = Br $T.Sub; $tx.Margin = '4,0,0,0'; $tx.VerticalAlignment = 'Center'; [void]$sp.Children.Add($tx) }
    [void]$fi.Children.Add($sp)
  }
}
function Show-PresetMenu($anchor, $n) {
  Show-Sheet $n @(
    @{ g = [char]0xE8AC; t = 'Renomear'; d = 'Mudar o nome'; k = 'F2'; v = $n; a = { param($v) Open-Save $v $false } }
    @{ g = [char]0xE790; t = 'Trocar ícone'; d = 'Escolher outro ícone'; v = $n; a = { param($v) Open-Save $v $true } }
    @{ g = [char]0xE74D; t = 'Excluir'; d = 'Dá para desfazer logo depois'; k = 'Del'; danger = $true; v = $n; a = { param($v) Remove-Preset $v } }
  )
}
# Exclui sem perguntar; o aviso oferece "Desfazer" (volta na mesma posição)
function Remove-Preset($n) {
  $u = Get-UserPresets; if (-not $u.Contains($n)) { return }
  $script:undoPreset = @{ n = $n; v = $u[$n]; i = @($u.Keys).IndexOf($n) }
  $u.Remove($n)
  $u | ConvertTo-Json -Depth 5 | Set-Content $presetsF -Encoding utf8
  Fill-Presets; Set-PresetLabel -1
  Show-Toast "Predefinição `"$n`" excluída" ([char]0xE74D) $T.Sub {
    $d = $script:undoPreset; if (-not $d) { return }
    $u = Get-UserPresets; $nu = [ordered]@{}; $k = 0
    foreach ($key in $u.Keys) { if ($k -eq $d.i) { $nu[$d.n] = $d.v }; $nu[$key] = $u[$key]; $k++ }
    if (-not $nu.Contains($d.n)) { $nu[$d.n] = $d.v }
    $nu | ConvertTo-Json -Depth 5 | Set-Content $presetsF -Encoding utf8
    Fill-Presets; $i = [array]::IndexOf($script:presetNames, $d.n); Select-Preset $i; Apply-Preset $i
    $script:undoPreset = $null; Show-Toast "Predefinição `"$($d.n)`" de volta"
  }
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
    $pinCb[$a.n].IsEnabled = [bool]$appSw[$a.n].IsChecked
  }
  foreach ($k in @($pcSw.Keys)) { $pcPin[$k].IsEnabled = [bool]$pcSw[$k].IsChecked }
  $pcOnly = @($script:pcApps | Where-Object { -not (Test-Extra $_) } | ForEach-Object { $_.n })
  $on = @($pcOnly | Where-Object { $pcSw[$_].IsChecked }).Count
  if ($pcOnly.Count) { $pcCount.Text = "$($pcOnly.Count) $(if ($pcOnly.Count -eq 1) { 'app' } else { 'apps' })" + $(if ($on) { " · $on $(if ($on -eq 1) { 'ligado' } else { 'ligados' })" } else { '' }) }
  # Cabeçalho da lista: quantos vão e o tempo estimado de preparo
  $secs = 30; $nOn = 0; $needWg = $false
  foreach ($a in $catalog) { if ($appSw[$a.n].IsChecked) { $nOn++; $secs += $estSecs[$a.n] } }
  foreach ($a in $script:pcApps) { if ($pcSw[$a.n].IsChecked) { $nOn++; if ($a.id) { $needWg = $true; $secs += 60 } elseif ($a.arquivo) { $secs += 60 } else { $secs += 5 } } }
  if ($needWg) { $secs += 60 }
  $tm = $(if ($secs -lt 90) { "$secs s" } else { "$([math]::Round($secs / 60)) min" })
  $nDl = @($catalog | Where-Object { $appSw[$_.n].IsChecked }).Count + @($script:pcApps | Where-Object { (Test-Extra $_) -and $pcSw[$_.n].IsChecked }).Count
  $listHdr.Text = $(if (-not $sNet.IsChecked) { $(if ($nDl) { "$nDl escolhidos · sem internet, não serão instalados" } else { 'Nenhum app ligado' }) } elseif ($nOn) { "$nOn para o Sandbox · preparo ~$tm" } else { 'Nenhum app ligado' })
  if ($script:netShown -ne $net) { Set-Shown $appNote (-not $net) (-not $script:ready); if ($script:ready) { Anim $appPanel $OP $(if ($net) { 1 } else { 0.5 }) 200 } else { $appPanel.Opacity = $(if ($net) { 1 } else { 0.5 }) }; $script:netShown = $net }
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
  if ($risk -le 1) { $lv = 'Isolamento alto'; $col = '#0F7B0F'; $ico = [char]0xEA18 }
  elseif ($risk -le 4) { $lv = 'Isolamento médio'; $col = '#9D5D00'; $ico = [char]0xE7BA }
  else { $lv = 'Isolamento baixo'; $col = '#C42B1C'; $ico = [char]0xE783 }
  if ($dark) { $col = @{ '#0F7B0F' = '#6CCB5F'; '#9D5D00' = '#FCE100'; '#C42B1C' = '#FF99A4' }[$col] }
  $shTxt.Text = $lv; $shIco.Text = $ico; $shield.ToolTip = 'Clique para ver o que muda o isolamento'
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
  $allApps = @($s.apps) + @($s.appsPc)
  if ($allApps.Count) { $parts += ($allApps -join ', ') }
  $c.Resumo.Text = 'Vai abrir com: ' + ($parts -join ' · ')
  if (-not $script:applying -and $script:presetSel -ge 0) { Select-Preset -1; Set-PresetLabel -1 }
  Update-Label
  if ($script:pcFilter -eq 1) { Apply-Find }
}

$all = @($sNet, $sGpu, $sClip, $sShare, $sRO, $sIcons, $sEdge, $sBar, $sTips, $sDef) + @($appSw.Values) + @($pinCb.Values)
foreach ($x in $all) { $x.Add_Click({ Update-Ui }) }
$sl.Add_ValueChanged({ Update-Ui })

# Salvar inline
function Close-Save { Close-Dlg; $saveErr.Visibility = 'Collapsed' }
# Open-Save $null = salvar a escolha atual; Open-Save "nome" = editar nome e ícone dessa predefinição
function Open-Save($edit, $iconFocus = $false) {
  $script:editName = $edit; $saveErr.Visibility = 'Collapsed'
  $tbEmo.Text = ''; if (-not $script:emoBuilt) { $script:emoBuilt = $true; $emoHold.Content = New-IcoGrid $emoList $true }
  if ($edit) { $p = (Get-UserPresets)[$edit]; $tbName.Text = $edit; $g = Get-PresetIcon $p }
  else { $tbName.Text = ''; $g = [string][char]0xE734 }
  Set-SaveGlyph $g; $script:icoTabI = $(if (Test-Glyph $g) { 0 } else { 1 }); Show-IcoTab $script:icoTabI
  $w.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Loaded, [Action]{ Select-Seg $icoTabs $script:icoTabI $false }) | Out-Null
  $ttl = $(if (-not $edit) { 'Salvar predefinição' } elseif ($iconFocus) { 'Trocar ícone' } else { 'Renomear predefinição' })
  Show-Dlg $ttl $editContent $(if ($edit) { 'Aplicar' } else { 'Salvar' }) { & $doSave }
  if (-not $iconFocus) { $w.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action]{ $tbName.Focus() | Out-Null; $tbName.SelectAll() }) | Out-Null }
}
$doSave = {
  $n = $tbName.Text.Trim()
  if (-not $n) { $saveErr.Text = 'Digite um nome.'; $saveErr.Visibility = 'Visible'; return }
  if ($builtin.Contains($n)) { $saveErr.Text = 'Esse nome já é de uma predefinição pronta.'; $saveErr.Visibility = 'Visible'; return }
  $u = Get-UserPresets
  if ($script:editName) {
    if ($n -ne $script:editName -and $u.Contains($n)) { $saveErr.Text = 'Já existe uma predefinição com esse nome.'; $saveErr.Visibility = 'Visible'; return }
    $old = $script:editName; $nu = [ordered]@{}
    foreach ($k in $u.Keys) { if ($k -eq $old) { $v = $u[$k]; if (Test-Glyph $script:saveGlyph) { $v | Add-Member -NotePropertyName icone -NotePropertyValue ([int][char]$script:saveGlyph) -Force; $v | Add-Member -NotePropertyName emoji -NotePropertyValue $null -Force } else { $v | Add-Member -NotePropertyName emoji -NotePropertyValue $script:saveGlyph -Force }; $nu[$n] = $v } else { $nu[$k] = $u[$k] } }
    $u = $nu; $msg = $(if ($n -ne $old) { "Renomeada para `"$n`"" } else { 'Ícone trocado' })
  } else { $st = Get-State; if (Test-Glyph $script:saveGlyph) { $st.icone = [int][char]$script:saveGlyph } else { $st.emoji = $script:saveGlyph }; $u[$n] = $st; $msg = "Predefinição `"$n`" salva" }
  $u | ConvertTo-Json -Depth 5 | Set-Content $presetsF -Encoding utf8
  Fill-Presets; $w.UpdateLayout()
  $i = [array]::IndexOf($script:presetNames, $n); Select-Preset $i; Set-PresetLabel $i
  Close-Save; Show-Toast $msg
}
$tbName.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { & $doSave; $e.Handled = $true } })
$tbName.Add_TextChanged({ $saveErr.Visibility = 'Collapsed' })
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
# Rolagem com inércia e aceleração: cada giro dá um empurrão; giros seguidos aceleram; o atrito freia aos poucos
$script:vel = 0.0; $script:animScroll = $false; $script:lastWheel = [DateTime]::MinValue; $script:accel = 1.0
$scrollClock = [Diagnostics.Stopwatch]::StartNew(); $script:lastFrame = 0.0
$c.SV.Add_PreviewMouseWheel({ param($s, $e)
  $now = [DateTime]::Now; $gap = ($now - $script:lastWheel).TotalMilliseconds; $script:lastWheel = $now
  # mesma direção e giro rápido: acelera até 2,5x; pausa ou troca de direção: volta ao normal
  if ($gap -lt 160 -and [math]::Sign($script:vel) -eq [math]::Sign(-$e.Delta)) { $script:accel = [math]::Min(2.5, $script:accel * 1.25) } else { $script:accel = 1.0; if ([math]::Sign($script:vel) -ne [math]::Sign(-$e.Delta)) { $script:vel = 0 } }
  $script:vel += -$e.Delta * 7.5 * $script:accel
  if (-not $script:animScroll) { $script:lastFrame = $scrollClock.Elapsed.TotalSeconds; $script:animScroll = $true; [Windows.Media.CompositionTarget]::add_Rendering($scrollTick) }
  $e.Handled = $true
})
# O quadro a quadro só fica ligado enquanto rola (ligado o tempo todo, o PowerShell roda 60 vezes por segundo à toa)
$scrollTick = [EventHandler]{
  if (-not $script:animScroll) { return }
  $t = $scrollClock.Elapsed.TotalSeconds; $dt = [math]::Min(0.05, $t - $script:lastFrame); $script:lastFrame = $t
  if ($dt -le 0) { return }
  $sv = $c.SV; $off = $sv.VerticalOffset + $script:vel * $dt
  if ($off -le 0 -or $off -ge $sv.ScrollableHeight) { $off = [math]::Max(0, [math]::Min($sv.ScrollableHeight, $off)); $script:vel = 0 }
  $sv.ScrollToVerticalOffset($off)
  $script:vel *= [math]::Exp(-9.5 * $dt)
  if ([math]::Abs($script:vel) -lt 12) { $script:vel = 0; $script:animScroll = $false; [Windows.Media.CompositionTarget]::remove_Rendering($scrollTick) }
}
$hideBar = New-Object Windows.Threading.DispatcherTimer; $hideBar.Interval = [TimeSpan]::FromMilliseconds(900)
$hideBar.Add_Tick({
  $hideBar.Stop()
  if ($script:bar -and -not $script:bar.IsMouseOver -and -not ($script:bar.Track -and $script:bar.Track.Thumb.IsDragging)) { Anim $script:bar $OP 0 450 } else { $hideBar.Start() }
})
function Show-Bar { if ($script:bar) { Anim $script:bar $OP 1 150; $hideBar.Stop(); $hideBar.Start() } }
$c.SV.Add_ScrollChanged({ param($s, $e) if ($e.VerticalChange -ne 0) { Show-Bar } })

# Sandbox aberto?
function Test-Open { [bool](Get-Process WindowsSandboxRemoteSession, WindowsSandboxClient -ErrorAction SilentlyContinue) }
function Close-SandboxAsk {
  $tx = New-Object Windows.Controls.TextBlock; $tx.Text = 'Tudo o que estiver dentro dele será perdido: arquivos, apps instalados e abas abertas.'; $tx.TextWrapping = 'Wrap'; $tx.Foreground = Br $T.Sub; $tx.FontSize = 13
  Show-Dlg 'Fechar o Sandbox?' $tx 'Fechar' {
    Close-Dlg
    Get-Process WindowsSandboxRemoteSession, WindowsSandboxClient, WindowsSandbox -ErrorAction SilentlyContinue | Stop-Process -Force
    Show-Toast 'Sandbox fechado' ([char]0xE711) $T.Sub
  } $true
}
# Botão Abrir/Fechar: troca de cor e texto com transição quando o Sandbox abre ou fecha
$goBrush = Br $T.Acc; $c.BGo.Background = $goBrush; $c.BGo.BorderBrush = $goBrush; $c.GlowBd.Background = $goBrush; $c.BMore.Background = $goBrush; $c.BMore.BorderBrush = $goBrush
function Set-GoState([bool]$open) {
  if ($script:goOpen -eq $open) { return }; $script:goOpen = $open
  CAnim $goBrush $(if ($open) { '#C42B1C' } else { $T.Acc }) 320
  $fg = Br $(if ($open) { '#FFFFFF' } else { $T.AccFg })
  $c.BGoTxt.Foreground = $fg; $c.BGoIco.Foreground = $fg; $c.BMore.Foreground = $fg
  $c.BGoTxt.Text = $(if ($open) { 'Fechar Sandbox' } else { 'Abrir Sandbox' }); $c.BGoIco.Text = $(if ($open) { [char]0xE71A } else { [char]0xE768 })
  Anim $c.BGo $OP 1 260 0.6
}
function Set-Prog($pct) { $tw = $c.ProgTrack.ActualWidth; if ($tw -gt 0) { Anim $c.ProgFill ([Windows.FrameworkElement]::WidthProperty) ($tw * $pct / 100) 500 } }
$timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromSeconds(1.2)

# Modo compacto: a janela encolhe e mostra só modo, andamento e Fechar
$winProps = @([Windows.Window]::WidthProperty, [Windows.Window]::HeightProperty, [Windows.Window]::LeftProperty, [Windows.Window]::TopProperty)
function Resize-Win($wd, $ht) {
  $cx = $w.Left + $w.ActualWidth / 2; $cy = $w.Top + $w.ActualHeight / 2
  $script:rszTo = @($wd, $ht, ($cx - $wd / 2), ($cy - $ht / 2))
  for ($k = 0; $k -lt 4; $k++) { $a = New-Object Windows.Media.Animation.DoubleAnimation; $a.To = $script:rszTo[$k]; $a.Duration = [TimeSpan]::FromMilliseconds(320); $a.EasingFunction = $ez; $w.BeginAnimation($winProps[$k], $a) }
  # Depois da animação, solta as propriedades para a janela poder ser redimensionada à mão
  $script:rszT = New-Object Windows.Threading.DispatcherTimer; $script:rszT.Interval = [TimeSpan]::FromMilliseconds(360)
  $script:rszT.Add_Tick({ $script:rszT.Stop(); for ($k = 0; $k -lt 4; $k++) { $w.BeginAnimation($winProps[$k], $null); $w.SetValue($winProps[$k], [double]$script:rszTo[$k]) } }); $script:rszT.Start()
}
function Enter-Mini($name, $glyph, [bool]$prepare) {
  $c.MiniName.Text = $name; Set-IconText $c.MiniIco ([string]$glyph); $script:miniPrepare = $prepare
  $c.MiniFill.Width = 0; $c.MiniTrack.Visibility = $(if ($prepare) { 'Visible' } else { 'Collapsed' })
  $c.MiniStep.Text = $(if ($prepare) { 'Iniciando o Sandbox...' } else { '' }); $c.MiniStep.Visibility = $(if ($prepare) { 'Visible' } else { 'Collapsed' })
  Set-MiniState 'Iniciando...' '#9D5D00'
  if ($script:miniOn) { return }; $script:miniOn = $true; Close-Sheet; Close-Dlg
  $script:normSize = @($w.ActualWidth, $w.ActualHeight)
  $w.MinWidth = 300; $w.MinHeight = 140
  Anim $c.SV $OP 0 150; Anim $c.Foot $OP 0 150
  $script:miniT = New-Object Windows.Threading.DispatcherTimer; $script:miniT.Interval = [TimeSpan]::FromMilliseconds(160)
  $script:miniT.Add_Tick({ $script:miniT.Stop(); $c.SV.Visibility = 'Collapsed'; $c.Foot.Visibility = 'Collapsed'; $c.Mini.Visibility = 'Visible'; Fit-Mini; Anim $c.Mini $OP 1 300 0 120 }); $script:miniT.Start()
}
function Exit-Mini {
  if (-not $script:miniOn) { return }; $script:miniOn = $false
  Anim $c.Mini $OP 0 150
  $script:miniT = New-Object Windows.Threading.DispatcherTimer; $script:miniT.Interval = [TimeSpan]::FromMilliseconds(160)
  $script:miniT.Add_Tick({
    $script:miniT.Stop(); $c.Mini.Visibility = 'Collapsed'; $c.SV.Visibility = 'Visible'; $c.Foot.Visibility = 'Visible'; $c.ProgBox.Visibility = 'Collapsed'
    Resize-Win $script:normSize[0] $script:normSize[1]; $w.MinWidth = 500; $w.MinHeight = 500
    Anim $c.SV $OP 1 300 0 150; Anim $c.Foot $OP 1 300 0 150
  }); $script:miniT.Start()
}
# Altura da janela compacta = altura do conteúdo (sem espaço sobrando)
function Fit-Mini {
  $c.Mini.InvalidateMeasure(); $c.Mini.UpdateLayout(); $c.Mini.Measure([Windows.Size]::new(380, [double]::PositiveInfinity))
  Resize-Win 380 ([math]::Ceiling($c.Mini.DesiredSize.Height + 40 + 6))
}
function Set-MiniState($text, $color) {
  $c.MiniState.Text = $text
  if ($dark) { $color = @{ '#0F7B0F' = '#6CCB5F'; '#9D5D00' = '#FCE100' }[$color] }
  $c.MiniDot.Fill = Br $color
}
function Get-Elapsed { $m = [int]((Get-Date) - $script:openedAt).TotalMinutes; if ($m -lt 1) { 'agora há pouco' } elseif ($m -eq 1) { 'há 1 min' } elseif ($m -lt 60) { "há $m min" } else { "há $([int]($m / 60)) h $($m % 60) min" } }
$c.MiniClose.Add_Click({ if (Test-Open) { Close-SandboxAsk } else { Exit-Mini } })

$timer.Add_Tick({
  $open = Test-Open
  Set-GoState $open
  # Sandbox aberto por fora (ou ao reabrir o launcher): entra no modo compacto
  if ($open -and -not $script:miniOn) { Enter-Mini $(if ($script:launchName) { $script:launchName } else { 'Sandbox aberto' }) $(if ($script:launchGlyph) { $script:launchGlyph } else { [char]0xE7F4 }) $false }
  if ($open -and -not $script:openedAt) { $script:openedAt = Get-Date }
  if ($script:miniOn) {
    if ($script:watching) {
      $f = Join-Path $statusD 'status.txt'
      $l = if (Test-Path $f) { (Get-Content $f -ErrorAction SilentlyContinue | Select-Object -First 1) -split '\|', 2 }
      if ($l -and $l.Count -eq 2 -and [int]$l[0] -ge 100) {
        $script:watching = $false; Set-MiniState "Pronto · aberto $(Get-Elapsed)" '#0F7B0F'; if ($c.MiniTrack.Visibility -ne 'Collapsed') { $c.MiniTrack.Visibility = 'Collapsed'; $c.MiniStep.Visibility = 'Collapsed'; Fit-Mini }; Show-Toast 'Sandbox pronto'
      } elseif ($l -and $l.Count -eq 2) {
        $pct = [int]$l[0]; $c.MiniStep.Text = $l[1]; Set-MiniState "Preparando · $pct%" '#9D5D00'
        $tw = $c.MiniTrack.ActualWidth; if ($tw -gt 0) { Anim $c.MiniFill ([Windows.FrameworkElement]::WidthProperty) ($tw * $pct / 100) 500 }
      } elseif ($open) { Set-MiniState 'Abrindo o Windows lá dentro...' '#9D5D00' }
    } elseif ($open) {
      Set-MiniState "Pronto · aberto $(Get-Elapsed)" '#0F7B0F'; if ($c.MiniTrack.Visibility -ne 'Collapsed') { $c.MiniTrack.Visibility = 'Collapsed'; $c.MiniStep.Visibility = 'Collapsed'; Fit-Mini }
    }
    # Fechou (ou nunca chegou a abrir depois de 25 s): volta à janela completa
    if (-not $open -and (-not $script:launched -or ((Get-Date) - $script:launched).TotalSeconds -gt 25)) { $script:openedAt = $null; $script:launched = $null; $script:watching = $false; Exit-Mini }
  }
  if ($script:watching) {
    $f = Join-Path $statusD 'status.txt'
    if (Test-Path $f) {
      $l = (Get-Content $f -ErrorAction SilentlyContinue | Select-Object -First 1) -split '\|', 2
      if ($l.Count -eq 2) { Set-Prog ([int]$l[0]); $c.ProgTxt.Text = $l[1] }
      if ($l[0] -eq '100') { $script:watching = $false; $c.ProgTxt.Text = 'Pronto. O Sandbox está preparado.'; Show-Toast 'Sandbox pronto' }
    }
    if (-not $open -and $script:launched -and ((Get-Date) - $script:launched).TotalSeconds -gt 20) { $script:watching = $false; $c.ProgBox.Visibility = 'Collapsed' }
  }
})

# Monta o .wsb. $prepare = $false abre o Sandbox puro (sem apps nem ajustes)
function Build-Wsb($s, [bool]$prepare, $run, $stDir) {
  $on = { param($b) if ($b) { 'Enable' } else { 'Disable' } }
  Remove-Item $run, $stDir -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force $run, $stDir | Out-Null
  Copy-Item "$cfgDir\preparar.ps1" $run
  $wantWall = $false; $maps = ''
  if ($s.wall -eq 0) { Copy-Item "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper" "$run\wallpaper.jpg" -ErrorAction SilentlyContinue; $wantWall = $true }
  elseif ($s.wall -eq 2 -and $s.wallFile -and (Test-Path $s.wallFile)) { Copy-Item $s.wallFile "$run\wallpaper.jpg"; $wantWall = $true }
  $pcSel = @($script:pcApps | Where-Object { @($s.appsPc) -contains $_.n })
  $pcOpts = @(); $k = 0
  # Sem internet: nada é baixado (apps da lista e os só do winget ficam de fora; os do PC usam a pasta)
  if (-not $s.net) { $pcSel = @($pcSel | Where-Object { -not (Test-Extra $_) }) }
  foreach ($a in $pcSel) {
    $k++; $o = @{ n = $a.n; id = $(if ($s.net) { $a.id }) }
    # Pastas dentro do AppData não podem ser compartilhadas: o app vem pelo winget; um instalador é copiado para a pasta de configuração
    if ($a.pasta -and (Test-Path $a.pasta) -and (Test-AppData $a.pasta)) { }
    elseif ($a.arquivo -and (Test-Path $a.arquivo) -and (Test-AppData $a.arquivo)) { New-Item -ItemType Directory -Force "$run\pc$k" | Out-Null; Copy-Item $a.arquivo "$run\pc$k\" -Force; $o.arquivo = "C:\Config\pc$k\$(Split-Path $a.arquivo -Leaf)" }
    elseif ($a.pasta -and (Test-Path $a.pasta)) { $o.pasta = "C:\PcApps\$k"; $o.exe = $a.exe; $maps += "<MappedFolder><HostFolder>$([Security.SecurityElement]::Escape($a.pasta))</HostFolder><SandboxFolder>C:\PcApps\$k</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder>" }
    elseif ($a.arquivo -and (Test-Path $a.arquivo)) { $o.arquivo = "C:\PcApps\$k\$(Split-Path $a.arquivo -Leaf)"; $maps += "<MappedFolder><HostFolder>$([Security.SecurityElement]::Escape((Split-Path $a.arquivo)))</HostFolder><SandboxFolder>C:\PcApps\$k</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder>" }
    $pcOpts += $o
  }
  $opts = @{ wallpaper = $wantWall; icones = $s.icones; busca = $s.busca; apps = @(if ($s.net) { $s.apps }); fixar = @($s.fixar); share = $s.share; appsPc = $pcOpts
             semEdge = $s.semEdge; barraLimpa = $s.barraLimpa; semDicas = $s.semDicas; semDefender = $s.semDefender }
  $opts | ConvertTo-Json -Depth 4 | Set-Content "$run\opcoes.json" -Encoding utf8
  $maps += "<MappedFolder><HostFolder>$([Security.SecurityElement]::Escape($run))</HostFolder><SandboxFolder>C:\Config</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder>"
  $maps += "<MappedFolder><HostFolder>$stDir</HostFolder><SandboxFolder>C:\Status</SandboxFolder><ReadOnly>false</ReadOnly></MappedFolder>"
  if ($s.share) {
    New-Item -ItemType Directory -Force $shareDir | Out-Null
    $maps += "<MappedFolder><HostFolder>$shareDir</HostFolder><SandboxFolder>C:\Users\WDAGUtilityAccount\Desktop\Compartilhado</SandboxFolder><ReadOnly>$($s.ro.ToString().ToLower())</ReadOnly></MappedFolder>"
  }
  $logon = $(if ($prepare) { '  <LogonCommand><Command>powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Config\preparar.ps1</Command></LogonCommand>' } else { '' })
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
$logon
</Configuration>
"@
  $wsb
}
# Antes de abrir, explica em linguagem simples quando o Sandbox não pode abrir: Windows Home, recurso desligado ou virtualização desligada
function Get-SandboxProblem($exe = "$env:WINDIR\System32\WindowsSandbox.exe", $ed = $null, $hv = $null) {
  if (Test-Path $exe) {
    if ($null -eq $hv) { $hv = [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).HypervisorPresent }
    if ($hv) { return $null } else { return 'virt' }
  }
  if (-not $ed) { $ed = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).EditionID }
  if ($ed -match 'Core') { 'home' } else { 'off' }
}
function Show-SandboxProblem($kind) {
  $sp = New-Object Windows.Controls.StackPanel; $sp.MaxWidth = 340
  $msg = @{
    home = @('Seu Windows não tem o Sandbox', 'O Windows Sandbox não existe na edição Home do Windows. Ele vem no Windows 11 Pro, Enterprise ou Education.', 'Nada foi alterado no seu PC. Para usar, é preciso trocar para o Windows 11 Pro em Configurações › Sistema › Ativação.')
    off  = @('Ativar o Windows Sandbox', 'O Windows Sandbox já vem no seu Windows, mas está desligado.', 'Ativar pede permissão de administrador. Depois é preciso reiniciar o PC.')
    virt = @('Falta um passo para o Sandbox abrir', 'O Windows Sandbox está ativado, mas a virtualização do PC está desligada ou o PC ainda não foi reiniciado.', 'Reinicie o PC. Se continuar assim, ligue a virtualização (Intel VT-x ou AMD-V) na BIOS. O Gerenciador de Tarefas, em Desempenho › CPU, mostra se ela está habilitada.')
  }[$kind]
  $t1 = New-Txt $msg[1] 13; $t1.Margin = '0,0,0,8'; [void]$sp.Children.Add($t1)
  [void]$sp.Children.Add((New-Txt $msg[2] 12 $T.Sub))
  if ($kind -eq 'off') {
    Show-Dlg (Tr $msg[0]) $sp (Tr 'Ativar') {
      Close-Dlg
      try {
        Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All -NoRestart' -ErrorAction Stop
        Show-Toast (Tr 'Ativando. Reinicie o PC quando terminar.') ([char]0xE777) $T.Sub
      } catch { Show-Toast (Tr 'Ativação cancelada') ([char]0xE711) $T.Sub }
    }
  } else { Show-Dlg (Tr $msg[0]) $sp (Tr 'Entendi') { Close-Dlg } $false $true }
}
function Start-Sandbox([bool]$prepare = $true) {
  if (Test-Open) { return }
  $pb = Get-SandboxProblem; if ($pb) { Show-SandboxProblem $pb; return }
  $s = Get-State
  $s | ConvertTo-Json -Depth 5 | Set-Content $lastF -Encoding utf8
  $wsb = Build-Wsb $s $prepare (Join-Path $bridgeD 'run') $statusD
  $p = Join-Path $bridgeD 'Sandbox.wsb'
  Set-Content $p $wsb -Encoding utf8
  Start-Process $p
  $script:launched = Get-Date; $script:watching = $prepare; $script:openedAt = $null
  $pn = Get-PresetName
  $script:launchName = $(if ($pn) { $pn } else { 'Personalizado' })
  $script:launchGlyph = $(if ($pn) { $script:presetCards[$script:presetSel].Tag.Glyph.Text } else { [char]0xE70F })
  # O progresso aparece só no modo compacto (a barra antiga do rodapé ficava presa depois de fechar)
  Enter-Mini $script:launchName $script:launchGlyph $prepare
}
$c.BGo.Add_Click({ if (Test-Open) { Close-SandboxAsk } else { Start-Sandbox $true } })

# Menu do botão Abrir
function Get-PresetName { if ($script:presetSel -ge 0) { $script:presetNames[$script:presetSel] } else { $null } }
$c.BMore.Add_Click({
  $pn = Get-PresetName; $open = Test-Open; $hasLog = Test-Path (Join-Path $statusD 'preparacao.log')
  $act = { param($v) Invoke-More $v }
  Show-Sheet 'Mais opções' @(
    @{ g = [char]0xE768; t = 'Abrir sem preparar'; d = $(if ($open) { 'Feche o Sandbox aberto antes' } else { 'Sandbox puro, sem apps nem ajustes' }); off = $open; v = 'puro'; a = $act }
    @{ g = [char]0xE74E; t = 'Salvar como .wsb'; d = 'Abrir depois sem o launcher'; v = 'wsb'; a = $act }
    @{ g = [char]0xE71B; t = 'Criar atalho'; d = $(if ($pn) { "Abre direto em `"$pn`"" } else { 'Escolha uma predefinição antes' }); off = (-not $pn); v = 'atalho'; a = $act }
    @{ g = [char]0xE9F9; t = 'Ver registro'; d = $(if ($hasLog) { 'O que a última preparação fez' } else { 'Ainda não há registro' }); off = (-not $hasLog); v = 'log'; a = $act }
  )
})
function Invoke-More($what) {
  switch ($what) {
    'puro' { Start-Sandbox $false }
    'wsb' {
      $d = New-Object Microsoft.Win32.SaveFileDialog; $d.Filter = 'Configuração do Windows Sandbox|*.wsb'
      $d.FileName = $(if (Get-PresetName) { Get-PresetName } else { 'Sandbox' }); $d.InitialDirectory = [Environment]::GetFolderPath('Desktop')
      if (-not $d.ShowDialog()) { return }
      $base = [IO.Path]::ChangeExtension($d.FileName, $null).TrimEnd('.') + ' (arquivos)'
      Set-Content $d.FileName (Build-Wsb (Get-State) $true "$base\config" "$base\status") -Encoding utf8
      Show-Toast "Salvo: $(Split-Path $d.FileName -Leaf)"
    }
    'atalho' {
      $pn = Get-PresetName; if (-not $pn) { return }
      $lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) "Sandbox - $($pn -replace '[\\/:*?""<>|]', '').lnk"
      $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk); $sc.TargetPath = "$env:WINDIR\System32\conhost.exe"
      $sc.Arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" -Abrir `"$pn`""
      $sc.IconLocation = "$iconF,0"; $sc.Description = "Abre o Sandbox com a predefinição $pn"; $sc.Save()
      Show-Toast "Atalho criado na Área de Trabalho"
    }
    'log' { Start-Process notepad.exe (Join-Path $statusD 'preparacao.log') }
  }
}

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
  foreach ($sg in $wallSeg, $buscaSeg, $pcFilterSeg) { Select-Seg $sg $sg.Index $false }
  $script:ready = $true
  if ($Abrir) { $i = [array]::IndexOf($script:presetNames, $Abrir); if ($i -ge 0) { Select-Preset $i; Apply-Preset $i; Start-Sandbox $true } else { Show-Toast "Predefinição `"$Abrir`" não existe mais" ([char]0xE783) '#C42B1C' } }
  $timer.Start()
})

# Explicação do medidor: barra do quanto cada opção tira, níveis prontos, dica do que mudar e uma grade com as opções (clique liga/desliga; ⓘ explica)
function Get-IsoItems {
  $ro = [bool]$sRO.IsChecked
  @(
    @{ sw = $sNet; on = [bool]$sNet.IsChecked; w = 3; t = 'Internet'
       r = 'Um programa malicioso lá dentro pode baixar mais coisas, enviar o que você digitar lá e tentar atacar outros aparelhos da sua rede (outros PCs, roteador, impressora).'
       u = 'Navegar, baixar arquivos e instalar os apps da lista (sem ela, nenhum app é baixado).' }
    @{ sw = $sShare; on = [bool]$sShare.IsChecked; w = $(if ($ro) { 1 } else { 3 }); t = 'Pasta compartilhada'
       r = $(if ($ro) { 'Lá dentro dá para ler (e, com internet, enviar) os arquivos dessa pasta, mas não alterar nem apagar.' } else { 'Um programa lá dentro pode apagar, alterar ou sequestrar (criptografar) os arquivos dessa pasta no seu PC.' })
       u = 'Levar arquivos para testar lá dentro e trazer resultados de volta.' }
    @{ sw = $sClip; on = [bool]$sClip.IsChecked; w = 1; t = 'Copiar e colar'
       r = 'O que você copiar no PC (senhas, textos) pode ser lido lá dentro, e o que vier de lá pode ser colado no seu PC.'
       u = 'Colar links e textos sem precisar digitar.' }
    @{ sw = $sGpu; on = [bool]$sGpu.IsChecked; w = 1; t = 'Placa de vídeo'
       r = 'O Sandbox conversa direto com o driver da placa; uma falha nele é um caminho raro, mas possível, para escapar.'
       u = 'Vídeos, sites pesados e jogos mais fluidos.' }
  )
}
function Get-IsoColor($x) {
  $col = $(if (-not $x.on) { '#0F7B0F' } elseif ($x.w -ge 3) { '#C42B1C' } else { '#9D5D00' })
  if ($dark) { $col = @{ '#0F7B0F' = '#6CCB5F'; '#9D5D00' = '#FCE100'; '#C42B1C' = '#FF99A4' }[$col] }; $col
}
# Níveis prontos: [internet, pasta, só leitura, copiar, vídeo, Defender desligado]
$isoLevels = [ordered]@{ 'Máximo' = @($false, $false, $true, $false, $false, $false); 'Equilibrado' = @($true, $true, $true, $false, $false, $false); 'Prático' = @($true, $true, $false, $true, $true, $false) }
function Set-IsoLevel($k) {
  $v = $isoLevels[$k]; $sNet.IsChecked = $v[0]; $sShare.IsChecked = $v[1]; $sRO.IsChecked = $v[2]; $sClip.IsChecked = $v[3]; $sGpu.IsChecked = $v[4]
  Update-Ui; Show-IsoInfo
}
function Get-IsoLevel { foreach ($k in $isoLevels.Keys) { $v = $isoLevels[$k]; if ([bool]$sNet.IsChecked -eq $v[0] -and [bool]$sShare.IsChecked -eq $v[1] -and ((-not $v[1]) -or [bool]$sRO.IsChecked -eq $v[2]) -and [bool]$sClip.IsChecked -eq $v[3] -and [bool]$sGpu.IsChecked -eq $v[4]) { return $k } }; $null }
function New-Txt($t, $size = 12, $col = $null, $wrap = $true) { $x = New-Object Windows.Controls.TextBlock; $x.Text = (Tr $t); $x.FontSize = $size; if ($col) { $x.Foreground = Br $col }; if ($wrap) { $x.TextWrapping = 'Wrap' }; $x }
function Show-IsoInfo {
  $items = Get-IsoItems; $max = 8
  $risk = 0; foreach ($x in $items) { if ($x.on) { $risk += $x.w } }; $risk = [math]::Min($max, $risk)
  $pct = [int][math]::Round(100 - $risk / $max * 100)
  $sp = New-Object Windows.Controls.StackPanel
  # 86: número grande + barra cheia na cor do nível; o que falta para 100% aparece como fatias das opções ligadas
  $lvCol = $(if ($risk -le 1) { '#0F7B0F' } elseif ($risk -le 4) { '#9D5D00' } else { '#C42B1C' }); if ($dark) { $lvCol = @{ '#0F7B0F' = '#6CCB5F'; '#9D5D00' = '#FCE100'; '#C42B1C' = '#FF99A4' }[$lvCol] }
  $hd = New-Object Windows.Controls.StackPanel; $hd.Orientation = 'Horizontal'; $hd.Margin = '0,0,0,8'
  $pt = New-Txt "$pct%" 30 $lvCol $false; $pt.FontWeight = 'SemiBold'; [void]$hd.Children.Add($pt)
  $hl = New-Txt 'isolado do seu PC' 13 $T.Sub $false; $hl.VerticalAlignment = 'Bottom'; $hl.Margin = '8,0,0,7'; [void]$hd.Children.Add($hl)
  [void]$sp.Children.Add($hd)
  $bar = New-Object Windows.Controls.Grid; $bar.Height = 8; $bar.Margin = '0,0,0,8'
  $bg = New-Object Windows.Controls.Border; $bg.CornerRadius = 4; $bg.Background = Br $T.Seg; [void]$bar.Children.Add($bg)
  $fill = New-Object Windows.Controls.Border; $fill.CornerRadius = 4; $fill.Background = Br $lvCol; $fill.HorizontalAlignment = 'Left'; $fill.Width = 0; [void]$bar.Children.Add($fill)
  $bar.Tag = $pct; $bar.Add_SizeChanged({ param($b) $b.Children[1].Width = $b.ActualWidth * $b.Tag / 100 })
  [void]$sp.Children.Add($bar)
  $leg = New-Object Windows.Controls.WrapPanel; $leg.Margin = '0,0,0,14'
  $used = 0
  foreach ($x in $items) {
    if (-not $x.on) { continue }
    $wv = [math]::Min($x.w, $max - $used); if ($wv -le 0) { continue }; $used += $wv
    $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 10; $ch.Padding = '8,2'; $ch.Margin = '0,0,6,4'; $cc = Col (Get-IsoColor $x); $ch.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x22, $cc.R, $cc.G, $cc.B))
    $ch.Child = (New-Txt "$(Tr $x.t) −$([int][math]::Round($wv / $max * 100))%" 11 (Get-IsoColor $x) $false); [void]$leg.Children.Add($ch)
  }
  if (-not $leg.Children.Count) { [void]$leg.Children.Add((New-Txt 'Nenhuma passagem aberta entre o Sandbox e o seu PC.' 12 $T.Sub)) }
  [void]$sp.Children.Add($leg)
  # 87: níveis prontos
  $lv = New-Object Windows.Controls.DockPanel; $lv.Margin = '0,0,0,14'
  $ll = New-Txt 'Nível pronto:' 12 $null $false; $ll.VerticalAlignment = 'Center'; $ll.Margin = '0,0,10,0'; [Windows.Controls.DockPanel]::SetDock($ll, 'Left'); [void]$lv.Children.Add($ll)
  $cur = Get-IsoLevel
  $lvp = New-Object Windows.Controls.StackPanel; $lvp.Orientation = 'Horizontal'
  $lvDesc = @{ 'Máximo' = 'Tudo desligado: ideal para arquivos suspeitos'; 'Equilibrado' = 'Internet e pasta só leitura'; 'Prático' = 'Todas as passagens abertas' }
  foreach ($k in $isoLevels.Keys) {
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 14; $b.Padding = '12,4'; $b.Margin = '0,0,6,0'; $b.Cursor = 'Hand'; $b.Tag = $k; $b.ToolTip = (Tr $lvDesc[$k])
    $on = ($cur -eq $k); $b.Background = Br $(if ($on) { $T.Acc } else { $T.Seg })
    $bt = New-Txt $k 12 $(if ($on) { $T.AccFg } else { $T.Fg }) $false; $b.Child = $bt
    if (-not $on) { $b.Add_MouseEnter({ param($x) CAnim $x.Background $T.Hover 120 }); $b.Add_MouseLeave({ param($x) CAnim $x.Background $T.Seg 200 }) }
    $b.Add_MouseLeftButtonUp({ param($x) Set-IsoLevel $x.Tag })
    [void]$lvp.Children.Add($b)
  }
  [void]$lv.Children.Add($lvp); [void]$sp.Children.Add($lv)
  # 89: dica do que mais pesa agora
  $top = @($items | Where-Object { $_.on } | Sort-Object { -$_.w } | Select-Object -First 2)
  if ($top.Count) {
    $wc = Col $(if ($dark) { '#FCE100' } else { '#9D5D00' })
    $tip = New-Object Windows.Controls.Border; $tip.CornerRadius = 8; $tip.Padding = '10,8'; $tip.Margin = '0,0,0,12'; $tip.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x1F, $wc.R, $wc.G, $wc.B))
    $td = New-Object Windows.Controls.DockPanel
    $go = New-Txt 'Fazer isso' 12 $T.Acc $false; $go.Cursor = 'Hand'; $go.TextDecorations = [Windows.TextDecorations]::Underline; $go.VerticalAlignment = 'Center'; $go.Margin = '10,0,0,0'
    $go.Tag = @($top | ForEach-Object { $_.sw }); $go.Add_MouseLeftButtonUp({ param($x) foreach ($s in $x.Tag) { $s.IsChecked = $false }; Update-Ui; Show-IsoInfo })
    [Windows.Controls.DockPanel]::SetDock($go, 'Right'); [void]$td.Children.Add($go)
    $names = ($top | ForEach-Object { Tr $_.t }) -join (' ' + (Tr 'e') + ' ')
    $tt = New-Object Windows.Controls.TextBlock; $tt.TextWrapping = 'Wrap'; $tt.FontSize = 12; $tt.Text = (Tr 'Para testar um arquivo suspeito, desligue:') + ' ' + $names + '.'
    [void]$td.Children.Add($tt); $tip.Child = $td; [void]$sp.Children.Add($tip)
  }
  # 85 + 88: lista num cartão, no estilo das outras opções: ícone, nome, estado, ⓘ e chave
  $glyphs = @{ 'Internet' = [char]0xE774; 'Pasta compartilhada' = [char]0xE8B7; 'Copiar e colar' = [char]0xE77F; 'Placa de vídeo' = [char]0xE7F4; 'Antivírus (Defender)' = [char]0xE83D }
  $card = New-Object Windows.Controls.Border; $card.CornerRadius = 8; $card.Background = Br $T.Card; $card.BorderThickness = 1; $card.BorderBrush = Br $T.Line
  $list = New-Object Windows.Controls.StackPanel; $card.Child = $list
  $first = $true
  foreach ($x in $items) {
    $col = Get-IsoColor $x
    if (-not $first) { $sep = New-Object Windows.Controls.Border; $sep.Height = 1; $sep.Background = Br $T.Line; $sep.Margin = '44,0,0,0'; [void]$list.Children.Add($sep) }; $first = $false
    $row = New-Object Windows.Controls.Border; $row.Padding = '12,9'; $row.Background = Br '#00000000'; $row.Cursor = 'Hand'; $row.Tag = $x.sw
    $row.Add_MouseEnter({ param($b) CAnim $b.Background $T.Hover 120 }); $row.Add_MouseLeave({ param($b) CAnim $b.Background '#00000000' 200 })
    $dp = New-Object Windows.Controls.DockPanel
    $ic = New-Object Windows.Controls.TextBlock; $ic.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $ic.Text = $glyphs[$x.t]; $ic.FontSize = 16; $ic.Width = 32; $ic.VerticalAlignment = 'Center'; $ic.Foreground = Br $T.Fg
    [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$dp.Children.Add($ic)
    $sw = New-Sw; $sw.IsChecked = $x.on; $sw.IsHitTestVisible = $false; $sw.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($sw, 'Right'); [void]$dp.Children.Add($sw)
    $info = New-Object Windows.Controls.TextBlock; $info.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $info.Text = [char]0xE946; $info.FontSize = 14; $info.Foreground = Br $T.Sub; $info.VerticalAlignment = 'Center'; $info.Margin = '0,0,14,0'; $info.Cursor = 'Help'; $info.Background = Br '#00000000'
    $tipSp = New-Object Windows.Controls.StackPanel; $tipSp.MaxWidth = 280
    foreach ($pair in @(@('Risco', $x.r), @('Para que serve', $x.u))) { $tl = New-Object Windows.Controls.TextBlock; $tl.TextWrapping = 'Wrap'; $tl.Margin = '0,2,0,2'; $r1 = New-Object Windows.Documents.Run ((Tr $pair[0]) + ': '); $r1.FontWeight = 'SemiBold'; [void]$tl.Inlines.Add($r1); [void]$tl.Inlines.Add((New-Object Windows.Documents.Run (Tr $pair[1]))); [void]$tipSp.Children.Add($tl) }
    $info.ToolTip = $tipSp; [Windows.Controls.ToolTipService]::SetInitialShowDelay($info, 100); [Windows.Controls.ToolTipService]::SetShowDuration($info, 60000)
    [Windows.Controls.DockPanel]::SetDock($info, 'Right'); [void]$dp.Children.Add($info)
    $ts = New-Object Windows.Controls.StackPanel; $ts.VerticalAlignment = 'Center'
    [void]$ts.Children.Add((New-Txt $x.t 13 $null $false))
    $state = $(if (-not $x.on) { 'Passagem fechada' } elseif ($x.w -ge 3) { 'Abre muito' } else { 'Abre pouco' })
    if ($x.sw -eq $sShare -and $x.on) { $state = $(if ($sRO.IsChecked) { 'Só leitura · abre pouco' } else { 'Gravável · abre muito' }) }
    $st = New-Object Windows.Controls.StackPanel; $st.Orientation = 'Horizontal'
    $dot = New-Object Windows.Controls.Border; $dot.Width = 6; $dot.Height = 6; $dot.CornerRadius = 3; $dot.Background = Br $col; $dot.Margin = '0,1,6,0'; $dot.VerticalAlignment = 'Center'; [void]$st.Children.Add($dot)
    [void]$st.Children.Add((New-Txt $state 11 $T.Sub $false)); [void]$ts.Children.Add($st)
    [void]$dp.Children.Add($ts); $row.Child = $dp
    $row.Add_MouseLeftButtonUp({ param($b) $b.Tag.IsChecked = -not $b.Tag.IsChecked; Update-Ui; Show-IsoInfo })
    [void]$list.Children.Add($row)
  }
  [void]$sp.Children.Add($card)
  # Defender: não é passagem; protege só o lado de dentro e só pesa junto com passagens abertas
  $open = @($items | Where-Object { $_.on }).Count; $defOff = [bool]$sDef.IsChecked
  $dc = Col $(if ($defOff -and $open) { if ($dark) { '#FCE100' } else { '#9D5D00' } } elseif ($dark) { '#6CCB5F' } else { '#0F7B0F' })
  $dTit = New-Txt 'Proteção dentro do Sandbox' 12 $T.Sub $false; $dTit.Margin = '2,14,0,6'
  $dCard = New-Object Windows.Controls.Border; $dCard.CornerRadius = 8; $dCard.BorderThickness = 1; $dCard.BorderBrush = Br $T.Line; $dCard.Padding = '12,9'; $dCard.Cursor = 'Hand'
  $dCard.Background = $(if ($defOff -and $open) { New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x1A, $dc.R, $dc.G, $dc.B)) } else { Br $T.Card })
  $ddp = New-Object Windows.Controls.DockPanel
  $dic = New-Object Windows.Controls.TextBlock; $dic.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $dic.Text = [char]0xE83D; $dic.FontSize = 16; $dic.Width = 32; $dic.VerticalAlignment = 'Center'; $dic.Foreground = New-Object Windows.Media.SolidColorBrush $dc
  [Windows.Controls.DockPanel]::SetDock($dic, 'Left'); [void]$ddp.Children.Add($dic)
  $dsw = New-Sw; $dsw.IsChecked = -not $defOff; $dsw.IsHitTestVisible = $false; $dsw.VerticalAlignment = 'Center'; $dsw.Margin = '10,0,0,0'; [Windows.Controls.DockPanel]::SetDock($dsw, 'Right'); [void]$ddp.Children.Add($dsw)
  $dts = New-Object Windows.Controls.StackPanel; $dts.VerticalAlignment = 'Center'
  [void]$dts.Children.Add((New-Txt $(if ($defOff) { 'Antivírus (Defender) desativado' } else { 'Antivírus (Defender) ativo' }) 13 $null $false))
  $dMsg = $(if (-not $defOff) { 'Barra arquivos maliciosos lá dentro. Não muda o isolamento.' } elseif ($open) { 'Um vírus lá dentro roda livre e pode usar as passagens abertas acima para chegar ao seu PC.' } else { 'Um vírus lá dentro roda livre, mas sem passagens abertas não alcança o seu PC e some ao fechar.' })
  [void]$dts.Children.Add((New-Txt $dMsg 11 $T.Sub)); [void]$ddp.Children.Add($dts); $dCard.Child = $ddp
  $dCard.Add_MouseLeftButtonUp({ $sDef.IsChecked = -not $sDef.IsChecked; Update-Ui; Show-IsoInfo })
  [void]$sp.Children.Add($dTit); [void]$sp.Children.Add($dCard)
  $hint = New-Txt 'Toque numa linha para ligar ou desligar. O ⓘ explica o risco e para que serve.' 11 $T.Sub; $hint.Margin = '2,8,0,0'; [void]$sp.Children.Add($hint)
  if ($script:dlgOpen) { $c.DlgTitle.Text = $shTxt.Text; $c.DlgContent.Content = $sp }
  else { Show-Dlg $shTxt.Text $sp 'Entendi' { Close-Dlg } $false $true }
}

# Menu de idiomas e tradução contínua (textos criados depois, como avisos e menus, também passam)
function Show-LangMenu {
  $act = { param($v) Set-Lang $v }
  $k0 = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName; if (-not $langs.Contains($k0)) { $k0 = 'en' }
  $items = @(@{ g = [char]0xE770; t = 'Sistema'; d = $langs[$k0]; v = 'sistema'; a = $act; k = $(if ($script:lang -eq 'sistema') { [string][char]0x2713 }) })
  $flag = @{ pt = 'br'; en = 'us'; es = 'es'; fr = 'fr'; de = 'de'; it = 'it' }
  $country = @{ pt = 'Brasil'; en = 'Estados Unidos'; es = 'Espanha'; fr = 'França'; de = 'Alemanha'; it = 'Itália' }
  foreach ($k in $langs.Keys) {
    $fi = New-WebIcon "flag-$($flag[$k])" $null $null "https://flagcdn.com/w40/$($flag[$k]).png"; $fi.Width = 22; $fi.Height = 16; $fi.Children[1].Width = 22; $fi.Children[1].Height = 16; $fi.Children[1].Stretch = 'Uniform'
    $items += @{ img = $fi; t = $langs[$k]; d = $country[$k]; v = $k; a = $act; k = $(if ($script:lang -eq $k) { [string][char]0x2713 }) }
  }
  Show-Sheet 'Idioma' $items
}
# Bandeiras embutidas (flagcdn.com, 40 px): aparecem na hora e também sem internet
$flagPng = @{
  br = 'iVBORw0KGgoAAAANSUhEUgAAACgAAAAcCAMAAAAkyw3kAAAAkFBMVEUAlED/ywAwJoEOlzwemjdQSI83oDHjxQZKpC2fthhGN3NAM3VZU5fywAjEmyQ/NYf5yQFoU101K4OVd0OvuRRzdKTSwQuOshx8ryFjqifCvQ+p0MFGP4y8w8q+0tKXrLjwyATrxwXltRC+lyhkXp+JdW12XlWkgji0uM+rqnXr8vDS593K4tmZflSJj7ROQ3x/jyqZAAAA70lEQVQ4y82T2RKCMAxFTaEKBSwUcQEUF9y3//87IwVxpEp9cbyPmTNZbpJO56/U7WphxghgZLRzVg9QPasFM20oZX9MOpmDFwaOE4QeLCbv08UAfUYKsT5AbKq5sY8ceQhJf6zyZIiNeawGmYeB4atThhxiPzsektku4i6SW8VQ0hOAtStE6kZZMkVyI2NPTpmDypOqMo2SLGVVdGA2QAchLtnLKWqAdemAins+eifzaaN0PUzICTYniurpWb2hwp6lQzjFjJzQnC5V9lSGr8ppXC5Wbwx/WeH1wwr1j+KLM9M/XPkKvs4r6D/Xz3QDO1IMs+uu/zEAAAAASUVORK5CYII='
  us = 'iVBORw0KGgoAAAANSUhEUgAAACgAAAAVBAMAAADGNLEtAAAALVBMVEX////GU3LZjKGzGUINM2PsxtAYPWotT3hed5enma46WoBPa46zGkMkR3Jrgp+6ntXWAAAAiklEQVQY02Nwc0lJcQMSxghgw+CRVdaWkVXWooQEGFxaPLxKWjxcGJCBn1fJExAWRAJglUuAKlEEPdyXgA1A0e62LTu9bFt2CopF3iCh9LItKE5yX5tVe31tVgmq9pL0NLcy95RQJMAAdiUQo2ifCQUoKrECY0xgw6CEBWDXLogFYBfECrBahM1JAItMTcEiMDpsAAAAAElFTkSuQmCC'
  es = 'iVBORw0KGgoAAAANSUhEUgAAACgAAAAbCAMAAAA5zj1cAAAApVBMVEX6vQCtFRnBPxP3tgCkSRTxsQC9miCtkjL3ugDcdwrVkwndpwauUEi3k3ecLQyvGx01YomtXy3Zhha+gw+4LiCzn4jKeBKyYgjmoAOkXUK/RhC1kJmmKh+0oKCbYwN5OAWWHxSVi0HypQNcdGsDAgC9g1j6vgSWhnLfsSXCn169cE24eBuaNwzQaiOYagW8bxWIOhqoKhPLdq4yUHR+UgVZLWaBHkAs3esWAAAAk0lEQVQ4y+WTVxLDIAxESQwBAwb33tKc3sv9j5YbWJp8JvurNzsrzYpMkCI/BU6RIt9phqIcJSOpEGBu7c2WA+iXOWmbtTmTACh42PdelSgwp+d2nXdvTjuAc3X5vL6qJo4XQEZ9qd8PXaR7yDE5GFOf6XbNRrmB8cgcKaUraJm5z4NiE4RLH3FyIUaG6Pb85XN9AIg9CvrV7UGSAAAAAElFTkSuQmCC'
  fr = 'iVBORw0KGgoAAAANSUhEUgAAACgAAAAbBAMAAAD8PtBdAAAAD1BMVEUAJlT////OESbvr7aqtsYrjF9NAAAAGUlEQVQoz2NgAAMWQTAwUgIDhlHBUUG8ggBpKyX5efKDZQAAAABJRU5ErkJggg=='
  de = 'iVBORw0KGgoAAAANSUhEUgAAACgAAAAYAgMAAAD16ldTAAAACVBMVEUAAADdAAD/zgDGIigcAAAAFUlEQVQY02NgoBEIhQPqMlfBAVWZANYST7G6bxb2AAAAAElFTkSuQmCC'
  it = 'iVBORw0KGgoAAAANSUhEUgAAACgAAAAbBAMAAAD8PtBdAAAAElBMVEXOKzcAkkb///+q28EBkkbvt7tlcfnnAAAAGUlEQVQoz2NwFAQBYSUwCGCAgFHBUUG8ggBTFC/I4rFoIQAAAABJRU5ErkJggg=='
}
foreach ($k in $flagPng.Keys) { $f = Get-IcoFile "flag-$k"; if (-not (Test-Path $f)) { try { [IO.File]::WriteAllBytes($f, [Convert]::FromBase64String($flagPng[$k])) } catch {} } }
function Update-LangBtn { $fc = $script:langFlagCode[(Get-LangCode)]; $fi = New-WebIcon "flag-$fc" $null $null "https://flagcdn.com/w40/$fc.png"; $fi.Width = 20; $fi.Height = 14; $fi.Children[1].Width = 20; $fi.Children[1].Height = 14; $fi.Children[1].Stretch = 'Uniform'; $blIco.Content = $fi }
Update-LangBtn
function Set-Lang($code) {
  $script:lang = $code; try { [IO.File]::WriteAllText($langF, $code) } catch {}
  Load-Lang; $blTxt.Text = (Get-LangCode).ToUpper(); Update-LangBtn; $script:trOn = $true; Tr-Now; $script:trOn = [bool]$script:tr.Count
}
# Depois de cada função que cria texto, traduz só a parte da janela que ela mexe (a janela inteira leva ~60 ms e travava)
$trArea = [ordered]@{ 'Show-Sheet' = '$c.Sheet'; 'Show-Dlg' = '$c.Dlg'; 'Show-Toast' = '$c.Toast'; 'Fill-Presets' = '$sP.Sec'; 'Render-PcApps' = '$sAp.Sec'; 'Update-Ui' = '$c.Body'; 'Set-GoState' = '$c.Foot'; 'Set-MiniState' = '$c.Mini'; 'Enter-Mini' = '$c.Mini' }
foreach ($fn in @($trArea.Keys)) {
  Set-Variable "trOrig_$($fn.Replace('-', ''))" (Get-Item "function:$fn").ScriptBlock -Scope Script
  Set-Item "function:script:$fn" ([scriptblock]::Create("`$r = & `$script:trOrig_$($fn.Replace('-', '')) @args; if (`$script:trOn) { Tr-Tree $($trArea[$fn]); if ('$fn' -eq 'Update-Ui') { Tr-Tree `$c.Foot } }; `$r"))
}
# Passada de reserva (textos trocados fora das funções acima); rara e nunca durante a rolagem, para não travar
$trTimer = New-Object Windows.Threading.DispatcherTimer; $trTimer.Interval = [TimeSpan]::FromSeconds(6); $trTimer.Add_Tick({ if ($script:trOn -and -not $script:animScroll -and -not $w.IsMouseOver) { Tr-Now } }); $trTimer.Start()

# Início: última escolha
Fill-Presets
Render-PcApps; Set-PcOpen $false
$last = Read-Json $lastF
$script:applying = $true
if ($last) { Set-State $last; $script:applying = $false; Set-PresetLabel -1 }
else { Set-State $builtin['Completo']; $script:applying = $false; Select-Preset 0; Set-PresetLabel 0 }
# Teclado: Esc fecha folha e caixa; F2 renomeia e Delete exclui a predefinição sua selecionada
$w.Add_PreviewKeyDown({ param($x, $e)
  if ($script:dlgOpen) { if ($e.Key -eq 'Escape') { Close-Dlg; $e.Handled = $true }; return }
  if ($script:sheetOpen) { if ($e.Key -eq 'Escape') { Close-Sheet; $e.Handled = $true }; return }
  if ([Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox]) { return }
  $pn = Get-PresetName
  if (-not $pn -or $builtin.Contains($pn)) { return }
  if ($e.Key -eq 'F2') { Open-Save $pn $false; $e.Handled = $true }
  elseif ($e.Key -eq 'Delete') { Remove-Preset $pn; $e.Handled = $true }
})
$script:trOn = [bool]$script:tr.Count; Tr-Now
if ($env:SANDBOX_UI_TEST) { . $env:SANDBOX_UI_TEST; return }
[void]$w.ShowDialog()
