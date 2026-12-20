# probe_usb.ps1 - query device state over the same WinUsb handle, try resets, report everything
# Use when 'oem run' leaves the USB endpoint unresponsive (WinUsb err=203 / fastboot 121).
# Stop the resident daemon first so it releases its CreateFile handle.
# Adapt: change $path VID/PID and interface GUID for your device.
$ErrorActionPreference='Continue'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
Add-Type -Path (Join-Path $dir 'WU2.cs')
function L32 { [System.Runtime.InteropServices.Marshal]::GetLastWin32Error() }
$path='\\?\USB#VID_18D1&PID_D00D#xnuloader#{f72fe0d4-cbcb-407d-8814-9ed673d0dd6b}'
$h=[IntPtr]::new(-1)
for ($try=0; $try -lt 5; $try++) {
  $h=[WU2]::CreateFileW($path, [uint32]::Parse('C0000000','HexNumber'), 3, [IntPtr]::Zero, 3, 0x40000000, [IntPtr]::Zero)
  if ($h -ne [IntPtr]::new(-1)) { break }
  Start-Sleep -Milliseconds 300
}
if ($h -eq [IntPtr]::new(-1)) { "ERR createfile $(L32)"; exit 1 }
"handle=$h"
$wh=[IntPtr]::Zero
if (-not [WU2]::WinUsb_Initialize($h, [ref]$wh)) { "ERR init $(L32)"; exit 1 }
$EPIN=[byte]0x81; $EPOUT=[byte]0x01
$tm=[uint32]3000
[WU2]::WinUsb_SetPipePolicy($wh,$EPIN,0x03,4,[ref]$tm) | Out-Null
[WU2]::WinUsb_SetPipePolicy($wh,$EPOUT,0x03,4,[ref]$tm) | Out-Null
"reset in: " + [WU2]::WinUsb_ResetPipe($wh,$EPIN) + " err=$(L32)"
"reset out: " + [WU2]::WinUsb_ResetPipe($wh,$EPOUT) + " err=$(L32)"
"abort out: " + [WU2]::WinUsb_AbortPipe($wh,$EPOUT) + " err=$(L32)"
"abort in: " + [WU2]::WinUsb_AbortPipe($wh,$EPIN) + " err=$(L32)"
# try a zero-length / small read first to see if anything is pending
$rb=New-Object byte[] 16; $r=[uint32]0
$ok=[WU2]::WinUsb_ReadPipe($wh,$EPIN,$rb,[uint32]16,[ref]$r,[IntPtr]::Zero)
"read(16) ok=$ok r=$r err=$(L32) data=" + [System.Text.Encoding]::ASCII.GetString($rb,0,[int]$r)
# send and read
$b=[System.Text.Encoding]::ASCII.GetBytes('getvar:result'); $w=[uint32]0
$ok=[WU2]::WinUsb_WritePipe($wh,$EPOUT,$b,[uint32]$b.Length,[ref]$w,[IntPtr]::Zero)
"write ok=$ok w=$w err=$(L32)"
$r=[uint32]0
$ok=[WU2]::WinUsb_ReadPipe($wh,$EPIN,$rb,[uint32]16,[ref]$r,[IntPtr]::Zero)
"read2 ok=$ok r=$r err=$(L32)"
if ($ok) { "resp=" + [System.Text.Encoding]::ASCII.GetString($rb,0,[int]$r) }
[WU2]::CloseHandle($h) | Out-Null
