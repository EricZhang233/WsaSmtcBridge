param(
    [string] $OutputPath = (Join-Path $PSScriptRoot 'WsaSmtcBridge.exe'),
    [ValidateSet('Debug', 'Release')][string] $Configuration = 'Release'
)

$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$fw="$env:windir/Microsoft.NET/Framework64/v4.0.30319"
$wm="$env:windir/System32/WinMetadata"

if (!('WsaBridgeBuildCompression' -as [type])) {
    Add-Type @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

public static class WsaBridgeBuildCompression
{
    [DllImport("cabinet.dll", SetLastError = true)]
    static extern bool CreateCompressor(uint algorithm, IntPtr allocation, out IntPtr handle);

    [DllImport("cabinet.dll", SetLastError = true)]
    static extern bool Compress(IntPtr handle, byte[] input, UIntPtr inputSize,
        byte[] output, UIntPtr outputCapacity, out UIntPtr outputSize);

    [DllImport("cabinet.dll")]
    static extern bool CloseCompressor(IntPtr handle);

    public static byte[] Encode(byte[] input)
    {
        IntPtr handle;
        if (!CreateCompressor(5, IntPtr.Zero, out handle))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        try {
            byte[] output = new byte[input.Length * 2 + 4096];
            UIntPtr actual;
            if (!Compress(handle, input, new UIntPtr((uint)input.Length),
                output, new UIntPtr((uint)output.Length), out actual))
                throw new Win32Exception(Marshal.GetLastWin32Error());
            byte[] packet = new byte[4 + actual.ToUInt32()];
            Buffer.BlockCopy(BitConverter.GetBytes(input.Length), 0, packet, 0, 4);
            Buffer.BlockCopy(output, 0, packet, 4, (int)actual.ToUInt32());
            return packet;
        } finally { CloseCompressor(handle); }
    }
}
"@
}
$versionSource = Join-Path $root 'Version.cs'
$version = [regex]::Match([IO.File]::ReadAllText($versionSource), '(?<=Version = ")[0-9]+\.[0-9]+\.[0-9]+(?=";)').Value
if (!$version) { throw 'Version.cs must define a three-part version.' }

$tempRoot = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath())
$buildDirectory = [IO.Directory]::CreateDirectory(
    (Join-Path $tempRoot ('WsaSmtcBridge.Build.' + [guid]::NewGuid().ToString('N')))).FullName
try {
    $archive = Join-Path $buildDirectory 'playhead.nupkg'
    $playhead = Join-Path $buildDirectory 'Playhead.dll'
    Invoke-WebRequest 'https://api.nuget.org/v3-flatcontainer/playhead/1.0.4/playhead.1.0.4.nupkg' -OutFile $archive
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry('lib/net48/Playhead.dll'), $playhead)
    } finally { $zip.Dispose() }

    $manifestPath = Join-Path $buildDirectory 'app.manifest'
    $manifest = [xml][IO.File]::ReadAllText((Join-Path $root 'app.manifest'))
    $manifest.DocumentElement.GetElementsByTagName('assemblyIdentity')[0].SetAttribute('version', "$version.0")
    $manifest.Save($manifestPath)

    $argsBuild = @('/nologo', '/target:winexe', '/platform:x64', "/out:$OutputPath",
        "/win32icon:$root/wsa.ico", "/win32manifest:$manifestPath", '/r:System.Windows.Forms.dll',
        '/r:System.Drawing.dll', '/r:System.Web.Extensions.dll', '/r:System.Numerics.dll',
        '/r:System.Security.dll', "/r:$playhead",
        "/resource:$root/LICENSE,LICENSE", "/resource:$root/LICENSE.Playhead,LICENSE.Playhead")
    if ($Configuration -eq 'Release') { $argsBuild += '/optimize+' }
    else { $argsBuild += '/debug:full', '/optimize-' }
    foreach ($name in 'Windows.Media', 'Windows.Foundation', 'Windows.Storage') { $argsBuild += "/r:$wm/$name.winmd" }
    foreach ($name in 'System.Runtime', 'System.Runtime.WindowsRuntime', 'System.Runtime.InteropServices.WindowsRuntime') {
        $argsBuild += "/r:$fw/$name.dll"
    }

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        foreach ($source in (Join-Path $root 'WsaAndroidMedia.dex'), $playhead) {
            $name = [IO.Path]::GetFileName($source)
            $inputBytes = [IO.File]::ReadAllBytes($source)
            $payload = Join-Path $buildDirectory ($name + '.lzms')
            $digest = Join-Path $buildDirectory ($name + '.sha256')
            [IO.File]::WriteAllBytes($payload, [WsaBridgeBuildCompression]::Encode($inputBytes))
            [IO.File]::WriteAllBytes($digest, $sha.ComputeHash($inputBytes))
            $argsBuild += "/resource:$payload,$name.lzms", "/resource:$digest,$name.sha256"
        }
    } finally { $sha.Dispose() }

    $argsBuild = @($argsBuild | ForEach-Object { $_.Substring(0, 1) + $_.Substring(1).Replace('/', '\') })
    & (Join-Path $fw 'csc.exe') @argsBuild (Join-Path $root 'WsaSmtcBridge.cs') $versionSource
    if ($LASTEXITCODE) { throw "Compiler failed with code $LASTEXITCODE" }
} finally {
    $resolvedBuildDirectory = (Resolve-Path -LiteralPath $buildDirectory).ProviderPath
    if ([IO.Path]::GetDirectoryName($resolvedBuildDirectory) -ne $tempRoot) {
        throw "Temporary build directory escaped $tempRoot."
    }
    Remove-Item -LiteralPath $resolvedBuildDirectory -Recurse -Force
}
