# winfb_send.ps1 - one-shot fastboot command sender (no daemon; CreateFile is shared so both can talk)
# Adapt: change $path VID/PID and interface GUID for your device.
param([Parameter(Mandatory=$true)][string]$Cmd, [int]$MaxLen=64)
$ErrorActionPreference='Stop'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
Add-Type -Path (Join-Path $dir 'WU2.cs')
function L32 { [System.Runtime.InteropServices.Marshal]::GetLastWin32Error() }
$path='\\?\USB#VID_18D1&PID_D00D#xnuloader#{f72fe0d4-cbcb-407d-8814-9ed673d0dd6b}'
$h=[IntPtr]::new(-1)
for ($try=0; $try -lt 15; $try++) {
  $h=[WU2]::CreateFileW($path, [uint32]::Parse('C0000000','HexNumber'), 3, [IntPtr]::Zero, 3, 0x40000000, [IntPtr]::Zero)
  if ($h -ne [IntPtr]::new(-1)) { break }
  Start-Sleep -Milliseconds 500
}
if ($h -eq [IntPtr]::new(-1)) { "ERR createfile $(L32)"; exit 1 }
$wh=[IntPtr]::Zero
if (-not [WU2]::WinUsb_Initialize($h, [ref]$wh)) { "ERR init $(L32)"; exit 1 }
$EPIN=[byte]0x81; $EPOUT=[byte]0x01
$tm=[uint32]3000
[WU2]::WinUsb_SetPipePolicy($wh,$EPIN,0x03,4,[ref]$tm) | Out-Null
[WU2]::WinUsb_SetPipePolicy($wh,$EPOUT,0x03,4,[ref]$tm) | Out-Null
$b=[System.Text.Encoding]::ASCII.GetBytes($Cmd); $w=[uint32]0
if (-not [WU2]::WinUsb_WritePipe($wh,$EPOUT,$b,[uint32]$b.Length,[ref]$w,[IntPtr]::Zero)) { "ERR write $(L32)"; exit 1 }
"WROTE $w bytes"
$r=[uint32]0
$rb=New-Object byte[] $MaxLen
$ok=[WU2]::WinUsb_ReadPipe($wh,$EPIN,$rb,[uint32]$MaxLen,[ref]$r,[IntPtr]::Zero)
if ($ok) { "READ $r : " + [System.Text.Encoding]::ASCII.GetString($rb,0,[int]$r) }
else { "ERR read $(L32)" }
