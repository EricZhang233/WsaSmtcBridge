param(
    [string] $OutputPath = (Join-Path $PSScriptRoot 'WsaSmtcBridge.exe')
)

$ErrorActionPreference='Stop'
$root=$PSScriptRoot
function NativePath([string] $value) { $value.Replace('/','\') }
$fw="$env:windir/Microsoft.NET/Framework64/v4.0.30319"
$wm="$env:windir/System32/WinMetadata"
if (!(Test-Path (Join-Path $root 'Playhead.dll'))) {
    $archive=Join-Path $root 'playhead.download.nupkg'
    Invoke-WebRequest 'https://api.nuget.org/v3-flatcontainer/playhead/1.0.4/playhead.1.0.4.nupkg' -OutFile $archive
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip=[IO.Compression.ZipFile]::OpenRead($archive)
    try {
        [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry('lib/net48/Playhead.dll'),(Join-Path $root 'Playhead.dll'),$true)
    } finally {$zip.Dispose();Remove-Item -LiteralPath $archive}
}
$argsBuild=@('/nologo','/target:winexe','/platform:x64','/optimize+',"/out:$OutputPath","/win32icon:$root/wsa.ico","/win32manifest:$root/app.manifest",'/r:System.Windows.Forms.dll','/r:System.Drawing.dll','/r:System.Web.Extensions.dll','/r:System.Numerics.dll','/r:System.Security.dll',"/r:$root/Playhead.dll")
foreach($name in 'Windows.Media','Windows.Foundation','Windows.Storage'){$argsBuild+="/r:$wm/$name.winmd"}
foreach($name in 'System.Runtime','System.Runtime.WindowsRuntime','System.Runtime.InteropServices.WindowsRuntime'){$argsBuild+="/r:$fw/$name.dll"}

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
$packed=Join-Path $root '.embedded'
New-Item -ItemType Directory -Force -Path $packed | Out-Null
$sha=[Security.Cryptography.SHA256]::Create()
try {
    foreach($name in 'WsaAndroidMedia.dex','Playhead.dll'){
        $inputBytes=[IO.File]::ReadAllBytes((Join-Path $root $name))
        $payload=Join-Path $packed ($name + '.lzms')
        $digest=Join-Path $packed ($name + '.sha256')
        [IO.File]::WriteAllBytes($payload,[WsaBridgeBuildCompression]::Encode($inputBytes))
        [IO.File]::WriteAllBytes($digest,$sha.ComputeHash($inputBytes))
        $argsBuild+="/resource:$payload,$name.lzms"
        $argsBuild+="/resource:$digest,$name.sha256"
    }
} finally { $sha.Dispose() }

& (Join-Path $fw 'csc.exe') @($argsBuild | ForEach-Object { if ($_.Substring(1).Contains('/')) { $_.Substring(0,1) + (NativePath $_.Substring(1)) } else { $_ } }) (Join-Path $root 'WsaSmtcBridge.cs')
if($LASTEXITCODE){throw "Compiler failed with code $LASTEXITCODE"}