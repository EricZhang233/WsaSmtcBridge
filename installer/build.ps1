param(
    [Parameter(Mandatory)][string]$DestinationDirectory,
    [switch]$VerifyRecovery
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($DestinationDirectory)
$workspace = [IO.Directory]::CreateTempSubdirectory('WsaSmtcBridge-ESI-')
try {
    $build = Join-Path $workspace.FullName 'build'
    $artifacts = Join-Path $workspace.FullName 'artifacts'
    dotnet build (Join-Path $PSScriptRoot '../WsaSmtcBridge.csproj') -c Release --artifacts-path $artifacts --output $build | Out-Host

    $payload = [IO.Directory]::CreateDirectory((Join-Path $workspace.FullName 'payload')).FullName
    Copy-Item -LiteralPath (Join-Path $build 'WsaSmtcBridge.exe') -Destination $payload

    $settings = @{
        Config = Join-Path $PSScriptRoot 'installer.yaml'
        PayloadPath = $payload
        DestinationPath = Join-Path $destination 'WsaSmtcBridge_Setup_{version}.exe'
        VerifyRecovery = $VerifyRecovery
    }
    & (Join-Path $PSScriptRoot 'build-setup.ps1') @settings
} finally {
    $workspace.Refresh()
    if ($workspace.Exists -and $workspace.Parent.FullName -eq [IO.Path]::GetTempPath().TrimEnd('\') -and
        !($workspace.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Remove-Item -LiteralPath $workspace.FullName -Recurse -Force
    }
}
