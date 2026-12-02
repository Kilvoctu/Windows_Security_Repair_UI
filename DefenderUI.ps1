# ============================================================================
#  DefenderUI.ps1 - Windows Security (Repair UI)
#  A standalone replacement dashboard for when the Windows Security UI
#  (SecHealthUI / SecurityHealthService) is broken but the Defender engine
#  is healthy. Talks to Defender via PowerShell/CIM/MpCmdRun - it does not
#  modify or repair SecurityHealthService itself.
#
#  Version : 1.0.0
#  Repo    : https://github.com/Kilvoctu/Windows_Security_Repair_UI
#  Requires: Windows 10/11, Windows PowerShell 5.1 (built-in), Defender running
#  Runs    : zero dependencies, self-elevating (UAC prompt on start)
#
#  A settings file (DefenderUI.settings.json) is created next to this script -
#  keep it in a folder your user account can write to.
# ============================================================================

# --- self-elevate -----------------------------------------------------------
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @(
        '-NoProfile','-ExecutionPolicy','Bypass','-STA','-WindowStyle','Hidden','-File',"`"$PSCommandPath`"")
    exit
}

try {
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# ============================================================================
#  XAML
# ============================================================================
$xamlText = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Windows Security (Repair UI)" Height="800" Width="1200" MinWidth="900" MinHeight="560"
        WindowStartupLocation="CenterScreen" Background="#1E1E1E">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#353538"/>
      <Setter Property="Foreground" Value="#E8E8E8"/>
      <Setter Property="BorderBrush" Value="#4A4A4E"/>
      <Setter Property="Padding" Value="12,6"/>
      <Setter Property="Margin" Value="3"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="4" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#424247"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#0B6AC0"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#2C2C2F"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.45"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ListView">
      <Setter Property="Background" Value="#252525"/>
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="BorderBrush" Value="#555555"/>
    </Style>
    <Style TargetType="GridViewColumnHeader">
      <Setter Property="Background" Value="#2D2D30"/>
      <Setter Property="Foreground" Value="#C8C8C8"/>
      <Setter Property="BorderBrush" Value="#3A3A3A"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="GridViewColumnHeader">
            <Border x:Name="bd" Background="#2D2D30" BorderBrush="#3A3A3A" BorderThickness="0,0,1,1">
              <Grid>
                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="6,5"/>
                <Thumb x:Name="PART_HeaderGripper" HorizontalAlignment="Right" Width="9" Background="Transparent"
                       Cursor="SizeWE" Margin="0,0,-2,0">
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb">
                      <Border x:Name="g" Background="Transparent" Width="4" CornerRadius="2"/>
                      <ControlTemplate.Triggers>
                        <Trigger Property="IsMouseOver" Value="True">
                          <Setter TargetName="g" Property="Background" Value="#0078D7"/>
                        </Trigger>
                        <Trigger Property="IsDragging" Value="True">
                          <Setter TargetName="g" Property="Background" Value="#4CC2FF"/>
                        </Trigger>
                      </ControlTemplate.Triggers>
                    </ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#3A3A42"/>
                <Setter TargetName="bd" Property="TextElement.Foreground" Value="#FFFFFF"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#333338"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ListViewItem">
      <Setter Property="Foreground" Value="#E8E8E8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListViewItem">
            <Border x:Name="bd" Background="Transparent" Padding="3,2">
              <GridViewRowPresenter Content="{TemplateBinding Content}" Columns="{TemplateBinding GridView.ColumnCollection}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#333340"/>
              </Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#0B5A9E"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="#E8E8E8"/>
      <Setter Property="Padding" Value="3,2"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="bd" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#333340"/>
              </Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#0B5A9E"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="Background" Value="#2D2D30"/>
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="BorderBrush" Value="#555555"/>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="#262626">
              <Track x:Name="PART_Track">
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="False"/>
                </Track.DecreaseRepeatButton>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="False"/>
                </Track.IncreaseRepeatButton>
                <Track.Thumb>
                  <Thumb>
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border x:Name="t" Background="#4F4F4F" CornerRadius="4" Margin="2"/>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True">
                            <Setter TargetName="t" Property="Background" Value="#6E6E6E"/>
                          </Trigger>
                          <Trigger Property="IsDragging" Value="True">
                            <Setter TargetName="t" Property="Background" Value="#0078D7"/>
                          </Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
              </Track>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="Orientation" Value="Vertical">
                <Setter TargetName="PART_Track" Property="IsDirectionReversed" Value="True"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Vertical">
          <Setter Property="Width" Value="11"/>
        </Trigger>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Height" Value="11"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style TargetType="ListBox">
      <Setter Property="Background" Value="#252525"/>
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="BorderBrush" Value="#555555"/>
    </Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Background" Value="#252525"/>
      <Setter Property="Foreground" Value="#0078D7"/>
      <Setter Property="BorderBrush" Value="#555555"/>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#252525"/>
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="BorderBrush" Value="#555555"/>
      <Setter Property="Padding" Value="3"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="Margin" Value="4,3"/>
    </Style>
    <Style TargetType="TextBlock">
      <Setter Property="Foreground" Value="#F1F1F1"/>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="Background" Value="#333333"/>
      <Setter Property="BorderBrush" Value="#555555"/>
      <Setter Property="Margin" Value="3"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton x:Name="ToggleButton" Focusable="False" ClickMode="Press"
                            Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                            IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                            BorderThickness="1" CornerRadius="3">
                      <Path Data="M 0 0 L 4 4 L 8 0 Z" Fill="#BBBBBB" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,9,0"/>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True">
                        <Setter TargetName="bd" Property="Background" Value="#3E3E42"/>
                        <Setter TargetName="bd" Property="BorderBrush" Value="#0078D7"/>
                      </Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter IsHitTestVisible="False"
                                Content="{TemplateBinding SelectionBoxItem}"
                                ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                Margin="9,0,26,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
              <Popup x:Name="Popup" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Placement="Bottom" Focusable="False">
                <Border Background="#2D2D30" BorderBrush="#555555" BorderThickness="1" CornerRadius="3"
                        MinWidth="{TemplateBinding ActualWidth}" MaxHeight="280">
                  <ScrollViewer>
                    <ItemsPresenter KeyboardNavigation.DirectionalNavigation="Contained"/>
                  </ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="#E8E8E8"/>
      <Setter Property="Padding" Value="8,5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBoxItem">
            <Border x:Name="bd" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#3E3E42"/>
              </Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#0B5A9E"/>
                <Setter Property="Foreground" Value="#FFFFFF"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="GroupBox">
      <Setter Property="Foreground" Value="#4CC2FF"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="Padding" Value="6"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="GroupBox">
            <Grid>
              <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
              </Grid.RowDefinitions>
              <Border Grid.Row="0" BorderBrush="#3A5A75" BorderThickness="0,0,0,1" Margin="0,0,0,5" Padding="0,0,0,3">
                <ContentPresenter ContentSource="Header" RecognizesAccessKey="True"/>
              </Border>
              <Border Grid.Row="1" Background="#252525" BorderBrush="#3A3A3A" BorderThickness="1" CornerRadius="4"
                      Padding="{TemplateBinding Padding}">
                <ContentPresenter/>
              </Border>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="ToggleSwitch" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal">
              <Border x:Name="pill" Width="44" Height="20" CornerRadius="10" Background="#555555" VerticalAlignment="Center">
                <Ellipse x:Name="knob" Width="14" Height="14" Fill="#CCCCCC" HorizontalAlignment="Left" Margin="3,0"/>
              </Border>
              <TextBlock x:Name="state" Text="Off" Margin="9,0,0,0" VerticalAlignment="Center"/>
              <ContentPresenter x:Name="cnt" Margin="8,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="pill" Property="Background" Value="#0078D7"/>
                <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="state" Property="Text" Value="On"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="pill" Property="Opacity" Value="0.85"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Foreground" Value="#F1F1F1"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TabItem">
            <Border Name="Bd" Background="#2D2D30" CornerRadius="4,4,0,0" Margin="2,0"
                    Padding="12,6">
              <ContentPresenter ContentSource="Header"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="#3E3E40"/>
              </Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="#0078D7"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="180"/>
    </Grid.RowDefinitions>

    <!-- header -->
    <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="10,8,10,4">
      <TextBlock Text="Windows Security" FontSize="22" FontWeight="Bold" Foreground="#4CC2FF"/>
      <TextBlock Text="   (Repair UI)  ·  auto-refreshes every 60 s" FontSize="12"
                 Foreground="#999999" VerticalAlignment="Bottom" Margin="6,0,0,3"/>
    </StackPanel>

    <!-- tabs -->
    <TabControl x:Name="Tabs" Grid.Row="1" Margin="10,2,10,2" Background="#252525" BorderBrush="#3A3A3A">
      <TabItem Header="Home">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="14,16,14,10">
            <TextBlock Text="Security at a glance" FontSize="24" FontWeight="SemiBold" Margin="0,0,0,4"/>
            <TextBlock Text="See what's happening with the security and health of your device, and take any actions needed. Click a card to manage it."
                       FontSize="12" Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,14"/>
            <UniformGrid x:Name="WrapHomeCards" Columns="2">

              <Border x:Name="HomeAVCard" Background="#2D2D30" CornerRadius="6" Margin="4" Padding="16" Cursor="Hand">
                <StackPanel>
                  <StackPanel Orientation="Horizontal">
                    <Ellipse x:Name="HomeAVDot" Width="13" Height="13" Fill="#16C60C" VerticalAlignment="Center"/>
                    <TextBlock Text="Virus &amp; threat protection" FontSize="17" FontWeight="SemiBold" Margin="10,0,0,0" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="HomeAVStat" Margin="23,10,0,0" FontSize="13" FontWeight="SemiBold" Foreground="#7FD68A" Text="..."/>
                  <TextBlock x:Name="HomeAVD1" Margin="23,6,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeAVD2" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeAVD3" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>

              <Border x:Name="HomeFWCard" Background="#2D2D30" CornerRadius="6" Margin="4" Padding="16" Cursor="Hand">
                <StackPanel>
                  <StackPanel Orientation="Horizontal">
                    <Ellipse x:Name="HomeFWDot" Width="13" Height="13" Fill="#16C60C" VerticalAlignment="Center"/>
                    <TextBlock Text="Firewall &amp; network" FontSize="17" FontWeight="SemiBold" Margin="10,0,0,0" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="HomeFWStat" Margin="23,10,0,0" FontSize="13" FontWeight="SemiBold" Foreground="#7FD68A" Text="..."/>
                  <TextBlock x:Name="HomeFWD1" Margin="23,6,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeFWD2" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeFWD3" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>

              <Border x:Name="HomeABCard" Background="#2D2D30" CornerRadius="6" Margin="4" Padding="16" Cursor="Hand">
                <StackPanel>
                  <StackPanel Orientation="Horizontal">
                    <Ellipse x:Name="HomeABDot" Width="13" Height="13" Fill="#16C60C" VerticalAlignment="Center"/>
                    <TextBlock Text="App &amp; browser control" FontSize="17" FontWeight="SemiBold" Margin="10,0,0,0" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="HomeABStat" Margin="23,10,0,0" FontSize="13" FontWeight="SemiBold" Foreground="#7FD68A" Text="..."/>
                  <TextBlock x:Name="HomeABD1" Margin="23,6,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeABD2" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeABD3" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>

              <Border x:Name="HomeDevCard" Background="#2D2D30" CornerRadius="6" Margin="4" Padding="16" Cursor="Hand">
                <StackPanel>
                  <StackPanel Orientation="Horizontal">
                    <Ellipse x:Name="HomeDevDot" Width="13" Height="13" Fill="#16C60C" VerticalAlignment="Center"/>
                    <TextBlock Text="Device security" FontSize="17" FontWeight="SemiBold" Margin="10,0,0,0" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="HomeDevStat" Margin="23,10,0,0" FontSize="13" FontWeight="SemiBold" Foreground="#7FD68A" Text="..."/>
                  <TextBlock x:Name="HomeDevD1" Margin="23,6,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeDevD2" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                  <TextBlock x:Name="HomeDevD3" Margin="23,3,0,0" FontSize="12" Foreground="#BBBBBB" Text="" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>

            </UniformGrid>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,14,0,0">
              <Button x:Name="BtnOpenSettings" Content="Open Windows Update settings"/>
              <Button x:Name="BtnOpenRecovery" Content="Open Recovery settings"/>
            </StackPanel>
          </StackPanel>
        </ScrollViewer>
      </TabItem>

      <TabItem Header="Virus &amp; threat protection">
        <TabControl x:Name="TabsAV" Background="#252525" BorderThickness="0" Margin="4">
          <TabItem Header="Scans">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel Margin="14,14,14,10">
              <TextBlock Text="Run a scan" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,8"/>
              <UniformGrid Columns="5" HorizontalAlignment="Left" Margin="0,0,0,14">
                <Button x:Name="BtnQuickScan" Content="Quick scan" Height="34" MinWidth="110" Margin="0,0,8,0"/>
                <Button x:Name="BtnFullScan" Content="Full scan" Height="34" MinWidth="110" Margin="0,0,8,0"/>
                <Button x:Name="BtnCustomScan" Content="Custom scan..." Height="34" MinWidth="110" Margin="0,0,8,0"/>
                <Button x:Name="BtnOfflineScan" Content="Offline scan (reboot)" Height="34" MinWidth="150" Margin="0,0,8,0"/>
                <Button x:Name="BtnUpdateSigs" Content="Update signatures" Height="34" MinWidth="130"/>
              </UniformGrid>
              <TextBlock x:Name="TxtScanStatus" Text="Idle." FontSize="13" Margin="0,0,0,6"/>
              <ProgressBar x:Name="PrgScan" Height="14" Minimum="0" Maximum="100" Value="0" IsIndeterminate="False"/>
              <GroupBox Header="Protection status" Margin="0,16,0,0">
                <Grid Margin="4,6,4,4">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="200"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="200"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Grid.RowDefinitions>
                    <RowDefinition Height="30"/>
                    <RowDefinition Height="30"/>
                    <RowDefinition Height="30"/>
                    <RowDefinition Height="30"/>
                  </Grid.RowDefinitions>
                  <!-- row 0 -->
                  <StackPanel Orientation="Horizontal" Grid.Row="0" Grid.Column="0">
                    <Ellipse x:Name="StaDotRT" Width="9" Height="9" Fill="#16C60C" VerticalAlignment="Center" Margin="0,0,8,0"/>
                    <TextBlock Text="Real-time protection" Foreground="#9A9A9A" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="StaRT" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="0" Grid.Column="1"/>
                  <StackPanel Orientation="Horizontal" Grid.Row="0" Grid.Column="3">
                    <Ellipse x:Name="StaDotTamper" Width="9" Height="9" Fill="#16C60C" VerticalAlignment="Center" Margin="0,0,8,0"/>
                    <TextBlock Text="Tamper protection" Foreground="#9A9A9A" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="StaTamper" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="0" Grid.Column="4"/>
                  <!-- row 1 -->
                  <StackPanel Orientation="Horizontal" Grid.Row="1" Grid.Column="0">
                    <Ellipse x:Name="StaDotBeh" Width="9" Height="9" Fill="#16C60C" VerticalAlignment="Center" Margin="0,0,8,0"/>
                    <TextBlock Text="Behavior monitoring" Foreground="#9A9A9A" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="StaBeh" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="1" Grid.Column="1"/>
                  <TextBlock Text="Engine version" Foreground="#9A9A9A" VerticalAlignment="Center" Grid.Row="1" Grid.Column="3"/>
                  <TextBlock x:Name="StaEngine" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="1" Grid.Column="4"/>
                  <!-- row 2 -->
                  <TextBlock Text="Signature definitions" Foreground="#9A9A9A" VerticalAlignment="Center" Grid.Row="2" Grid.Column="0"/>
                  <TextBlock x:Name="StaSigs" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="2" Grid.Column="1"/>
                  <TextBlock Text="Last quick scan" Foreground="#9A9A9A" VerticalAlignment="Center" Grid.Row="2" Grid.Column="3"/>
                  <TextBlock x:Name="StaQuick" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="2" Grid.Column="4"/>
                  <!-- row 3 -->
                  <TextBlock Text="Definitions updated" Foreground="#9A9A9A" VerticalAlignment="Center" Grid.Row="3" Grid.Column="0"/>
                  <TextBlock x:Name="StaSigUpd" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="3" Grid.Column="1"/>
                  <TextBlock Text="Last full scan" Foreground="#9A9A9A" VerticalAlignment="Center" Grid.Row="3" Grid.Column="3"/>
                  <TextBlock x:Name="StaFull" Text="..." Foreground="#E8E8E8" VerticalAlignment="Center" Grid.Row="3" Grid.Column="4"/>
                </Grid>
              </GroupBox>
            </StackPanel>
            </ScrollViewer>
          </TabItem>

          <TabItem Header="Threats">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel Margin="14,14,14,10">
              <TextBlock Text="Current threats / detections" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,8"/>
              <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                <Button x:Name="BtnLoadThreats" Content="Load threats" Height="30"/>
                <Button x:Name="BtnRemoveSelected" Content="Remove selected threat" Height="30"/>
                <Button x:Name="BtnRemoveThreats" Content="Remove all detected threats" Height="30"/>
                <TextBlock Text="Ctrl+click to select multiple rows." FontSize="11" Foreground="#888888"
                           VerticalAlignment="Center" Margin="10,0,0,0"/>
              </StackPanel>
              <ListView x:Name="LstThreats" Height="340" SelectionMode="Extended">
                <ListView.View>
                  <GridView>
                    <GridViewColumn Header="Time" Width="150" DisplayMemberBinding="{Binding Time}"/>
                    <GridViewColumn Header="Name" Width="250" DisplayMemberBinding="{Binding Name}"/>
                    <GridViewColumn Header="Severity" Width="85" DisplayMemberBinding="{Binding Severity}"/>
                    <GridViewColumn Header="Status" Width="100" DisplayMemberBinding="{Binding Status}"/>
                    <GridViewColumn Header="Resource" Width="420" DisplayMemberBinding="{Binding Resource}"/>
                    <GridViewColumn Header="Threat ID" Width="110" DisplayMemberBinding="{Binding ThreatID}"/>
                  </GridView>
                </ListView.View>
              </ListView>
            </StackPanel>
            </ScrollViewer>
          </TabItem>

          <TabItem Header="Protection settings">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel Margin="14,14,14,10">
              <TextBlock Text="Virus &amp; threat protection settings" FontSize="24" FontWeight="SemiBold" Margin="0,0,0,4"/>
              <TextBlock Text="View and update Virus &amp; threat protection settings for Microsoft Defender Antivirus."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,16"/>

              <TextBlock Text="Real-time protection" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,4"/>
              <TextBlock Text="Locates and stops malware from installing or running on your device." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkRealTime" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Cloud-delivered protection" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Provides increased and faster protection with access to the latest protection data in the cloud. Works best with Automatic sample submission turned on."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkCloud" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Automatic sample submission" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Send sample files to Microsoft to help protect you and others from potential threats."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkSample" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Tamper Protection" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Prevents others from tampering with important security features. Managed in Windows Security settings."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <StackPanel Orientation="Horizontal">
                <CheckBox x:Name="ChkTamper" Style="{StaticResource ToggleSwitch}" Content="" IsEnabled="False"/>
                <TextBlock x:Name="TxtTamperNote" Text="" Foreground="#9A9A9A" VerticalAlignment="Center" Margin="12,0,0,0"/>
              </StackPanel>

              <TextBlock Text="Potentially unwanted app protection" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Blocks low-reputation apps that might cause unexpected behaviors."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkPua" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Behavior monitoring" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Monitors file and process activity for suspicious behavior patterns."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkBehavior" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Network protection" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Protects your device from malicious sites and connections when apps use the network."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkNetProt" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Scan email and downloads (IOAV)" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Scans email messages and files as they are downloaded or opened."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkIOAV" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Scan removable drives" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Scans USB drives and other removable storage during full scans."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkUsb" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Scan archive files" FontSize="15" FontWeight="SemiBold" Margin="0,22,0,4"/>
              <TextBlock Text="Scans the contents of zip, cab and other archive files."
                         Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
              <CheckBox x:Name="ChkArchive" Style="{StaticResource ToggleSwitch}" Content=""/>

              <TextBlock Text="Note: Tamper Protection must be off to change some of these (Defender logs a warning otherwise)."
                         FontSize="11" Foreground="#888888" Margin="0,16,0,0" TextWrapping="Wrap"/>
            </StackPanel>
            </ScrollViewer>
          </TabItem>

          <TabItem Header="Exclusions">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel Margin="14,14,14,10">
              <TextBlock Text="Exclusions" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,8"/>
              <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                <ComboBox x:Name="CboExclType" Width="120" Height="28" VerticalContentAlignment="Center">
                  <ComboBoxItem Content="Path" IsSelected="True"/>
                  <ComboBoxItem Content="Extension"/>
                  <ComboBoxItem Content="Process"/>
                  <ComboBoxItem Content="IP address"/>
                </ComboBox>
                <TextBox x:Name="TxtExclValue" Width="430" Height="28" VerticalContentAlignment="Center" Margin="8,0,0,0"/>
                <Button x:Name="BtnExclAdd" Content="Add" Height="28" Margin="8,0,0,0"/>
                <Button x:Name="BtnExclRemove" Content="Remove selected" Height="28" Margin="4,0,0,0"/>
                <Button x:Name="BtnExclReload" Content="Reload" Height="28" Margin="4,0,0,0"/>
              </StackPanel>
              <ListView x:Name="LstExclusions" Height="330" SelectionMode="Extended">
                <ListView.View>
                  <GridView>
                    <GridViewColumn Header="Type" Width="110" DisplayMemberBinding="{Binding Type}"/>
                    <GridViewColumn Header="Value" Width="800" DisplayMemberBinding="{Binding Value}"/>
                  </GridView>
                </ListView.View>
              </ListView>
            </StackPanel>
            </ScrollViewer>
          </TabItem>

          <TabItem Header="Ransomware protection">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel Margin="14,14,14,10">
              <TextBlock Text="Ransomware protection (Controlled Folder Access)" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,10"/>
              <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                <TextBlock Text="Mode:" VerticalAlignment="Center" Margin="0,0,8,0"/>
                <ComboBox x:Name="CboCfaMode" Width="170" Height="28" VerticalContentAlignment="Center">
                  <ComboBoxItem Content="Disabled"/>
                  <ComboBoxItem Content="Block (protected)"/>
                  <ComboBoxItem Content="Audit"/>
                </ComboBox>
                <Button x:Name="BtnCfaApply" Content="Apply mode" Height="28" Margin="8,0,0,0"/>
              </StackPanel>
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0" Margin="0,0,8,0">
                  <TextBlock Text="Protected folders" FontWeight="SemiBold" Margin="0,0,0,6"/>
                  <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                    <Button x:Name="BtnCfaAddFolder" Content="Add folder..." Height="28"/>
                    <Button x:Name="BtnCfaRemoveFolder" Content="Remove selected" Height="28" Margin="6,0,0,0"/>
                  </StackPanel>
                  <ListBox x:Name="LstCfaFolders" Height="240" SelectionMode="Extended"/>
                </StackPanel>
                <StackPanel Grid.Column="1" Margin="8,0,0,0">
                  <TextBlock Text="Apps allowed through" FontWeight="SemiBold" Margin="0,0,0,6"/>
                  <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                    <Button x:Name="BtnCfaAddApp" Content="Add app..." Height="28"/>
                    <Button x:Name="BtnCfaRemoveApp" Content="Remove selected" Height="28" Margin="6,0,0,0"/>
                  </StackPanel>
                  <ListBox x:Name="LstCfaApps" Height="240" SelectionMode="Extended"/>
                </StackPanel>
              </Grid>
            </StackPanel>
            </ScrollViewer>
          </TabItem>

          <TabItem Header="Scheduled scan">
            <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel Margin="14,14,14,10">
              <TextBlock Text="Scheduled quick scan" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,10"/>
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="Day:" VerticalAlignment="Center" Margin="0,0,8,0"/>
                <ComboBox x:Name="CboSchedDay" Width="130" Height="28" VerticalContentAlignment="Center">
                  <ComboBoxItem Content="Every day"/>
                  <ComboBoxItem Content="Sunday"/>
                  <ComboBoxItem Content="Monday"/>
                  <ComboBoxItem Content="Tuesday"/>
                  <ComboBoxItem Content="Wednesday"/>
                  <ComboBoxItem Content="Thursday"/>
                  <ComboBoxItem Content="Friday"/>
                  <ComboBoxItem Content="Saturday"/>
                  <ComboBoxItem Content="Never"/>
                </ComboBox>
                <TextBlock Text="Time (HH:mm):" VerticalAlignment="Center" Margin="14,0,8,0"/>
                <TextBox x:Name="TxtSchedTime" Width="90" Height="28" VerticalContentAlignment="Center"/>
                <Button x:Name="BtnSchedApply" Content="Apply" Height="28" Margin="10,0,0,0"/>
                <TextBlock x:Name="TxtSchedCurrent" Text="" Margin="14,0,0,0" Foreground="#BBBBBB" VerticalAlignment="Center"/>
              </StackPanel>
            </StackPanel>
            </ScrollViewer>
          </TabItem>
        </TabControl>
      </TabItem>

      <TabItem Header="Firewall &amp; network">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16,16,16,10" MaxWidth="950" HorizontalAlignment="Left">
            <TextBlock Text="Firewall &amp; network protection" FontSize="24" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock Text="Controls which network traffic is allowed to reach your device, per profile."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,16"/>
            <TextBlock Text="Domain network" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,4"/>
            <TextBlock Text="Applies to networks where your device is joined to a corporate domain." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <StackPanel Orientation="Horizontal">
              <CheckBox x:Name="ChkFwDomain" Style="{StaticResource ToggleSwitch}" Content=""/>
              <TextBlock x:Name="TxtFwNetDomain" Text="" Foreground="#4CC2FF" VerticalAlignment="Center" Margin="14,0,0,0"/>
            </StackPanel>
            <CheckBox x:Name="ChkFwInDomain" Content="Block all incoming connections, including those in the list of allowed apps" Margin="4,8,0,0"/>
            <TextBlock Text="Private network" FontSize="17" FontWeight="SemiBold" Margin="0,22,0,4"/>
            <TextBlock Text="Applies to your home or other trusted networks." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <StackPanel Orientation="Horizontal">
              <CheckBox x:Name="ChkFwPrivate" Style="{StaticResource ToggleSwitch}" Content=""/>
              <TextBlock x:Name="TxtFwNetPrivate" Text="" Foreground="#4CC2FF" VerticalAlignment="Center" Margin="14,0,0,0"/>
            </StackPanel>
            <CheckBox x:Name="ChkFwInPrivate" Content="Block all incoming connections, including those in the list of allowed apps" Margin="4,8,0,0"/>
            <TextBlock Text="Public network" FontSize="17" FontWeight="SemiBold" Margin="0,22,0,4"/>
            <TextBlock Text="Applies to untrusted networks like coffee shops and airports." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <StackPanel Orientation="Horizontal">
              <CheckBox x:Name="ChkFwPublic" Style="{StaticResource ToggleSwitch}" Content=""/>
              <TextBlock x:Name="TxtFwNetPublic" Text="" Foreground="#4CC2FF" VerticalAlignment="Center" Margin="14,0,0,0"/>
            </StackPanel>
            <CheckBox x:Name="ChkFwInPublic" Content="Block all incoming connections, including those in the list of allowed apps" Margin="4,8,0,0"/>
            <TextBlock Text="Block notifications" FontSize="17" FontWeight="SemiBold" Margin="0,22,0,4"/>
            <TextBlock Text="Notify me when Windows Firewall blocks an app from listening." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <CheckBox x:Name="ChkFwNotify" Style="{StaticResource ToggleSwitch}" Content=""/>
            <TextBlock Text="Changes apply immediately." FontSize="11" Foreground="#888888" Margin="0,14,0,0"/>
            <TextBlock FontSize="13" Margin="0,8,0,0">
              <Hyperlink x:Name="LnkFwRestore" Foreground="#4CC2FF">Restore firewall defaults</Hyperlink>
            </TextBlock>

            <TextBlock Text="Rules" FontSize="24" FontWeight="SemiBold" Margin="0,30,0,6"/>
            <TextBlock Text="Quick actions on existing rules: enable, disable, delete, and a one-line allow rule for a program. This is a quick toggler, not a full rule editor - for ports, protocols, and scopes, open Advanced settings (wf.msc)."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="Filter:" VerticalAlignment="Center" Margin="0,0,6,0"/>
              <TextBox x:Name="TxtFwFilter" Width="180" Height="28" VerticalContentAlignment="Center"/>
              <Button x:Name="BtnFwLoad" Content="Load" Height="28" Margin="6,0,0,0" ToolTip="Load rules from Windows (optionally filtered by name)"/>
              <Button x:Name="BtnFwEnable" Content="Enable" Height="28" Margin="4,0,0,0" ToolTip="Enable the selected rule(s)"/>
              <Button x:Name="BtnFwDisable" Content="Disable" Height="28" Margin="4,0,0,0" ToolTip="Disable the selected rule(s)"/>
              <Button x:Name="BtnFwDelete" Content="Delete" Height="28" Margin="4,0,0,0" ToolTip="Delete the selected rule(s)"/>
              <Button x:Name="BtnFwAdvanced" Content="Advanced editor" Height="28" Margin="10,0,0,0" ToolTip="Full rule editor (ports, protocols, scopes) - opens wf.msc"/>
            </StackPanel>
            <ListView x:Name="LstFwRules" Height="300" Margin="0,10,0,0" SelectionMode="Extended">
                  <ListView.View>
                    <GridView>
                      <GridViewColumn Header="Name" Width="380" DisplayMemberBinding="{Binding Name}"/>
                      <GridViewColumn Header="Enabled" Width="80" DisplayMemberBinding="{Binding Enabled}"/>
                      <GridViewColumn Header="Direction" Width="90" DisplayMemberBinding="{Binding Direction}"/>
                      <GridViewColumn Header="Action" Width="80" DisplayMemberBinding="{Binding Action}"/>
                      <GridViewColumn Header="Profile" Width="140" DisplayMemberBinding="{Binding Profile}"/>
                    </GridView>
                  </ListView.View>
                </ListView>
                <TextBlock Text="Quick allow rule (program, by name and full path):" Margin="0,14,0,6"/>
                <StackPanel Orientation="Horizontal">
                  <TextBox x:Name="TxtFwNewName" Width="180" Height="28" VerticalContentAlignment="Center" ToolTip="Rule name"/>
                  <TextBox x:Name="TxtFwNewProgram" Width="330" Height="28" VerticalContentAlignment="Center" Margin="6,0,0,0" ToolTip="Program path"/>
                  <ComboBox x:Name="CboFwNewDir" Width="110" Height="28" Margin="6,0,0,0">
                    <ComboBoxItem Content="Inbound" IsSelected="True"/>
                    <ComboBoxItem Content="Outbound"/>
                  </ComboBox>
                  <Button x:Name="BtnFwAddRule" Content="Create allow rule" Height="28" Margin="6,0,0,0"/>
                </StackPanel>
          </StackPanel>
        </ScrollViewer>
      </TabItem>

      <TabItem Header="App &amp; browser control">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16,16,16,10" MaxWidth="950" HorizontalAlignment="Left">

            <TextBlock Text="Reputation-based protection" FontSize="24" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock Text="These settings protect your device from malicious or potentially unwanted apps, files, and websites."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,16"/>

            <TextBlock Text="Check apps and files" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,4"/>
            <TextBlock Text="Microsoft Defender SmartScreen helps protect your device by checking for unrecognized apps and files from the web."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <StackPanel Orientation="Horizontal">
              <ComboBox x:Name="CboSmartScreen" Width="230" Height="28" VerticalContentAlignment="Center">
                <ComboBoxItem Content="On (warn)"/>
                <ComboBoxItem Content="On (require admin approval)"/>
                <ComboBoxItem Content="Off"/>
              </ComboBox>
            </StackPanel>

            <TextBlock Text="SmartScreen for Microsoft Edge" FontSize="17" FontWeight="SemiBold" Margin="0,22,0,4"/>
            <TextBlock Text="Microsoft Defender SmartScreen helps protect your device from malicious sites and downloads."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <CheckBox x:Name="ChkEdgeSS" Style="{StaticResource ToggleSwitch}" Content=""/>

            <TextBlock Text="Potentially unwanted app blocking" FontSize="17" FontWeight="SemiBold" Margin="0,22,0,4"/>
            <TextBlock Text="Protect your device from low-reputation apps that might cause unexpected behaviors."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <CheckBox x:Name="ChkPuaBlock" Style="{StaticResource ToggleSwitch}" Content=""/>
            <CheckBox x:Name="ChkPuaApps" Content="Block apps" Margin="4,10,0,0"/>
            <CheckBox x:Name="ChkPuaDownloads" Content="Block downloads" Margin="4,6,0,0"/>

            <TextBlock Text="SmartScreen for Microsoft Store apps" FontSize="17" FontWeight="SemiBold" Margin="0,22,0,4"/>
            <TextBlock Text="Microsoft Defender SmartScreen protects your device by checking web content that Microsoft Store apps use."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <CheckBox x:Name="ChkStoreSS" Style="{StaticResource ToggleSwitch}" Content=""/>

            <TextBlock Margin="0,14,0,0">
              <Hyperlink x:Name="LnkProtHistory" Foreground="#4CC2FF">Protection history</Hyperlink>
            </TextBlock>

            <TextBlock Text="Exploit protection" FontSize="24" FontWeight="SemiBold" Margin="0,34,0,6"/>
            <TextBlock Text="See the Exploit protection settings for your system and programs. You can customize the settings you want."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,12"/>
            <TabControl x:Name="TabsExp" Background="Transparent" BorderThickness="0">
              <TabItem Header="System settings">
                <StackPanel Margin="0,12,0,0">
                  <UniformGrid Columns="2">
                    <StackPanel Margin="0,0,14,14">
                      <TextBlock Text="Control flow guard (CFG)" FontWeight="SemiBold"/>
                      <TextBlock Text="Ensures control flow integrity for indirect calls." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitCFG" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                    <StackPanel Margin="14,0,0,14">
                      <TextBlock Text="Data Execution Prevention (DEP)" FontWeight="SemiBold"/>
                      <TextBlock Text="Prevents code from being run from data-only memory pages." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitDEP" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                    <StackPanel Margin="0,0,14,14">
                      <TextBlock Text="Force randomization for images (Mandatory ASLR)" FontWeight="SemiBold"/>
                      <TextBlock Text="Force relocation of images not compiled with /DYNAMICBASE." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitMASLR" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                    <StackPanel Margin="14,0,0,14">
                      <TextBlock Text="Randomize memory allocations (Bottom-up ASLR)" FontWeight="SemiBold"/>
                      <TextBlock Text="Randomize locations for virtual memory allocations." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitBUASLR" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                    <StackPanel Margin="0,0,14,14">
                      <TextBlock Text="High-entropy ASLR" FontWeight="SemiBold"/>
                      <TextBlock Text="Increase variability when using Bottom-up ASLR." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitHEASLR" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                    <StackPanel Margin="14,0,0,14">
                      <TextBlock Text="Validate exception chains (SEHOP)" FontWeight="SemiBold"/>
                      <TextBlock Text="Ensures the integrity of an exception chain during dispatch." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitSEHOP" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                    <StackPanel Margin="0,0,14,14">
                      <TextBlock Text="Validate heap integrity" FontWeight="SemiBold"/>
                      <TextBlock Text="Terminates a process when heap corruption is detected." Foreground="#AAAAAA" FontSize="12" Margin="0,0,0,4"/>
                      <ComboBox x:Name="CboMitHeap" Width="260" Height="28" HorizontalAlignment="Left"/>
                    </StackPanel>
                  </UniformGrid>
                  <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                    <Button x:Name="BtnMitApply" Content="Apply system settings" Height="30"/>
                    <TextBlock Text="Changes apply system-wide. Some take effect for newly started programs." FontSize="11" Foreground="#888888" VerticalAlignment="Center" Margin="12,0,0,0"/>
                  </StackPanel>
                </StackPanel>
              </TabItem>
              <TabItem Header="Program settings">
                <StackPanel Margin="0,12,0,0">
                  <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                    <Button x:Name="BtnMitAddProg" Content="＋ Add program to customize" Height="30"/>
                    <Button x:Name="BtnMitRemoveProg" Content="Remove selected" Height="30" Margin="8,0,0,0"/>
                    <Button x:Name="BtnMitReloadProgs" Content="Reload" Height="30" Margin="8,0,0,0"/>
                  </StackPanel>
                  <ListView x:Name="LstMitProgs" Height="220">
                    <ListView.View>
                      <GridView>
                        <GridViewColumn Header="Program" Width="360" DisplayMemberBinding="{Binding Name}"/>
                        <GridViewColumn Header="System overrides" Width="140" DisplayMemberBinding="{Binding Overrides}"/>
                      </GridView>
                    </ListView.View>
                  </ListView>
                  <TextBlock x:Name="TxtPmitHint" Text="Select a program above to customize its mitigations. 'Use default' inherits the system setting."
                             FontSize="12" Foreground="#AAAAAA" Margin="0,12,0,0" TextWrapping="Wrap"/>
                  <StackPanel x:Name="PnlPmitEdit" Visibility="Collapsed">
                    <TextBlock x:Name="TxtPmitTitle" Text="" FontSize="15" FontWeight="SemiBold" Margin="0,10,0,8"/>
                    <UniformGrid Columns="2">
                      <StackPanel Margin="0,0,14,10">
                        <TextBlock Text="Control flow guard (CFG)" FontWeight="SemiBold" FontSize="12"/>
                        <ComboBox x:Name="CboPmitCFG" Width="240" Height="26" HorizontalAlignment="Left"/>
                        <TextBlock Text="Data Execution Prevention (DEP)" FontWeight="SemiBold" FontSize="12" Margin="0,10,0,0"/>
                        <ComboBox x:Name="CboPmitDEP" Width="240" Height="26" HorizontalAlignment="Left"/>
                        <TextBlock Text="Mandatory ASLR" FontWeight="SemiBold" FontSize="12" Margin="0,10,0,0"/>
                        <ComboBox x:Name="CboPmitMASLR" Width="240" Height="26" HorizontalAlignment="Left"/>
                        <TextBlock Text="Bottom-up ASLR" FontWeight="SemiBold" FontSize="12" Margin="0,10,0,0"/>
                        <ComboBox x:Name="CboPmitBUASLR" Width="240" Height="26" HorizontalAlignment="Left"/>
                      </StackPanel>
                      <StackPanel Margin="14,0,0,10">
                        <TextBlock Text="High-entropy ASLR" FontWeight="SemiBold" FontSize="12"/>
                        <ComboBox x:Name="CboPmitHEASLR" Width="240" Height="26" HorizontalAlignment="Left"/>
                        <TextBlock Text="Validate exception chains (SEHOP)" FontWeight="SemiBold" FontSize="12" Margin="0,10,0,0"/>
                        <ComboBox x:Name="CboPmitSEHOP" Width="240" Height="26" HorizontalAlignment="Left"/>
                        <TextBlock Text="Validate heap integrity" FontWeight="SemiBold" FontSize="12" Margin="0,10,0,0"/>
                        <ComboBox x:Name="CboPmitHeap" Width="240" Height="26" HorizontalAlignment="Left"/>
                        <Button x:Name="BtnPmitApply" Content="Apply to this program" Height="28" Margin="0,14,0,0" HorizontalAlignment="Left"/>
                      </StackPanel>
                    </UniformGrid>
                  </StackPanel>
                  <TextBlock Text="Program entries customize mitigations for individual executables (stored in Image File Execution Options)."
                             FontSize="11" Foreground="#888888" Margin="0,10,0,0" TextWrapping="Wrap"/>
                </StackPanel>
              </TabItem>
            </TabControl>

          </StackPanel>
        </ScrollViewer>
      </TabItem>

      <TabItem Header="Device security">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="16,16,16,10" MaxWidth="900" HorizontalAlignment="Left">
            <TextBlock Text="Core isolation" FontSize="24" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock Text="Security features available on your device that use virtualization-based security."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,16"/>

            <TextBlock Text="Memory integrity" FontSize="17" FontWeight="SemiBold" Margin="0,0,0,4"/>
            <TextBlock Text="Prevents attacks from inserting malicious code into high-security processes."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <StackPanel Orientation="Horizontal">
              <CheckBox x:Name="ChkHvci" Style="{StaticResource ToggleSwitch}" Content=""/>
              <TextBlock x:Name="TxtHvci" Text="" Foreground="#E8B84C" VerticalAlignment="Center" Margin="14,0,0,0" TextWrapping="Wrap"/>
            </StackPanel>

            <TextBlock Text="Microsoft vulnerable driver blocklist" FontSize="17" FontWeight="SemiBold" Margin="0,24,0,4"/>
            <TextBlock Text="Helps prevent attacks from loading drivers known to have vulnerabilities."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <StackPanel Orientation="Horizontal">
              <CheckBox x:Name="ChkDrvBlocklist" Style="{StaticResource ToggleSwitch}" Content=""/>
              <TextBlock x:Name="TxtBlkNote" Text="" Foreground="#E8B84C" VerticalAlignment="Center" Margin="14,0,0,0" TextWrapping="Wrap"/>
            </StackPanel>

            <TextBlock Text="Credential Guard" FontSize="17" FontWeight="SemiBold" Margin="0,24,0,4"/>
            <TextBlock x:Name="TxtVbs" Text="Virtualization-based security: ..." Foreground="#9A9A9A" TextWrapping="Wrap" Margin="0,0,0,6"/>
            <TextBlock x:Name="TxtCredGuard" Text="..." Foreground="#CCCCCC" TextWrapping="Wrap"/>

            <TextBlock Text="Secure boot" FontSize="24" FontWeight="SemiBold" Margin="0,28,0,6"/>
            <TextBlock x:Name="TxtSecureBoot" Text="..." Foreground="#CCCCCC" TextWrapping="Wrap" Margin="0,0,0,18"/>

            <TextBlock Text="Security processor" FontSize="24" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <TextBlock Text="Hardware that helps provide extra protection when your device starts up."
                       Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,0,0,10"/>
            <TextBlock x:Name="TxtTpm" Text="..." Foreground="#CCCCCC" TextWrapping="Wrap"/>
          </StackPanel>
        </ScrollViewer>
      </TabItem>
    </TabControl>

    <!-- log -->
    <GroupBox Grid.Row="2" Header="Activity log" Margin="10,2,10,4">
      <TextBox x:Name="TxtLog" IsReadOnly="True" FontFamily="Consolas" FontSize="11"
               VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"
               TextWrapping="Wrap" Background="#1A1A1A" Foreground="#C8C8C8"/>
    </GroupBox>
  </Grid>
</Window>
'@

# ============================================================================
#  Load UI + infrastructure
# ============================================================================
$window = [Windows.Markup.XamlReader]::Parse($xamlText)
$sync = [hashtable]::Synchronized(@{})
$sync.Jobs = @{}
$sync.Results = @{}
$sync.C = @{}
$sync.ScanStarted = $null

# name every control we wired in XAML
$controlNames = @(
 'WrapHomeCards','HomeAVCard','HomeAVDot','HomeAVStat','HomeAVD1','HomeAVD2','HomeAVD3',
 'HomeFWCard','HomeFWDot','HomeFWStat','HomeFWD1','HomeFWD2','HomeFWD3',
 'HomeABCard','HomeABDot','HomeABStat','HomeABD1','HomeABD2','HomeABD3',
 'HomeDevCard','HomeDevDot','HomeDevStat','HomeDevD1','HomeDevD2','HomeDevD3',
 'BtnOpenSettings','BtnOpenRecovery',
 'BtnQuickScan','BtnFullScan','BtnCustomScan','BtnOfflineScan','BtnUpdateSigs','TxtScanStatus',
 'PrgScan','StaDotRT','StaRT','StaDotTamper','StaTamper','StaDotBeh','StaBeh','StaEngine','StaSigs','StaSigUpd','StaQuick','StaFull','ChkTamper','TxtTamperNote','BtnLoadThreats','BtnRemoveSelected','BtnRemoveThreats','LstThreats','ChkRealTime','ChkBehavior',
 'ChkPua','ChkCloud','ChkSample','ChkNetProt','ChkIOAV','ChkUsb','ChkArchive','CboExclType',
 'TxtExclValue','BtnExclAdd','BtnExclRemove','BtnExclReload','LstExclusions','CboCfaMode',
 'BtnCfaApply','BtnCfaAddFolder','BtnCfaRemoveFolder','LstCfaFolders','BtnCfaAddApp',
 'BtnCfaRemoveApp','LstCfaApps','CboSchedDay','TxtSchedTime','BtnSchedApply','TxtSchedCurrent',
 'ChkFwDomain','ChkFwPrivate','ChkFwPublic','ChkFwNotify','TxtFwFilter','BtnFwLoad',
 'TxtFwNetDomain','TxtFwNetPrivate','TxtFwNetPublic','ChkFwInDomain','ChkFwInPrivate','ChkFwInPublic',
 'LnkFwRestore','BtnFwAdvanced',
 'BtnFwEnable','BtnFwDisable','BtnFwDelete','LstFwRules','TxtFwNewName','TxtFwNewProgram',
 'CboFwNewDir','BtnFwAddRule','TabsAV',
 'CboSmartScreen','ChkEdgeSS','ChkPuaBlock','ChkPuaApps','ChkPuaDownloads','ChkStoreSS','LnkProtHistory',
 'TabsExp','CboMitCFG','CboMitDEP','CboMitMASLR','CboMitBUASLR','CboMitHEASLR','CboMitSEHOP','CboMitHeap',
 'BtnMitApply','BtnMitAddProg','BtnMitRemoveProg','BtnMitReloadProgs','LstMitProgs',
 'TxtPmitHint','PnlPmitEdit','TxtPmitTitle','BtnPmitApply',
 'CboPmitCFG','CboPmitDEP','CboPmitMASLR','CboPmitBUASLR','CboPmitHEASLR','CboPmitSEHOP','CboPmitHeap','TxtHvci','ChkHvci','TxtBlkNote','TxtCredGuard','ChkDrvBlocklist','TxtTpm','TxtSecureBoot','TxtVbs',
 'TxtLog','Tabs')

foreach ($n in $controlNames) { $sync.C[$n] = $window.FindName($n) }

# --- persisted settings (window size/position + column widths) ---------------
$settingsPath = Join-Path $PSScriptRoot 'DefenderUI.settings.json'
$settings = $null
try { if (Test-Path $settingsPath) { $settings = Get-Content $settingsPath -Raw | ConvertFrom-Json } } catch { $settings = $null }
if ($settings -and $settings.window) {
    try {
        if ($settings.window.w) { $window.Width  = [Math]::Min([double]$settings.window.w, [System.Windows.SystemParameters]::WorkArea.Width) }
        if ($settings.window.h) { $window.Height = [Math]::Min([double]$settings.window.h, [System.Windows.SystemParameters]::WorkArea.Height) }
        if ($settings.window.state -eq 'Maximized') { $window.WindowState = 'Maximized' }
        else {
            if ($settings.window.x -and $settings.window.y) {
                $vx = [double]$settings.window.x; $vy = [double]$settings.window.y
                $sw = [System.Windows.SystemParameters]::VirtualScreenWidth; $sh = [System.Windows.SystemParameters]::VirtualScreenHeight
                if ($vx -ge -100 -and $vx -lt $sw - 100) { $window.Left = $vx }
                if ($vy -ge -20 -and $vy -lt $sh - 100) { $window.Top  = $vy }
            }
        }
    } catch {}
}
if ($settings -and $settings.columns) {
    try {
        foreach ($prop in $settings.columns.PSObject.Properties) {
            $parts = $prop.Name.Split('.')
            $lst = $sync.C[$parts[0]]
            if ($lst -and $lst.View -and [int]$parts[1] -lt $lst.View.Columns.Count) {
                $lst.View.Columns[[int]$parts[1]].Width = [double]$prop.Value
            }
        }
    } catch {}
}
$window.Add_Closing({
    try {
        $cols = @{}
        foreach ($n in $controlNames) {
            $c = $sync.C[$n]
            if ($c -is [System.Windows.Controls.ListView] -and $c.View -is [System.Windows.Controls.GridView]) {
                for ($i = 0; $i -lt $c.View.Columns.Count; $i++) { $cols["$n.$i"] = [double]$c.View.Columns[$i].Width }
            }
        }
        # if closed while maximized, remember the pre-maximized (restore) bounds instead
        $wx = $window.Left; $wy = $window.Top; $ww = $window.ActualWidth; $wh = $window.ActualHeight
        if ($window.WindowState -eq 'Maximized' -and $window.RestoreBounds -ne [System.Windows.Rect]::Empty) {
            $wx = $window.RestoreBounds.Left; $wy = $window.RestoreBounds.Top
            $ww = $window.RestoreBounds.Width; $wh = $window.RestoreBounds.Height
        }
        @{
            window = @{ w = $ww; h = $wh; x = $wx; y = $wy; state = [string]$window.WindowState }
            columns = $cols
        } | ConvertTo-Json -Depth 4 | Out-File $settingsPath -Encoding UTF8
    } catch {}
})

function Write-UILog {
    param([string]$msg, [string]$color = '#C8C8C8')
    $t = $sync.C['TxtLog']
    if ($null -eq $t) { return }
    $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg)
    $t.AppendText($line + [Environment]::NewLine)
    $t.ScrollToEnd()
}

# --- background job runner ---------------------------------------------------
function Start-BG {
    param([string]$name, [scriptblock]$sb, $jobArgs = @())
    if ($sync.Jobs.ContainsKey($name) -and -not $sync.Jobs[$name].H.IsCompleted) { return }
    # remember when the user last changed a setting, so stale state reads can be discarded
    if ($name -match '^(regwrite|setpref|fwprof|mitapply|mitprog|rmthreat)') { $sync.LastStateWrite = Get-Date }
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'; $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($sb.ToString())
    foreach ($a in $jobArgs) { [void]$ps.AddArgument($a) }
    $h = $ps.BeginInvoke()
    $sync.Jobs[$name] = @{ PS = $ps; H = $h; RS = $rs; Started = (Get-Date) }
}

function Get-MpCmdPath {
    try {
        $d = Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform' -Directory -ErrorAction Stop |
             Sort-Object Name -Descending | Select-Object -First 1
        $p = Join-Path $d.FullName 'MpCmdRun.exe'
        if (Test-Path $p) { return $p }
    } catch {}
    return 'C:\Program Files\Windows Defender\MpCmdRun.exe'
}

# --- background scriptblocks -------------------------------------------------
$sbStatus = {
    try {
        $s = Get-MpComputerStatus -ErrorAction Stop
        [pscustomobject]@{
            ok = $true
            AntivirusEnabled = [bool]$s.AntivirusEnabled
            RealTimeProtectionEnabled = [bool]$s.RealTimeProtectionEnabled
            BehaviorMonitorDisabled = [bool]$s.BehaviorMonitorDisabled
            IsTamperProtected = [bool]$s.IsTamperProtected
            AMPVersion = $s.AMPVersion
            AntivirusSignatureVersion = $s.AntivirusSignatureVersion
            SigAgeDays = $s.AntivirusSignatureAge
            SigUpdated = $(if ($s.AntivirusSignatureLastUpdated) { $s.AntivirusSignatureLastUpdated.ToString('yyyy-MM-dd HH:mm') } else { 'unknown' })
            QuickScan = $(if ($s.QuickScanEndTime) { $s.QuickScanEndTime.ToString('yyyy-MM-dd HH:mm') } else { 'never' })
            FullScan = $(if ($s.FullScanEndTime) { $s.FullScanEndTime.ToString('yyyy-MM-dd HH:mm') } else { 'never' })
        } | ConvertTo-Json -Compress
    } catch { @{ ok = $false; err = $_.Exception.Message } | ConvertTo-Json -Compress }
}
$sbFw = {
    try {
        $profiles = Get-NetFirewallProfile -ErrorAction Stop |
            Select-Object Name,Enabled,NotifyOnListen,DefaultInboundAction | ConvertTo-Json -Compress
        $nets = Get-NetConnectionProfile -ErrorAction SilentlyContinue |
            Select-Object Name,NetworkCategory | ConvertTo-Json -Compress
        @{ profiles = $profiles; nets = $nets } | ConvertTo-Json -Compress
    } catch { @{ profiles = '[]'; nets = '[]'; err = $_.Exception.Message } | ConvertTo-Json -Compress }
}
$sbDevice = {
    $o = @{ tpm = $null; tpmErr = ''; sb = $null; sbErr = ''; vbsStatus = $null; vbsErr = ''
            hvciRunning = $false; regHvci = $null; regVbs = $null
            credGuardRunning = $null; credGuardConfigured = $null; regBlocklist = $null; edition = '' }
    try {
        $t = Get-Tpm -ErrorAction Stop
        $o.tpm = @{ present = [bool]$t.TpmPresent; ready = [bool]$t.TpmReady; enabled = [bool]$t.TpmEnabled }
    } catch { $o.tpmErr = $_.Exception.Message }
    try { $o.sb = [bool](Confirm-SecureBootUEFI -ErrorAction Stop) }
    catch {
        $o.sbErr = $_.Exception.Message
        try { $o.sb = [bool]((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop).UEFISecureBootEnabled) }
        catch { $o.sbErr += ' | registry: ' + $_.Exception.Message }
    }
    try {
        $g = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace 'root\Microsoft\Windows\DeviceGuard' -ErrorAction Stop
        $o.vbsStatus = $g.VirtualizationBasedSecurityStatus
        if ($g.SecurityServicesRunning) { $o.hvciRunning = ($g.SecurityServicesRunning -contains 2) }
        if ($g.SecurityServicesRunning)   { $o.credGuardRunning   = ($g.SecurityServicesRunning -contains 1) }
        if ($g.SecurityServicesConfigured) { $o.credGuardConfigured = ($g.SecurityServicesConfigured -contains 1) }
    } catch { $o.vbsErr = $_.Exception.Message }
    try { $o.regVbs = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' -ErrorAction Stop).EnableVirtualizationBasedSecurity } catch {}
    try { $o.regHvci = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -ErrorAction Stop).Enabled } catch { $o.regHvci = 0 }
    try { $o.regBlocklist = [int](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config' -ErrorAction Stop).VulnerableDriverBlocklistEnable } catch { $o.regBlocklist = $null }
    # ProductName in the registry lies ("Windows 10 Home" even on Win11) - use the CIM caption
    try {
        $cap = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption
        $o.edition = ([string]$cap) -replace '^Microsoft ', ''
    } catch { $o.edition = '' }
    if (-not $o.edition) {
        try { $o.edition = [string](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).ProductName } catch { $o.edition = '' }
    }
    $o | ConvertTo-Json -Compress
}
$sbThreats = {
    $out = @()
    try {
        $names = @{}
        try { Get-MpThreat -ErrorAction Stop | ForEach-Object { $names[[uint32]$_.ThreatID] = $_ } } catch {}
        Get-MpThreatDetection -ErrorAction Stop | Sort-Object InitialDetectionTime -Descending | Select-Object -First 60 | ForEach-Object {
            $tid = [uint32]$_.ThreatID
            $t = $null; if ($names.ContainsKey($tid)) { $t = $names[$tid] }
            $sev = if ($t) { $t.SeverityID } else { 1 }
            $sevName = switch ($sev) { 1 {'Low'} 2 {'Moderate'} 4 {'High'} 5 {'Severe'} default {"ID $sev"} }
            $st = if ($t) { $t.ThreatStatusID } else { 0 }
            $stName = switch ($st) { 1 {'Unknown'} 2 {'Detected'} 3 {'Cleaned'} 4 {'Quarantined'} 5 {'Removed'} 6 {'Active'} default {"ID $st"} }
            $out += [pscustomobject]@{
                Time = $_.InitialDetectionTime.ToString('yyyy-MM-dd HH:mm')
                Name = if ($t) { $t.ThreatName } else { "ThreatID $tid" }
                Severity = $sevName
                Status = $stName
                Resource = ($_.Resources | Select-Object -First 1)
                ThreatID = $tid
            }
        }
    } catch { $out += [pscustomobject]@{ Time=''; Name="error: $($_.Exception.Message)"; Severity=''; Status=''; Resource='' } }
    $out
}
$sbExclusions = {
    $out = @()
    try {
        $p = Get-MpPreference -ErrorAction Stop
        foreach ($v in @($p.ExclusionPath))            { if ($v) { $out += [pscustomobject]@{ Type='Path'; Value=$v } } }
        foreach ($v in @($p.ExclusionExtension))       { if ($v) { $out += [pscustomobject]@{ Type='Extension'; Value=$v } } }
        foreach ($v in @($p.ExclusionProcess))         { if ($v) { $out += [pscustomobject]@{ Type='Process'; Value=$v } } }
        foreach ($v in @($p.ExclusionIpAddress))       { if ($v) { $out += [pscustomobject]@{ Type='IP'; Value=$v } } }
    } catch { $out += [pscustomobject]@{ Type='error'; Value=$_.Exception.Message } }
    $out
}
$sbCfa = {
    $out = @{ mode = 0; folders = @(); apps = @(); err = $null }
    try {
        $p = Get-MpPreference -ErrorAction Stop
        $out.mode = [int]$p.EnableControlledFolderAccess
        $out.folders = @($p.ControlledFolderAccessProtectedFolders)
        $out.apps = @($p.ControlledFolderAccessAllowedApplications)
    } catch { $out.err = $_.Exception.Message }
    $out | ConvertTo-Json -Compress
}
$sbSmart = {
    $o = @{ explorer = ''; edge = $null; pua = $null; puaDl = $null; store = ''; exploit = ''; err = '' }
    try {
        $k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' -ErrorAction Stop
        $o.explorer = [string]$k.SmartScreenEnabled
    } catch { $o.err = 'explorer key: ' + $_.Exception.Message }
    # SmartScreen for (legacy) Microsoft Edge
    try {
        $ek = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppContainer\Storage\microsoft.microsoftedge_8wekyb3d8bbwe\MicrosoftEdge\PhishingFilter'
        $v = (Get-ItemProperty $ek -ErrorAction Stop).EnabledV9
        $o.edge = $(if ($null -eq $v) { 'on(default)' } elseif ([int]$v -eq 1) { 'on' } else { 'off' })
    } catch { $o.edge = 'on(default)' }
    # PUA blocking (Defender) + block downloads (Edge)
    try { $o.pua = [int](Get-MpPreference -ErrorAction Stop).PUAProtection } catch { $o.pua = $null }
    try {
        $v = (Get-ItemProperty 'HKCU:\Software\Microsoft\Edge' -Name SmartScreenPuaEnabled -ErrorAction Stop).SmartScreenPuaEnabled
        $o.puaDl = $(if ($null -eq $v) { 'on(default)' } elseif ([int]$v -eq 1) { 'on' } else { 'off' })
    } catch { $o.puaDl = 'on(default)' }
    # SmartScreen for Store apps
    try {
        $v = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name ShellSmartScreenLevel -ErrorAction Stop).ShellSmartScreenLevel
        $o.store = $(if ([string]$v) { [string]$v } else { 'on(default)' })
    } catch { $o.store = 'on(default)' }
    # exploit protection system summary (for the home card) + per-mitigation states
    try {
        if (-not (Get-Command Get-ProcessMitigation -ErrorAction SilentlyContinue)) {
            $o.exploit = 'Get-ProcessMitigation cmdlet not available in this session.'
        } else {
            $m = Get-ProcessMitigation -System -ErrorAction Stop
            $dep = try { $m.DEP.Enable } catch { 'n/a' }
            $aslr = try { $m.ASLR.ForceRelocateImages } catch { 'n/a' }
            $cfg = try { $m.CFG.Enable } catch { 'n/a' }
            $o.exploit = "DEP: $dep  |  ForceASLR: $aslr  |  CFG: $cfg  (defaults unless overridden)"
            $o.mit = @{
                CFG                 = [string]$m.Cfg.Enable
                DEP                 = [string]$m.Dep.Enable
                ForceRelocateImages = [string]$m.Aslr.ForceRelocateImages
                BottomUp            = [string]$m.Aslr.BottomUp
                HighEntropy         = [string]$m.Aslr.HighEntropy
                SEHOP               = [string]$m.Sehop.Enable
                TerminateOnError    = [string]$m.Heap.TerminateOnError
            }
        }
    } catch { $o.exploit = "Get-ProcessMitigation failed: $($_.Exception.Message)" }
    $o | ConvertTo-Json -Compress
}
$sbMitProgs = {
    $out = @()
    try {
        $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
        Get-ChildItem $ifeo -ErrorAction Stop | ForEach-Object {
            $hasMit = ($null -ne $_.GetValue('MitigationOptions')) -or ($null -ne $_.GetValue('MitigationAuditOptions'))
            if ($hasMit) {
                $out += [pscustomobject]@{ Name = $_.PSChildName; Overrides = 'customized' }
            }
        }
        # also include entries the Defender engine knows about
        try {
            Get-ProcessMitigation -Registry -ErrorAction Stop | ForEach-Object {
                $n = "$($_.ProcessName)"
                if ($n -and -not ($out | Where-Object { $_.Name -eq $n })) { $out += [pscustomobject]@{ Name = $n; Overrides = 'customized' } }
            }
        } catch {}
        if ($out.Count -eq 0) { $out += [pscustomobject]@{ Name = '(no programs customized - all use system settings)'; Overrides = '' } }
    } catch { $out += [pscustomobject]@{ Name = "error: $($_.Exception.Message)"; Overrides = '' } }
    $out
}
# ============================================================================
#  UI refresh + tile updates
# ============================================================================
function Set-Dot {
    param($name, $color)
    $d = $sync.C[$name]
    if ($d) { $d.Fill = [System.Windows.Media.Brushes]::$color }
}

function FromJson($x) {
    if ($null -eq $x) { return $null }
    # unwrap single-element collections (runspace output wraps scalars)
    if ($x -isnot [string] -and @($x).Count -eq 1) { $x = @($x)[0] }
    if ($x -is [string]) { try { return ($x | ConvertFrom-Json) } catch { return $x } }
    return $x
}

function Update-StatusView {
    # antivirus
    $r = FromJson $sync.Results['status']
    if ($r) {
        $s = $r
        function SetSta($dot, $ok, $tb, $txt) {
            if ($dot -and $sync.C[$dot]) { $sync.C[$dot].Fill = if ($ok) { [System.Windows.Media.Brushes]::Green } elseif ($ok -eq $false) { [System.Windows.Media.Brushes]::Red } else { [System.Windows.Media.Brushes]::Orange } }
            if ($tb -and $sync.C[$tb]) { $sync.C[$tb].Text = [string]$txt }
        }
        SetSta 'StaDotRT' ($s.RealTimeProtectionEnabled -eq $true) 'StaRT'  $(if ($s.RealTimeProtectionEnabled) { 'On' } else { 'OFF' })
        SetSta $null $null 'StaEngine' $(if ($s.AMPVersion) { $s.AMPVersion } else { '(not reported)' })
        SetSta $null $null 'StaSigs'   $(if ($s.AntivirusSignatureVersion) { $s.AntivirusSignatureVersion } else { '(not reported)' })
        SetSta $null $null 'StaSigUpd' $(if ($s.SigUpdated) { $s.SigUpdated } else { 'unknown' })
        SetSta $null $null 'StaQuick'  $(if ($s.QuickScan) { $s.QuickScan } else { 'never' })
        SetSta $null $null 'StaFull'   $(if ($s.FullScan) { $s.FullScan } else { 'never' })
        $behOn = ($s.BehaviorMonitorDisabled -ne $true)
        SetSta 'StaDotBeh' $behOn 'StaBeh' $(if ($behOn) { 'On' } else { 'OFF' })
        SetSta 'StaDotTamper' ($s.IsTamperProtected -eq $true) 'StaTamper' $(if ($s.IsTamperProtected) { 'On' } else { 'Off' })
        $sync.C['ChkTamper'].IsChecked = ($s.IsTamperProtected -eq $true)
        $sync.C['TxtTamperNote'].Text = if ($s.IsTamperProtected) { 'On - settings are protected' } else { 'Off - settings can be changed by apps and malware' }
    }
    # firewall
    $fw = FromJson $sync.Results['fw']
    if ($fw) {
        $profList = @(FromJson $fw.profiles)
        $nets = @(FromJson $fw.nets)
        function FwOn($v) { ([int]$v -eq 1) -or ("$v" -eq 'True') }
        $on = @($profList | Where-Object { FwOn $_.Enabled }).Count
        foreach ($p in $profList) {
            $enabled = FwOn $p.Enabled
            $netNames = @($nets | Where-Object { "$($_.NetworkCategory)" -eq "$($p.Name)" } | ForEach-Object { $_.Name })
            $netTxt = if ($netNames.Count -gt 0) { "Active: $($netNames -join ', ')" } else { '' }
            $inbound = $(if ("$($p.DefaultInboundAction)" -eq '1' -or "$($p.DefaultInboundAction)" -eq 'Block') { $true } else { $false })
            switch ($p.Name) {
                'Domain' {
                    $sync.C['ChkFwDomain'].IsChecked  = $enabled
                    $sync.C['TxtFwNetDomain'].Text    = $netTxt
                    $sync.C['ChkFwInDomain'].IsChecked  = $inbound
                }
                'Private' {
                    $sync.C['ChkFwPrivate'].IsChecked = $enabled
                    $sync.C['TxtFwNetPrivate'].Text   = $netTxt
                    $sync.C['ChkFwInPrivate'].IsChecked = $inbound
                }
                'Public' {
                    $sync.C['ChkFwPublic'].IsChecked  = $enabled
                    $sync.C['TxtFwNetPublic'].Text    = $netTxt
                    $sync.C['ChkFwInPublic'].IsChecked  = $inbound
                }
            }
        }
        $notifyOn = @($profList | Where-Object { FwOn $_.NotifyOnListen }).Count
        $sync.C['ChkFwNotify'].IsChecked = ($notifyOn -gt 0)
    }
    # app & browser
    $sm = FromJson $sync.Results['smart']
    if ($sm) {
        $ssVal = if ($sm.explorer) { $sm.explorer } else { 'Warn' }
        $ssCombo = $sync.C['CboSmartScreen']
        $idx = 0
        switch ($ssVal) { 'Warn' { $idx = 0 } 'RequireAdmin' { $idx = 1 } 'Off' { $idx = 2 } }
        try {
            $sync.NoSmartApply = $true
            $ssCombo.SelectedIndex = $idx
            $sync.C['ChkEdgeSS'].IsChecked      = ($sm.edge -ne 'off')
            $sync.C['ChkPuaBlock'].IsChecked    = ([int]$sm.pua -ge 1)
            $sync.C['ChkPuaApps'].IsChecked     = ([int]$sm.pua -ge 1)
            $sync.C['ChkPuaDownloads'].IsChecked= ($sm.puaDl -ne 'off')
            $sync.C['ChkStoreSS'].IsChecked     = ($sm.store -ne 'Off')
            # sync mitigation dropdown states (suppress the immediate-apply handler)
            if ($sm.mit) {
                foreach ($md in $mitDefs) {
                    $v = [string]$sm.mit.($md.token)
                    $mIdx = switch ($v) { 'ON' {1} 'OFF' {2} default {0} }
                    if ($sync.C[$md.cbo]) { $sync.C[$md.cbo].SelectedIndex = $mIdx }
                }
            }
        } finally {
            $sync.NoSmartApply = $false
        }
    }
    # device
    $dv = FromJson $sync.Results['device']
    if ($dv) {
        $sbTxt = if ($null -ne $dv.sb) { $(if ($dv.sb) { 'on' } else { 'off' }) } else { 'unknown' }
        $hvci = if ($dv.hvciRunning) { 'running' } else { 'not running' }
        $sync.C['TxtHvci'].Text = if ($dv.hvciRunning) { '' }
            elseif ([int]$dv.regHvci -eq 1) { 'Restart to finish turning on' }
            else { '' }
        $sync.C['TxtBlkNote'].Text = ''
        $sync.C['ChkHvci'].IsChecked = ([int]$dv.regHvci -eq 1)
        $vbsDesc = switch ("$($dv.vbsStatus)") {
            '0' { 'not enabled' }
            '1' { 'enabled, not running' }
            '2' { 'running' }
            default { if ("$($dv.regVbs)" -eq '1') { 'enabled (status unavailable)' } else { 'not running' } }
        }
        $cg = if ($dv.credGuardRunning) { 'running' } elseif ($dv.credGuardConfigured) { 'configured but not running' } else { 'not configured' }
        $homeEdition = ("$($dv.edition)" -match 'Home')
        $sync.C['TxtCredGuard'].Text = if ($dv.credGuardRunning) {
            'Credential Guard is running.'
        } elseif ($dv.credGuardConfigured) {
            'Credential Guard is configured but not running.'
        } elseif ($homeEdition) {
            "Credential Guard is not configured (not available on $($dv.edition))."
        } else {
            'Credential Guard is not configured.'
        }
        if ($null -ne $dv.regBlocklist) { $sync.C['ChkDrvBlocklist'].IsChecked = ([int]$dv.regBlocklist -eq 1) }
        else { $sync.C['TxtCredGuard'].Text += ' Driver blocklist state unreadable.' }
        if ($dv.tpm) {
            $sync.C['TxtTpm'].Text = if ($dv.tpm.present -and $dv.tpm.ready) {
                'Security processor (TPM) is present and ready.'
            } else {
                "Security processor (TPM): present=$($dv.tpm.present), ready=$($dv.tpm.ready), enabled=$($dv.tpm.enabled)."
            }
        } elseif ($dv.tpmErr) {
            $sync.C['TxtTpm'].Text = "Security processor (TPM) could not be read ($($dv.tpmErr))."
        } else {
            $sync.C['TxtTpm'].Text = 'No security processor (TPM) was found on this device.'
        }
        if ($null -ne $dv.sb) {
            $sync.C['TxtSecureBoot'].Text = if ($dv.sb) {
                'Secure boot is on, preventing malicious software from loading when your device starts up.'
            } else {
                'Secure boot is off. Malicious software could load when your device starts up.'
            }
        } else {
            $sync.C['TxtSecureBoot'].Text = "Secure boot state could not be read ($($dv.sbErr))."
        }
        $vbsTxt = switch ("$($dv.vbsStatus)") {
            '0' {'off'}
            '1' {'enabled, not running'}
            '2' {
                if ($dv.credGuardRunning -or $dv.credGuardConfigured) { 'running' }
                else { 'running, but no security services are currently using it' }
            }
            default { if ($dv.vbsErr) { "unknown ($($dv.vbsErr))" } elseif ("$($dv.regVbs)" -eq '1') { 'enabled in registry (status unavailable)' } else { 'unknown' } }
        }
        $sync.C['TxtVbs'].Text = "Virtualization-based security is $vbsTxt."
    }
    # home cards - "Security at a glance" style: status line + key facts
    function SetCard($prefix, $ok, $stat, $d1, $d2, $d3) {
        $d = $sync.C["${prefix}Dot"]
        if ($d) { $d.Fill = if ($ok) { [System.Windows.Media.Brushes]::Green } elseif ($ok -eq $false) { [System.Windows.Media.Brushes]::Red } else { [System.Windows.Media.Brushes]::Orange } }
        $st = $sync.C["${prefix}Stat"]
        if ($st) {
            $st.Text = [string]$stat
            $st.Foreground = if ($ok -eq $true) { [System.Windows.Media.BrushConverter]::new().ConvertFromString('#7FD68A') }
                             elseif ($ok -eq $false) { [System.Windows.Media.BrushConverter]::new().ConvertFromString('#FF6B68') }
                             else { [System.Windows.Media.BrushConverter]::new().ConvertFromString('#E8B84C') }
        }
        foreach ($t in @(@($d1, 'D1'), @($d2, 'D2'), @($d3, 'D3'))) {
            if ([string]::IsNullOrEmpty([string]$t[0])) { if ($sync.C["${prefix}$($t[1])"]) { $sync.C["${prefix}$($t[1])"].Text = '' }; continue }
            $tb = $sync.C["${prefix}$($t[1])"]
            if ($tb) { $tb.Text = [string]$t[0] }
        }
    }
    try {
        $s = FromJson $sync.Results['status']
        $nTh = @(FromJson $sync.Results['threats'])
        $nActive = @($nTh | Where-Object { $_.Status -eq 'Active' }).Count
        if ($nActive -gt 0) {
            SetCard 'HomeAV' $false "$nActive active threat(s) - action needed" 'See the Virus & threat protection tab for details and removal.'
        } elseif ($s -and -not $s.RealTimeProtectionEnabled) {
            SetCard 'HomeAV' $false 'Real-time protection is off' 'Turn it back on in the Virus & threat protection settings.'
        } else {
            SetCard 'HomeAV' $true 'No action needed.'
        }
        if ($s) {
            $sigTxt = if ($s.AntivirusSignatureVersion) { "Definitions $($s.AntivirusSignatureVersion), updated $($s.SigUpdated)" } else { 'Definitions not reported' }
            $d = $sync.C['HomeAVD1']; if ($d) { $d.Text = "Real-time protection: $(if ($s.RealTimeProtectionEnabled) { 'On' } else { 'OFF' })  |  Tamper protection: $(if ($s.IsTamperProtected) { 'On' } else { 'Off' })" }
            $d = $sync.C['HomeAVD2']; if ($d) { $d.Text = $sigTxt }
            $d = $sync.C['HomeAVD3']; if ($d) { $d.Text = if ($nTh.Count -gt 0) { "$($nTh.Count) detection(s) on record" } else { 'No detections on record' } }
        }

        $fwr = FromJson $sync.Results['fw']
        if ($fwr) {
            $profList = @(FromJson $fwr.profiles)
            $nets = @(FromJson $fwr.nets)
            function FwOn2($v) { ([int]$v -eq 1) -or ("$v" -eq 'True') }
            $on = @($profList | Where-Object { FwOn2 $_.Enabled }).Count
            $offNames = @($profList | Where-Object { -not (FwOn2 $_.Enabled) } | ForEach-Object { $_.Name })
            if ($offNames.Count -gt 0) {
                SetCard 'HomeFW' $false "Firewall off for: $($offNames -join ', ')" 'Turn it back on in Firewall & network.'
            } else {
                SetCard 'HomeFW' $true 'No action needed.'
            }
            $d = $sync.C['HomeFWD1']; if ($d) { $d.Text = "$on of 3 firewall profiles on" }
            $d = $sync.C['HomeFWD2']
            if ($d) {
                $netTxt = ($nets | ForEach-Object { "$($_.Name) ($($_.NetworkCategory))" }) -join '  |  '
                $d.Text = if ($netTxt) { "Active networks: $netTxt" } else { 'No networks currently connected' }
            }
            $d = $sync.C['HomeFWD3']; if ($d) { $d.Text = '' }
        }

        $sm = FromJson $sync.Results['smart']
        if ($sm) {
            $ssVal = if ($sm.explorer) { $sm.explorer } else { 'Warn' }
            $puaOn = ([int]$sm.pua -ge 1)
            $issues = @()
            if ($ssVal -eq 'Off') { $issues += 'Check apps and files (SmartScreen) is off' }
            if (-not $puaOn) { $issues += 'PUA blocking is off' }
            if ($issues.Count -gt 0) { SetCard 'HomeAB' $false ($issues -join ' · ') }
            else { SetCard 'HomeAB' $true 'No action needed.' }
            $ssTxt = switch ($ssVal) { 'Warn' { 'On (warn)' } 'RequireAdmin' { 'On (require admin)' } 'Off' { 'OFF' } default { $ssVal } }
            $edgeTxt = $(if ($sm.edge -eq 'off') { 'OFF' } else { 'On' })
            $storeTxt = $(if ($sm.store -eq 'Off') { 'OFF' } else { 'On' })
            $ovr = 0
            if ($sm.mit) { $ovr = @($sm.mit.PSObject.Properties | Where-Object { $_.Value -ne 'NOTSET' }).Count }
            $d = $sync.C['HomeABD1']; if ($d) { $d.Text = "Check apps and files: $ssTxt  |  PUA blocking: $(if ($puaOn) { 'On' } else { 'OFF' })" }
            $d = $sync.C['HomeABD2']; if ($d) { $d.Text = "Edge SmartScreen: $edgeTxt  |  Store SmartScreen: $storeTxt" }
            $d = $sync.C['HomeABD3']; if ($d) { $d.Text = "Exploit protection: $(if ($ovr -gt 0) { "$ovr override(s) from defaults" } else { 'recommended defaults' })" }
        }

        $dvv = FromJson $sync.Results['device']
        if ($dvv) {
            $sbTxt = if ($null -ne $dvv.sb) { $(if ($dvv.sb) { 'On' } else { 'Off' }) } else { 'Unknown' }
            $hvciTxt = if ($dvv.hvciRunning) { 'On' } elseif ("$($dvv.regHvci)" -eq '1') { 'On (pending restart)' } else { 'Off' }
            $tpmTxt = if ($dvv.tpm -and $dvv.tpm.present -and $dvv.tpm.ready) { 'TPM present and ready' } elseif ($dvv.tpm -and $dvv.tpm.present) { 'TPM present but not ready' } else { 'TPM not detected' }
            $cgTxt = if ($dvv.credGuardRunning) { 'Credential Guard running' } else { 'Credential Guard not configured' }
            if ($sbTxt -eq 'Off') { SetCard 'HomeDev' $false 'Secure boot is off' }
            elseif ($sbTxt -eq 'Unknown') { SetCard 'HomeDev' $null 'Secure boot state unknown' }
            else { SetCard 'HomeDev' $true 'No action needed.' }
            $d = $sync.C['HomeDevD1']; if ($d) { $d.Text = "Memory integrity: $hvciTxt  |  Secure Boot: $sbTxt" }
            $d = $sync.C['HomeDevD2']; if ($d) { $d.Text = $tpmTxt }
            $d = $sync.C['HomeDevD3']; if ($d) { $d.Text = $cgTxt }
        }
    } catch {}
}

function Update-Exclusions {
    $r = FromJson $sync.Results['exclusions']
    if ($null -eq $r) { return }
    $lst = $sync.C['LstExclusions']
    $keep = @($lst.SelectedItems | ForEach-Object { "$($_.Type)|$($_.Value)" })
    $lst.ItemsSource = @($r)
    # restore selection that a refresh would otherwise wipe
    if ($keep.Count -gt 0) {
        for ($i = 0; $i -lt $lst.Items.Count; $i++) {
            $it = $lst.Items[$i]
            if ($keep -contains "$($it.Type)|$($it.Value)") { $lst.SelectedItems.Add($it) | Out-Null }
        }
    }
}

function Update-Cfa {
    $p = FromJson $sync.Results['cfa']
    if ($null -eq $p) { return }
    $sync.C['LstCfaFolders'].ItemsSource = @($p.folders | Where-Object { $_ })
    $sync.C['LstCfaApps'].ItemsSource = @($p.apps | Where-Object { $_ })
    $modeIdx = switch ([int]$p.mode) { 1 {1} 2 {2} default {0} }
    $sync.C['CboCfaMode'].SelectedIndex = $modeIdx
}

# --- job polling timer -------------------------------------------------------
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(400)

$lastAuto = Get-Date
$timer.Add_Tick({
    try {
        # collect completed jobs
        $done = @()
        foreach ($name in @($sync.Jobs.Keys)) {
            $j = $sync.Jobs[$name]
            if ($j.H.IsCompleted) { $done += $name }
        }
        foreach ($name in $done) {
            $j = $sync.Jobs[$name]
            $started = $j.Started
            try {
                $out = $j.PS.EndInvoke($j.H)
                if ($j.PS.Streams.Error.Count -gt 0) {
                    foreach ($e in $j.PS.Streams.Error) { Write-UILog "[$name] ERROR: $($e.Exception.Message)" '#FF8888' }
                }
            } catch { Write-UILog "[$name] job error: $($_.Exception.Message)" '#FF8888' }
            $j.PS.Dispose(); $j.RS.Close()
            $sync.Jobs.Remove($name)
            # a state read that started BEFORE the user's latest change is stale - discard and re-read
            $stateJobs = @('smart','device','fw','prefs','cfa','exclusions','threats','status')
            if ($sync.LastStateWrite -and $started -and $started -lt $sync.LastStateWrite -and $stateJobs -contains $name) {
                $sbMap = @{ smart = $sbSmart; device = $sbDevice; fw = $sbFw; prefs = $sbPrefs; cfa = $sbCfa; exclusions = $sbExclusions; threats = $sbThreats; status = $sbStatus }
                Start-BG -name $name -sb $sbMap[$name]
                continue
            }
            $sync.Results[$name] = $out
            if ($name -eq 'rmthreats' -or $name -like 'rmthreat1-*') {
                if ($sync.Results[$name]) { Write-UILog "[$name] $($sync.Results[$name])" }
                Start-BG -name 'threats' -sb $sbThreats
            }
            if ($name -like 'setpref*') {
                if ($sync.Results[$name]) { Write-UILog "[$name] $($sync.Results[$name])" }
                Start-BG -name 'exclusions' -sb $sbExclusions
                Start-BG -name 'cfa' -sb $sbCfa
            }
        }
        # scan progress
        if ($sync.Jobs.ContainsKey('scan')) {
            $el = [int]((Get-Date) - $sync.Jobs['scan'].Started).TotalSeconds
            $sync.C['TxtScanStatus'].Text = "Scan in progress... ($el s elapsed)"
            $sync.C['PrgScan'].IsIndeterminate = $true
            foreach ($b in 'BtnQuickScan','BtnFullScan','BtnCustomScan','BtnOfflineScan') { $sync.C[$b].IsEnabled = $false }
        } else {
            $sync.C['PrgScan'].IsIndeterminate = $false
            if ($sync.C['PrgScan'].Value -gt 0) { $sync.C['TxtScanStatus'].Text = 'Scan finished.'; $sync.C['PrgScan'].Value = 0 }
            foreach ($b in 'BtnQuickScan','BtnFullScan','BtnCustomScan','BtnOfflineScan') { $sync.C[$b].IsEnabled = $true }
        }
        # apply results to UI
        Update-StatusView
        if ($sync.Results.ContainsKey('exclusions')) { Update-Exclusions; $sync.Results.Remove('exclusions') }
        if ($sync.Results.ContainsKey('cfa')) { Update-Cfa; $sync.Results.Remove('cfa') }
        if ($sync.Results.ContainsKey('threats')) { $sync.C['LstThreats'].ItemsSource = @($sync.Results['threats']) }
        # auto refresh every 60s
        if (((Get-Date) - $lastAuto).TotalSeconds -gt 60) {
            $lastAuto = Get-Date
            Invoke-RefreshAll -quiet $true
        }
    } catch { Write-UILog "timer error: $($_.Exception.Message)" '#FF8888' }
})

$timer.Start()

function Invoke-RefreshAll {
    param([bool]$quiet = $false)
    if (-not $quiet) { Write-UILog 'Refreshing all status...' }
    Start-BG -name 'status'   -sb $sbStatus
    Start-BG -name 'fw'       -sb $sbFw
    Start-BG -name 'device'   -sb $sbDevice
    Start-BG -name 'smart'    -sb $sbSmart
    Start-BG -name 'threats'  -sb $sbThreats
    Start-BG -name 'exclusions' -sb $sbExclusions
    Start-BG -name 'cfa'      -sb $sbCfa
}

# ============================================================================
#  Event handlers
# ============================================================================

# --- scans -------------------------------------------------------------------
$scanJob = {
    param([int]$type, [string]$path)
    try {
        switch ($type) {
            1 { Start-MpScan -ScanType QuickScan -ErrorAction Stop }
            2 { Start-MpScan -ScanType FullScan -ErrorAction Stop }
            3 { Start-MpScan -ScanType CustomScan -ScanPath $path -ErrorAction Stop }
            4 { Start-MpWDOScan -ErrorAction Stop }
        }
        return "scan type $type completed"
    } catch {
        try {
            $mp = (Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform' -Directory -ErrorAction Stop |
                   Sort-Object Name -Descending | Select-Object -First 1).FullName + '\MpCmdRun.exe'
            $t = switch ($type) { 1 {'1'} 2 {'2'} 3 {'3 -ScanPath ' + $path} 4 {'3'} }
            $out = & $mp -Scan -ScanType $t 2>&1
            return "MpCmdRun fallback: $out"
        } catch { return "scan failed: $($_.Exception.Message)" }
    }
}

$sync.C['BtnQuickScan'].Add_Click({
    Write-UILog 'Starting quick scan...'
    $sync.C['TxtScanStatus'].Text = 'Starting quick scan...'
    Start-BG -name 'scan' -sb $scanJob -jobArgs @(1, '')
})
$sync.C['BtnFullScan'].Add_Click({
    Write-UILog 'Starting FULL scan (this can take hours)...'
    Start-BG -name 'scan' -sb $scanJob -jobArgs @(2, '')
})
$sync.C['BtnCustomScan'].Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Folder to scan'
    if ($dlg.ShowDialog() -eq 'OK') {
        Write-UILog "Starting custom scan of $($dlg.SelectedPath)"
        Start-BG -name 'scan' -sb $scanJob -jobArgs @(3, $dlg.SelectedPath)
    }
})
$sync.C['BtnOfflineScan'].Add_Click({
    $r = [System.Windows.MessageBox]::Show('The computer will restart into Microsoft Defender Offline scan. Continue?', 'Offline scan', 'YesNo', 'Warning')
    if ($r -eq 'Yes') {
        Write-UILog 'Starting offline scan (reboot required)...'
        Start-BG -name 'scan' -sb $scanJob -jobArgs @(4, '')
    }
})
$sync.C['BtnUpdateSigs'].Add_Click({
    Write-UILog 'Updating signatures...'
    Start-BG -name 'sigupd' -sb { try { Update-MpSignature -ErrorAction Stop; 'signatures updated' } catch { "update failed: $($_.Exception.Message)" } }
    Start-BG -name 'status' -sb $sbStatus
})
$sync.C['BtnLoadThreats'].Add_Click({ Write-UILog 'Loading threats...'; Start-BG -name 'threats' -sb $sbThreats })
$sync.C['BtnRemoveSelected'].Add_Click({
    $sel = @($sync.C['LstThreats'].SelectedItems | Where-Object { $_.ThreatID })
    if ($sel.Count -eq 0) { Write-UILog 'Select a threat row first.' '#FFCC66'; return }
    $names = ($sel | ForEach-Object { $_.Name }) -join ', '
    if ([System.Windows.MessageBox]::Show("Remove $($sel.Count) selected threat(s)?`n`n$names`n`nThis tells Defender to clean/quarantine them and clears their detections.", 'Confirm removal', 'YesNo', 'Warning') -ne 'Yes') { return }
    foreach ($item in $sel) {
        $tid = [uint32]$item.ThreatID
        Write-UILog "Removing threat $($item.Name) (ID $tid)..."
        Start-BG -name "rmthreat1-$tid" -sb {
            param($tid)
            try {
                $inst = Get-CimInstance -Namespace 'root\Microsoft\Windows\Defender' -ClassName MSFT_MpThreat -ErrorAction Stop | Where-Object { [uint32]$_.ThreatID -eq $tid }
                if (-not $inst) { return "no active threat instance with ID $tid (historical detection only - nothing to remove)" }
                Invoke-CimMethod -InputObject $inst -MethodName Remove -ErrorAction Stop | Out-Null
                return "threat $tid removed"
            } catch { return "FAILED: $($_.Exception.Message)" }
        } -jobArgs @($tid)
    }
})
$sync.C['BtnRemoveThreats'].Add_Click({
    Write-UILog 'Removing detected threats...'
    Start-BG -name 'rmthreats' -sb { try { Remove-MpThreat -ErrorAction Stop; 'threat removal done' } catch { "failed: $($_.Exception.Message)" } }
    Start-BG -name 'threats' -sb $sbThreats
})

# --- preference toggles ------------------------------------------------------
$prefJob = {
    param($kv)
    try { Set-MpPreference @kv -ErrorAction Stop; return 'applied' }
    catch { return "FAILED: $($_.Exception.Message)" }
}
function Apply-Pref {
    param($kv, $label)
    Write-UILog "Setting $label ..."
    Start-BG -name 'setpref' -sb $prefJob -jobArgs @(,$kv)
    Start-BG -name 'status' -sb $sbStatus
}

$sync.C['ChkRealTime'].Add_Click({ Apply-Pref @{ EnableRealTimeMonitoring = [bool]$sync.C['ChkRealTime'].IsChecked } 'real-time protection' })
$sync.C['ChkBehavior'].Add_Click({ Apply-Pref @{ DisableBehaviorMonitoring = (-not [bool]$sync.C['ChkBehavior'].IsChecked) } 'behavior monitoring' })
$sync.C['ChkPua'].Add_Click({ $v = if ([bool]$sync.C['ChkPua'].IsChecked) { 1 } else { 0 }; Apply-Pref @{ PUAProtection = $v } 'PUA protection' })
$sync.C['ChkCloud'].Add_Click({ Apply-Pref @{ EnableCloudProtection = [bool]$sync.C['ChkCloud'].IsChecked } 'cloud protection' })
$sync.C['ChkSample'].Add_Click({ $v = if ([bool]$sync.C['ChkSample'].IsChecked) { 1 } else { 0 }; Apply-Pref @{ SubmitSamplesConsent = $v } 'sample submission' })
$sync.C['ChkNetProt'].Add_Click({ $v = if ([bool]$sync.C['ChkNetProt'].IsChecked) { 1 } else { 0 }; Apply-Pref @{ EnableNetworkProtection = $v } 'network protection' })
$sync.C['ChkIOAV'].Add_Click({ Apply-Pref @{ DisableIOAVProtection = (-not [bool]$sync.C['ChkIOAV'].IsChecked) } 'IOAV scanning' })
$sync.C['ChkUsb'].Add_Click({ Apply-Pref @{ DisableScanningRemovableDrives = (-not [bool]$sync.C['ChkUsb'].IsChecked) } 'removable drive scanning' })
$sync.C['ChkArchive'].Add_Click({ Apply-Pref @{ DisableArchiveScanning = (-not [bool]$sync.C['ChkArchive'].IsChecked) } 'archive scanning' })

# reflect preference state into the checkboxes when status refreshes
$sync.PrefApplied = $false
$sync.C['BtnExclReload'].Add_Click({ Start-BG -name 'exclusions' -sb $sbExclusions; Start-BG -name 'cfa' -sb $sbCfa })

# exclusions
$sync.C['BtnExclAdd'].Add_Click({
    $type = ($sync.C['CboExclType'].SelectedItem.Content)
    $val = $sync.C['TxtExclValue'].Text.Trim()
    if (-not $val) { Write-UILog 'Exclusion value is empty' '#FF8888'; return }
    Write-UILog "Adding exclusion ($type): $val"
    $kv = switch ($type) {
        'Path'      { @{ ExclusionPath = $val } }
        'Extension' { @{ ExclusionExtension = $val } }
        'Process'   { @{ ExclusionProcess = $val } }
        'IP'        { @{ ExclusionIpAddress = $val } }
    }
    Start-BG -name 'setpref' -sb $prefJob -jobArgs @(,$kv)
    Start-BG -name 'exclusions' -sb $sbExclusions
    $sync.C['TxtExclValue'].Text = ''
})
$sync.C['BtnExclRemove'].Add_Click({
    $sel = @($sync.C['LstExclusions'].SelectedItems)
    if ($sel.Count -eq 0) { Write-UILog 'Nothing selected'; return }
    $rmJob = { param($kv) try { Remove-MpPreference @kv -ErrorAction Stop; return 'removed' } catch { return "FAILED: $($_.Exception.Message)" } }
    foreach ($item in $sel) {
        Write-UILog "Removing exclusion ($($item.Type)): $($item.Value)"
        $kv = switch ($item.Type) {
            'Path'      { @{ ExclusionPath = $item.Value } }
            'Extension' { @{ ExclusionExtension = $item.Value } }
            'Process'   { @{ ExclusionProcess = $item.Value } }
            'IP'        { @{ ExclusionIpAddress = $item.Value } }
        }
        Start-BG -name "setpref-$($item.Type)-$([guid]::NewGuid().ToString('N').Substring(0,6))" -sb $rmJob -jobArgs @(,$kv)
    }
    Start-BG -name 'exclusions' -sb $sbExclusions
})

# controlled folder access
$sync.C['BtnCfaApply'].Add_Click({
    $idx = $sync.C['CboCfaMode'].SelectedIndex
    $v = switch ($idx) { 1 {1} 2 {2} default {0} }
    Start-BG -name 'setpref' -sb $prefJob -jobArgs @(,@{ EnableControlledFolderAccess = $v })
    Write-UILog "Controlled Folder Access mode -> $idx"
    Start-BG -name 'cfa' -sb $sbCfa
})
$sync.C['BtnCfaAddFolder'].Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -eq 'OK') {
        Start-BG -name 'setpref' -sb $prefJob -jobArgs @(,@{ ControlledFolderAccessProtectedFolders = $dlg.SelectedPath })
        Write-UILog "Protected folder added: $($dlg.SelectedPath)"
        Start-BG -name 'cfa' -sb $sbCfa
    }
})
$sync.C['BtnCfaRemoveFolder'].Add_Click({
    $sel = $sync.C['LstCfaFolders'].SelectedItem
    if ($sel) {
        Start-BG -name 'setpref' -sb { param($p) try { Remove-MpPreference -ControlledFolderAccessProtectedFolders $p -ErrorAction Stop; 'ok' } catch { "FAILED: $($_.Exception.Message)" } } -jobArgs @($sel)
        Write-UILog "Protected folder removed: $sel"
        Start-BG -name 'cfa' -sb $sbCfa
    }
})
$sync.C['BtnCfaAddApp'].Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Programs (*.exe)|*.exe'
    if ($dlg.ShowDialog() -eq 'OK') {
        Start-BG -name 'setpref' -sb $prefJob -jobArgs @(,@{ ControlledFolderAccessAllowedApplications = $dlg.FileName })
        Write-UILog "Allowed app added: $($dlg.FileName)"
        Start-BG -name 'cfa' -sb $sbCfa
    }
})
$sync.C['BtnCfaRemoveApp'].Add_Click({
    $sel = $sync.C['LstCfaApps'].SelectedItem
    if ($sel) {
        Start-BG -name 'setpref' -sb { param($p) try { Remove-MpPreference -ControlledFolderAccessAllowedApplications $p -ErrorAction Stop; 'ok' } catch { "FAILED: $($_.Exception.Message)" } } -jobArgs @($sel)
        Write-UILog "Allowed app removed: $sel"
        Start-BG -name 'cfa' -sb $sbCfa
    }
})

# scheduled scan
$sync.C['BtnSchedApply'].Add_Click({
    $day = $sync.C['CboSchedDay'].SelectedIndex
    $t = $sync.C['TxtSchedTime'].Text.Trim()
    $mins = 120
    if ($t -match '^(\d{1,2}):(\d{2})$') { $mins = [int]$Matches[1] * 60 + [int]$Matches[2] }
    Start-BG -name 'setpref' -sb $prefJob -jobArgs @(,@{ ScanScheduleDay = $day; ScanScheduleQuickScanTime = $mins })
    Write-UILog "Scheduled scan -> day=$day time=$mins min"
})

# --- firewall ---------------------------------------------------------------
$sbFwRules = {
    param($filter)
    try {
        if ($filter) { $r = Get-NetFirewallRule -DisplayName "*$filter*" -ErrorAction Stop }
        else { $r = Get-NetFirewallRule -ErrorAction Stop }
        $r | Select-Object -First 300 | ForEach-Object {
            [pscustomobject]@{
                Name = $_.Name
                DisplayName = $_.DisplayName
                Enabled = $_.Enabled
                Direction = $_.Direction
                Action = $_.Action
                Profile = ($_.Profile -join ',')
            }
        }
    } catch {
        @([pscustomobject]@{ Name = "error: $($_.Exception.Message)"; DisplayName=''; Enabled=''; Direction=''; Action=''; Profile='' })
    }
}
# rules list uses DisplayName in the Name column view binding; rebuild view objects
$sync.C['BtnFwLoad'].Add_Click({
    Write-UILog 'Loading firewall rules...'
    Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @($sync.C['TxtFwFilter'].Text.Trim())
})
$sync.C['TxtFwFilter'].Add_KeyDown({
    if ($_.Key -eq 'Enter') {
        Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @($sync.C['TxtFwFilter'].Text.Trim())
    }
})
$sync.C['BtnFwEnable'].Add_Click({
    $sel = $sync.C['LstFwRules'].SelectedItem
    if ($sel) { Write-UILog "Enabling rule: $($sel.DisplayName)"; Start-BG -name 'fwop' -sb { param($n) Enable-NetFirewallRule -Name $n } -jobArgs @($sel.Name); Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @($sync.C['TxtFwFilter'].Text.Trim()) }
})
$sync.C['BtnFwDisable'].Add_Click({
    $sel = $sync.C['LstFwRules'].SelectedItem
    if ($sel) { Write-UILog "Disabling rule: $($sel.DisplayName)"; Start-BG -name 'fwop' -sb { param($n) Disable-NetFirewallRule -Name $n } -jobArgs @($sel.Name); Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @($sync.C['TxtFwFilter'].Text.Trim()) }
})
$sync.C['BtnFwDelete'].Add_Click({
    $sel = $sync.C['LstFwRules'].SelectedItem
    if ($sel) {
        $r = [System.Windows.MessageBox]::Show("Delete rule '$($sel.DisplayName)'?", 'Confirm', 'YesNo', 'Warning')
        if ($r -eq 'Yes') { Write-UILog "Deleting rule: $($sel.DisplayName)"; Start-BG -name 'fwop' -sb { param($n) Remove-NetFirewallRule -Name $n } -jobArgs @($sel.Name); Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @($sync.C['TxtFwFilter'].Text.Trim()) }
    }
})
$sync.C['BtnFwAddRule'].Add_Click({
    $name = $sync.C['TxtFwNewName'].Text.Trim()
    $prog = $sync.C['TxtFwNewProgram'].Text.Trim()
    $dir = $sync.C['CboFwNewDir'].SelectedItem.Content
    if (-not $name -or -not $prog) { Write-UILog 'Rule name and program path required' '#FF8888'; return }
    Write-UILog "Creating allow rule '$name' for $prog ($dir)"
    Start-BG -name 'fwop' -sb { param($n,$p,$d) New-NetFirewallRule -DisplayName $n -Direction $d -Action Allow -Program $p | Out-Null; return 'created' } -jobArgs @($name,$prog,$dir)
    Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @($sync.C['TxtFwFilter'].Text.Trim())
})
# firewall profile switches - apply immediately, one profile per switch
$fwSwitchHandler = {
    try {
        $srcName = $_.OriginalSource.Name
        $prof = switch ($srcName) { 'ChkFwDomain' {'Domain'} 'ChkFwPrivate' {'Private'} 'ChkFwPublic' {'Public'} default { $null } }
        if (-not $prof) { return }
        $on = [bool]$sync.C[$srcName].IsChecked
        Write-UILog "Firewall profile $prof -> $(if ($on) { 'ON' } else { 'OFF' })"
        Start-BG -name 'fwprof' -sb {
            param($prof, $on)
            try { Set-NetFirewallProfile -Name $prof -Enabled $on -ErrorAction Stop; return "profile $prof -> $on" }
            catch { return "FAILED: $($_.Exception.Message)" }
        } -jobArgs @($prof, $on)
        Start-BG -name 'fw' -sb $sbFw
    } catch { Write-UILog "firewall switch error: $($_.Exception.Message)" '#FF8888' }
}
$sync.C['ChkFwDomain'].Add_Click($fwSwitchHandler)
$sync.C['ChkFwPrivate'].Add_Click($fwSwitchHandler)
$sync.C['ChkFwPublic'].Add_Click($fwSwitchHandler)
$sync.C['ChkFwNotify'].Add_Click({
    $on = [bool]$sync.C['ChkFwNotify'].IsChecked
    Write-UILog "Firewall block notifications -> $(if ($on) { 'ON' } else { 'OFF' })"
    Start-BG -name 'fwprof' -sb {
        param($on)
        try { Set-NetFirewallProfile -NotifyOnListen $on -ErrorAction Stop; return "notifications -> $on" }
        catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @($on)
    Start-BG -name 'fw' -sb $sbFw
})
# inbound "block all" checkboxes - one per profile, applied immediately
$fwInboundHandler = {
    try {
        $srcName = $_.OriginalSource.Name
        $prof = switch ($srcName) { 'ChkFwInDomain' {'Domain'} 'ChkFwInPrivate' {'Private'} 'ChkFwInPublic' {'Public'} default { $null } }
        if (-not $prof) { return }
        $on = [bool]$sync.C[$srcName].IsChecked
        $action = if ($on) { 'Block' } else { 'Allow' }
        Write-UILog "Firewall $prof incoming connections -> $(if ($on) { 'block ALL (incl. allowed apps)' } else { 'standard (block apps not on allowed list)' })"
        Start-BG -name 'fwprof' -sb {
            param($prof, $action)
            try { Set-NetFirewallProfile -Name $prof -DefaultInboundAction $action -ErrorAction Stop; return "$prof DefaultInboundAction -> $action" }
            catch { return "FAILED: $($_.Exception.Message)" }
        } -jobArgs @($prof, $action)
        Start-BG -name 'fw' -sb $sbFw
    } catch { Write-UILog "firewall inbound error: $($_.Exception.Message)" '#FF8888' }
}
$sync.C['ChkFwInDomain'].Add_Click($fwInboundHandler)
$sync.C['ChkFwInPrivate'].Add_Click($fwInboundHandler)
$sync.C['ChkFwInPublic'].Add_Click($fwInboundHandler)
# firewall links
$sync.C['BtnFwAdvanced'].Add_Click({
    Write-UILog 'Opening Windows Defender Firewall with Advanced Security (wf.msc)...'
    Start-Process wf.msc
})
$sync.C['LnkFwRestore'].Add_Click({
    if ([System.Windows.MessageBox]::Show('Restore firewall settings to Windows defaults? This removes custom rules and resets all profile settings.', 'Restore firewall defaults', 'YesNo', 'Warning') -ne 'Yes') { return }
    Write-UILog 'Restoring firewall defaults (netsh advfirewall reset)...'
    Start-BG -name 'fwop' -sb { try { $o = netsh advfirewall reset 2>&1; return "restored: $o" } catch { return "FAILED: $($_.Exception.Message)" } }
    Start-BG -name 'fw' -sb $sbFw
})

# --- app & browser -----------------------------------------------------------
# mitigation dropdowns: default labels from the known out-of-box defaults
$mitDefs = @(
    @{ cbo = 'CboMitCFG';    prop = 'Cfg.Enable';                 token = 'CFG';                  def = 'On' },
    @{ cbo = 'CboMitDEP';    prop = 'Dep.Enable';                 token = 'DEP';                  def = 'On' },
    @{ cbo = 'CboMitMASLR';  prop = 'Aslr.ForceRelocateImages';   token = 'ForceRelocateImages';  def = 'Off' },
    @{ cbo = 'CboMitBUASLR'; prop = 'Aslr.BottomUp';              token = 'BottomUp';             def = 'On' },
    @{ cbo = 'CboMitHEASLR'; prop = 'Aslr.HighEntropy';           token = 'HighEntropy';          def = 'On' },
    @{ cbo = 'CboMitSEHOP';  prop = 'Sehop.Enable';               token = 'SEHOP';                def = 'On' },
    @{ cbo = 'CboMitHeap';   prop = 'Heap.TerminateOnError';      token = 'TerminateOnError';     def = 'On' }
)
foreach ($md in $mitDefs) {
    $cbo = $sync.C[$md.cbo]
    if ($cbo) {
        $cbo.Items.Clear()
        [void]$cbo.Items.Add("Use default ($($md.def))")
        [void]$cbo.Items.Add('On')
        [void]$cbo.Items.Add('Off')
        $cbo.SelectedIndex = 0
    }
}
# same dropdowns for per-program editing
$pmitDefs = @(
    @{ cbo = 'CboPmitCFG';    token = 'CFG' },
    @{ cbo = 'CboPmitDEP';    token = 'DEP' },
    @{ cbo = 'CboPmitMASLR';  token = 'ForceRelocateImages' },
    @{ cbo = 'CboPmitBUASLR'; token = 'BottomUp' },
    @{ cbo = 'CboPmitHEASLR'; token = 'HighEntropy' },
    @{ cbo = 'CboPmitSEHOP';  token = 'SEHOP' },
    @{ cbo = 'CboPmitHeap';   token = 'TerminateOnError' }
)
foreach ($md in $pmitDefs) {
    $cbo = $sync.C[$md.cbo]
    if ($cbo) {
        $cbo.Items.Clear()
        [void]$cbo.Items.Add('Use system setting')
        [void]$cbo.Items.Add('On')
        [void]$cbo.Items.Add('Off')
        $cbo.SelectedIndex = 0
    }
}
# apply reputation-based protection changes immediately
$sync.C['CboSmartScreen'].Add_SelectionChanged({
    try {
        if ($sync.NoSmartApply) { return }
        if ($null -ge $sync.C['CboSmartScreen'].SelectedIndex) { return }
        $v = switch ($sync.C['CboSmartScreen'].SelectedIndex) { 0 {'Warn'} 1 {'RequireAdmin'} 2 {'Off'} default { $null } }
        if (-not $v) { return }
        Write-UILog "Check apps and files (SmartScreen) -> $v"
        Start-BG -name 'regwrite' -sb {
            param($v)
            try { Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' -Name SmartScreenEnabled -Value $v -ErrorAction Stop; return "SmartScreen -> $v" }
            catch { return "FAILED: $($_.Exception.Message)" }
        } -jobArgs @($v)
    } catch {}
})
$sync.C['ChkEdgeSS'].Add_Click({
    $on = [bool]$sync.C['ChkEdgeSS'].IsChecked
    Write-UILog "SmartScreen for Microsoft Edge -> $(if ($on) { 'On' } else { 'Off' })"
    Start-BG -name 'regwrite' -sb {
        param($on)
        try {
            $k = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppContainer\Storage\microsoft.microsoftedge_8wekyb3d8bbwe\MicrosoftEdge\PhishingFilter'
            if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
            Set-ItemProperty $k -Name EnabledV9 -Value $(if ($on) { 1 } else { 0 }) -Type DWord -ErrorAction Stop
            return "Edge SmartScreen -> $on"
        } catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @($on)
})
$sync.C['ChkPuaBlock'].Add_Click({
    $on = [bool]$sync.C['ChkPuaBlock'].IsChecked
    Write-UILog "Potentially unwanted app blocking -> $(if ($on) { 'On' } else { 'Off' })"
    Apply-Pref @{ PUAProtection = $(if ($on) { 1 } else { 0 }) } 'PUA blocking'
    if ($on) { $sync.C['ChkPuaApps'].IsChecked = $true }
})
$sync.C['ChkPuaApps'].Add_Click({
    $on = [bool]$sync.C['ChkPuaApps'].IsChecked
    Write-UILog "PUA - block apps -> $(if ($on) { 'On' } else { 'Off' })"
    Apply-Pref @{ PUAProtection = $(if ($on) { 1 } else { 0 }) } 'PUA blocking'
    if (-not $on) { $sync.C['ChkPuaBlock'].IsChecked = $false }
})
$sync.C['ChkPuaDownloads'].Add_Click({
    $on = [bool]$sync.C['ChkPuaDownloads'].IsChecked
    Write-UILog "PUA - block downloads (Edge) -> $(if ($on) { 'On' } else { 'Off' })"
    Start-BG -name 'regwrite' -sb {
        param($on)
        try {
            if (-not (Test-Path 'HKCU:\Software\Microsoft\Edge')) { New-Item 'HKCU:\Software\Microsoft\Edge' -Force | Out-Null }
            Set-ItemProperty 'HKCU:\Software\Microsoft\Edge' -Name SmartScreenPuaEnabled -Value $(if ($on) { 1 } else { 0 }) -Type DWord -ErrorAction Stop
            return "Edge PUA downloads -> $on"
        } catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @($on)
})
$sync.C['ChkStoreSS'].Add_Click({
    $on = [bool]$sync.C['ChkStoreSS'].IsChecked
    Write-UILog "SmartScreen for Store apps -> $(if ($on) { 'On' } else { 'Off' })"
    Start-BG -name 'regwrite' -sb {
        param($on)
        try {
            $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
            if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
            if ($on) { Set-ItemProperty $k -Name ShellSmartScreenLevel -Value 'Warn' -ErrorAction Stop }
            else { Set-ItemProperty $k -Name ShellSmartScreenLevel -Value 'Off' -ErrorAction Stop }
            return "Store SmartScreen -> $on"
        } catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @($on)
})
$sync.C['LnkProtHistory'].Add_Click({
    try {
        $sync.C['Tabs'].SelectedIndex = 1
        $sync.C['TabsAV'].SelectedIndex = 1
        Write-UILog 'Loading protection history (threats)...'
        Start-BG -name 'threats' -sb $sbThreats
    } catch {}
})
# exploit protection - system settings
$sync.C['BtnMitApply'].Add_Click({
    try {
        $m = Get-ProcessMitigation -System -ErrorAction Stop
        $enabled = @(); $disabled = @(); $skipped = @()
        foreach ($md in $mitDefs) {
            $parts = $md.prop -split '\.'
            $cur = $null
            try { $cur = [string]($m.($parts[0])).($parts[1]) } catch {}
            $sel = $sync.C[$md.cbo].SelectedIndex
            if ($sel -eq 0) { continue }   # use default -> no override change
            $want = $(if ($sel -eq 1) { 'ON' } else { 'OFF' })
            if ("$cur" -eq $want) { continue }
            if ($want -eq 'ON') { $enabled += $md.token } else { $disabled += $md.token }
        }
        if ($enabled.Count -eq 0 -and $disabled.Count -eq 0) { Write-UILog 'Exploit protection: nothing to change.'; return }
        $jobSb = {
            param($en, $dis)
            $results = @()
            try {
                if ($en.Count -gt 0) { Set-ProcessMitigation -System -Enable $en -ErrorAction Stop 2>&1 | Out-Null; $results += "enabled: $($en -join ', ')" }
            } catch { $results += "enable FAILED: $($_.Exception.Message)" }
            try {
                if ($dis.Count -gt 0) { Set-ProcessMitigation -System -Disable $dis -ErrorAction Stop 2>&1 | Out-Null; $results += "disabled: $($dis -join ', ')" }
            } catch { $results += "disable FAILED: $($_.Exception.Message)" }
            return ($results -join '; ')
        }
        Write-UILog "Applying exploit protection - enable: $($enabled -join ',') disable: $($disabled -join ',')"
        Start-BG -name 'mitapply' -sb $jobSb -jobArgs @([string[]]$enabled, [string[]]$disabled)
    } catch { Write-UILog "exploit apply error: $($_.Exception.Message)" '#FF8888' }
})
# exploit protection - program settings
$sync.C['TabsExp'].Add_SelectionChanged({
    try {
        if ($sync.C['TabsExp'].SelectedIndex -eq 1 -and $null -eq $sync.C['LstMitProgs'].ItemsSource) {
            Start-BG -name 'mitprogs' -sb $sbMitProgs
        }
    } catch {}
})
$sync.C['LstMitProgs'].Add_SelectionChanged({
    try {
        $sel = $sync.C['LstMitProgs'].SelectedItem
        if (-not $sel -or -not $sel.Name -or $sel.Name -like '(*') {
            $sync.C['PnlPmitEdit'].Visibility = 'Collapsed'
            $sync.C['TxtPmitHint'].Visibility = 'Visible'
            return
        }
        $sync.C['TxtPmitHint'].Visibility = 'Collapsed'
        $sync.C['PnlPmitEdit'].Visibility = 'Visible'
        $sync.C['TxtPmitTitle'].Text = "Customizing: $($sel.Name)"
        Start-BG -name 'pmitload' -sb {
            param($n)
            try {
                $m = Get-ProcessMitigation -Name $n -ErrorAction Stop
                return @{
                    CFG                 = [string]$m.Cfg.Enable
                    DEP                 = [string]$m.Dep.Enable
                    ForceRelocateImages = [string]$m.Aslr.ForceRelocateImages
                    BottomUp            = [string]$m.Aslr.BottomUp
                    HighEntropy         = [string]$m.Aslr.HighEntropy
                    SEHOP               = [string]$m.Sehop.Enable
                    TerminateOnError    = [string]$m.Heap.TerminateOnError
                } | ConvertTo-Json -Compress
            } catch { return (@{ err = $_.Exception.Message } | ConvertTo-Json -Compress) }
        } -jobArgs @([string]$sel.Name)
    } catch {}
})
$sync.C['BtnPmitApply'].Add_Click({
    try {
        $sel = $sync.C['LstMitProgs'].SelectedItem
        if (-not $sel -or -not $sel.Name -or $sel.Name -like '(*') { Write-UILog 'Select a program row first.' '#FFCC66'; return }
        $cur = $sync.PmitCurrent
        if (-not $cur) { Write-UILog 'Program state not loaded yet.' '#FFCC66'; return }
        $enabled = @(); $disabled = @(); $unchanged = 0
        foreach ($md in $pmitDefs) {
            $sel_ = $sync.C[$md.cbo].SelectedIndex
            $curVal = [string]$cur.($md.token)
            $curState = switch ($curVal) { 'ON' {1} 'OFF' {2} default {0} }
            if ($sel_ -eq $curState) { $unchanged++; continue }
            if ($sel_ -eq 0) { $unchanged++; continue }   # 'use system' - only changeable by removing overrides
            if ($sel_ -eq 1) { $enabled += $md.token } else { $disabled += $md.token }
        }
        if ($enabled.Count -eq 0 -and $disabled.Count -eq 0) { Write-UILog 'Nothing to change for this program.'; return }
        Write-UILog "Applying to $($sel.Name) - enable: $($enabled -join ',') disable: $($disabled -join ',')"
        Start-BG -name 'mitprog' -sb {
            param($n, $en, $dis)
            $results = @()
            try {
                if ($en.Count -gt 0) { Set-ProcessMitigation -Name $n -Enable $en -ErrorAction Stop 2>&1 | Out-Null; $results += "enabled: $($en -join ', ')" }
            } catch { $results += "enable FAILED: $($_.Exception.Message)" }
            try {
                if ($dis.Count -gt 0) { Set-ProcessMitigation -Name $n -Disable $dis -ErrorAction Stop 2>&1 | Out-Null; $results += "disabled: $($dis -join ', ')" }
            } catch { $results += "disable FAILED: $($_.Exception.Message)" }
            return ($results -join '; ')
        } -jobArgs @([string]$sel.Name, [string[]]$enabled, [string[]]$disabled)
        Start-BG -name 'pmitload' -sb {
            param($n)
            try {
                $m = Get-ProcessMitigation -Name $n -ErrorAction Stop
                return @{
                    CFG = [string]$m.Cfg.Enable; DEP = [string]$m.Dep.Enable
                    ForceRelocateImages = [string]$m.Aslr.ForceRelocateImages
                    BottomUp = [string]$m.Aslr.BottomUp; HighEntropy = [string]$m.Aslr.HighEntropy
                    SEHOP = [string]$m.Sehop.Enable; TerminateOnError = [string]$m.Heap.TerminateOnError
                } | ConvertTo-Json -Compress
            } catch { return (@{ err = $_.Exception.Message } | ConvertTo-Json -Compress) }
        } -jobArgs @([string]$sel.Name)
    } catch { Write-UILog "program apply error: $($_.Exception.Message)" '#FF8888' }
})
$sync.C['BtnMitReloadProgs'].Add_Click({ Write-UILog 'Reloading program settings...'; Start-BG -name 'mitprogs' -sb $sbMitProgs })
$sync.C['BtnMitAddProg'].Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Programs (*.exe)|*.exe'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $base = [System.IO.Path]::GetFileName($dlg.FileName)
    Write-UILog "Adding program to exploit protection: $base"
    Start-BG -name 'mitprog' -sb {
        param($base)
        try { Set-ProcessMitigation -Name $base -ErrorAction Stop 2>&1 | Out-Null; return "added $base" }
        catch {
            try { Set-ProcessMitigation -Name $base -Enable DEP -Disable DEP -ErrorAction Stop 2>&1 | Out-Null; return "added $base (neutral override)" }
            catch { return "FAILED: $($_.Exception.Message)" }
        }
    } -jobArgs @($base)
    Start-BG -name 'mitprogs' -sb $sbMitProgs
})
$sync.C['BtnMitRemoveProg'].Add_Click({
    $sel = $sync.C['LstMitProgs'].SelectedItem
    if (-not $sel -or -not $sel.Name -or $sel.Name -like '(*') { Write-UILog 'Select a program row first.' '#FFCC66'; return }
    if ([System.Windows.MessageBox]::Show("Remove customization for '$($sel.Name)'? It will fall back to system settings.", 'Confirm', 'YesNo', 'Warning') -ne 'Yes') { return }
    Write-UILog "Removing exploit protection customization: $($sel.Name)"
    Start-BG -name 'mitprog' -sb {
        param($n)
        try { Set-ProcessMitigation -Name $n -Remove -ErrorAction Stop 2>&1 | Out-Null; return "removed $n" }
        catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @([string]$sel.Name)
    Start-BG -name 'mitprogs' -sb $sbMitProgs
})

# --- device security --------------------------------------------------------
# switches apply the registry change immediately (like the real UI); note explains reboot
$sync.C['ChkHvci'].Add_Click({
    $v = if ([bool]$sync.C['ChkHvci'].IsChecked) { 1 } else { 0 }
    Write-UILog "Memory integrity (HVCI) -> $v (takes effect after reboot)"
    Start-BG -name 'regwrite' -sb {
        param($v)
        try {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
            if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
            Set-ItemProperty $k -Name Enabled -Value $v -Type DWord -ErrorAction Stop
            return "HVCI registry -> $v (reboot to take effect)"
        } catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @($v)
})
$sync.C['ChkDrvBlocklist'].Add_Click({
    $v = if ([bool]$sync.C['ChkDrvBlocklist'].IsChecked) { 1 } else { 0 }
    Write-UILog "Vulnerable driver blocklist -> $v (takes effect after reboot)"
    Start-BG -name 'regwrite' -sb {
        param($v)
        try {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config'
            if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
            Set-ItemProperty $k -Name VulnerableDriverBlocklistEnable -Value $v -Type DWord -ErrorAction Stop
            return "VulnerableDriverBlocklistEnable -> $v (reboot to take effect)"
        } catch { return "FAILED: $($_.Exception.Message)" }
    } -jobArgs @($v)
})

# --- home --------------------------------------------------------------------
$sync.C['BtnOpenSettings'].Add_Click({ Start-Process 'ms-settings:windowsupdate' })
$sync.C['BtnOpenRecovery'].Add_Click({ Start-Process 'ms-settings:recovery' })
# home cards navigate to their tab, like the real Security at a glance
foreach ($pair in @(@('HomeAVCard',1), @('HomeFWCard',2), @('HomeABCard',3), @('HomeDevCard',4))) {
    $tabIdx = $pair[1]
    $sync.C[$pair[0]].Add_MouseLeftButtonUp({ try { $sync.C['Tabs'].SelectedIndex = $tabIdx } catch {} }.GetNewClosure())
}

# --- auto-load heavy lists when their tab opens ---
$sync.C['Tabs'].Add_SelectionChanged({
    try {
        $ti = $_.OriginalSource
        if ($ti -isnot [System.Windows.Controls.TabItem]) {
            $ti = $sync.C['Tabs'].SelectedItem
        }
        if ($ti -isnot [System.Windows.Controls.TabItem]) { return }
        $h = "$($ti.Header)"
        if ($h -eq 'Firewall & network' -and $null -eq $sync.C['LstFwRules'].ItemsSource) {
            Write-UILog 'Firewall tab opened - loading rules...'
            Start-BG -name 'fwrules' -sb $sbFwRules -jobArgs @('')
        }
    } catch {}
})

# ============================================================================
#  preference sync + show
# ============================================================================
$sbPrefs = {
    # property names differ between Defender platform builds - try new names first, fall back to old
    function Get-Flag($new, $old, $invert) {
        $v = $null
        if ($null -ne $new) { $v = $new } elseif ($null -ne $old) { $v = $old }
        if ($null -eq $v) { return $null }
        return ($(if ($invert) { -not [bool]$v } else { [bool]$v }))
    }
    $o = @{}
    try {
        $p = Get-MpPreference -ErrorAction Stop
        $schedTime = 0
        try { $schedTime = [int]$p.ScanScheduleQuickScanTime } catch { try { $schedTime = [int]([TimeSpan]$p.ScanScheduleQuickScanTime).TotalMinutes } catch { $schedTime = 0 } }
        $cloud = $null
        if ($null -ne $p.EnableCloudProtection) { $cloud = [bool]$p.EnableCloudProtection }
        else {
            try { $cloud = ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Defender\Spynet' -ErrorAction Stop).SpyNetReporting -ge 1) } catch { $cloud = $null }
        }
        $o = @{
            rt = Get-Flag $null ($p.DisableRealtimeMonitoring) $true
            behavior = (-not [bool]$p.DisableBehaviorMonitoring)
            pua = ([int]$p.PUAProtection -ge 1)
            cloud = $cloud
            sample = ([int]$p.SubmitSamplesConsent -ge 1)
            netprot = ([int]$p.EnableNetworkProtection -ge 1)
            ioav = Get-Flag ($p.DisableIOAVProtection) $null $true
            usb = Get-Flag ($p.DisableRemovableDriveScanning) ($p.DisableScanningRemovableDrives) $true
            archive = Get-Flag ($p.DisableArchiveScanning) $null $true
            schedDay = [int]$p.ScanScheduleDay
            schedTime = $schedTime
        }
        if ($null -ne $p.EnableRealTimeMonitoring) { $o.rt = [bool]$p.EnableRealTimeMonitoring }
    } catch { $o.err = $_.Exception.Message }
    $o | ConvertTo-Json -Compress
}
function Update-PrefsView {
    $p = FromJson $sync.Results['prefs']
    if ($null -eq $p -or $p.err) { return }
    $sync.C['ChkRealTime'].IsChecked = $p.rt
    $sync.C['ChkBehavior'].IsChecked = $p.behavior
    $sync.C['ChkPua'].IsChecked = $p.pua
    $sync.C['ChkCloud'].IsChecked = $p.cloud
    $sync.C['ChkSample'].IsChecked = $p.sample
    $sync.C['ChkNetProt'].IsChecked = $p.netprot
    $sync.C['ChkIOAV'].IsChecked = $p.ioav
    $sync.C['ChkUsb'].IsChecked = $p.usb
    $sync.C['ChkArchive'].IsChecked = $p.archive
    $d = [Math]::Min(8, [Math]::Max(0, $p.schedDay))
    $sync.C['CboSchedDay'].SelectedIndex = $d
    $tm = [int]$p.schedTime
    if ($tm -ge 0) { $sync.C['TxtSchedTime'].Text = ('{0:D2}:{1:D2}' -f [int][math]::Floor($tm/60), ($tm % 60)) }
    $dayNames = @('every day','Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','never')
    $sync.C['TxtSchedCurrent'].Text = "current: $($dayNames[$d]) at $($sync.C['TxtSchedTime'].Text)"
}

# hook prefs view into refresh: wrap Invoke-RefreshAll
$origRefresh = ${function:Invoke-RefreshAll}
${function:Invoke-RefreshAll} = {
    param([bool]$quiet = $false)
    & $origRefresh -quiet:$quiet
    Start-BG -name 'prefs' -sb $sbPrefs
}

# extend timer: apply prefs view when present
$origTick = $timer
# simplest: additional timer for prefs
$timer2 = New-Object System.Windows.Threading.DispatcherTimer
$timer2.Interval = [TimeSpan]::FromMilliseconds(700)
$timer2.Add_Tick({
    try {
        if ($sync.Results.ContainsKey('prefs')) { Update-PrefsView; $sync.Results.Remove('prefs') }
        if ($sync.Results.ContainsKey('fwrules')) { $sync.C['LstFwRules'].ItemsSource = @($sync.Results['fwrules']) }
        if ($sync.Results.ContainsKey('sigupd')) { Write-UILog "$($sync.Results['sigupd'])"; $sync.Results.Remove('sigupd') }
        if ($sync.Results.ContainsKey('rmthreats')) { Write-UILog "$($sync.Results['rmthreats'])"; $sync.Results.Remove('rmthreats') }
        if ($sync.Results.ContainsKey('setpref')) { Write-UILog "$($sync.Results['setpref'])"; $sync.Results.Remove('setpref') }
        if ($sync.Results.ContainsKey('healthsummary')) { Write-UILog "[health] $($sync.Results['healthsummary'])"; $sync.Results.Remove('healthsummary') }
        if ($sync.Results.ContainsKey('mitprogs')) { $sync.C['LstMitProgs'].ItemsSource = @($sync.Results['mitprogs']); $sync.Results.Remove('mitprogs') }
        if ($sync.Results.ContainsKey('mitprog')) { Write-UILog "[mitprog] $($sync.Results['mitprog'])"; $sync.Results.Remove('mitprog') }
        if ($sync.Results.ContainsKey('mitapply')) { Write-UILog "[exploit] $($sync.Results['mitapply'])"; Start-BG -name 'smart' -sb $sbSmart; $sync.Results.Remove('mitapply') }
        if ($sync.Results.ContainsKey('pmitload')) {
            $p = FromJson $sync.Results['pmitload']; $sync.Results.Remove('pmitload')
            if ($p -and -not $p.err) {
                $sync.PmitCurrent = $p
                foreach ($md in $pmitDefs) {
                    $v = [string]$p.($md.token)
                    $mIdx = switch ($v) { 'ON' {1} 'OFF' {2} default {0} }
                    if ($sync.C[$md.cbo]) { $sync.C[$md.cbo].SelectedIndex = $mIdx }
                }
            } elseif ($p -and $p.err) {
                Write-UILog "[program] $($p.err)" '#FF8888'
            }
        }
        if ($sync.Results.ContainsKey('regwrite')) {
            $rw = "$($sync.Results['regwrite'])"
            if ($rw -match 'FAILED') { Write-UILog $rw '#FF8888' } else { Write-UILog $rw }
            # re-sync the UI from reality right after the write lands
            if ($rw -match 'HVCI|Blocklist') { Start-BG -name 'device' -sb $sbDevice }
            else { Start-BG -name 'smart' -sb $sbSmart }
            $sync.Results.Remove('regwrite')
        }
        if ($sync.Results.ContainsKey('fwop')) { Write-UILog "$($sync.Results['fwop'])"; $sync.Results.Remove('fwop') }
        if ($sync.Results.ContainsKey('fwprof')) { Write-UILog "$($sync.Results['fwprof'])"; $sync.Results.Remove('fwprof') }
        if ($sync.Results.ContainsKey('usoscan')) { Write-UILog "$($sync.Results['usoscan'])"; $sync.Results.Remove('usoscan') }
        if ($sync.Results.ContainsKey('scan')) {
            Write-UILog "$($sync.Results['scan'])"
            $sync.Results.Remove('scan')
            Start-BG -name 'status' -sb $sbStatus
            Start-BG -name 'threats' -sb $sbThreats
        }
    } catch {}
})
$timer2.Start()

# initial load
Invoke-RefreshAll
Write-UILog 'DefenderUI started. All actions are logged here.'

$window.Add_SourceInitialized({
    try {
        $dwmSig = @"
using System;
using System.Runtime.InteropServices;
public static class DwmHelper {
    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
}
"@
        Add-Type -TypeDefinition $dwmSig -ErrorAction SilentlyContinue
        $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
        $on = 1
        [void][DwmHelper]::DwmSetWindowAttribute($hwnd, 20, [ref]$on, 4)
        [void][DwmHelper]::DwmSetWindowAttribute($hwnd, 19, [ref]$on, 4)
    } catch {}
})
[void]$window.ShowDialog()

# cleanup runspaces
foreach ($name in @($sync.Jobs.Keys)) {
    try { $sync.Jobs[$name].PS.Dispose(); $sync.Jobs[$name].RS.Close() } catch {}
}
$timer.Stop(); $timer2.Stop()

} catch {
    try { [System.Windows.MessageBox]::Show("DefenderUI failed: $($_.Exception.Message)`n`n$($_.ScriptStackTrace)", 'DefenderUI error') } catch { Write-Host $_ }
}
