<#
prime-audio icin Windows Guvenlik Duvari kurallari (yonetici olarak calistirin).

    powershell -ExecutionPolicy Bypass -File scripts\guvenlik-duvari.ps1 -Role Server
    powershell -ExecutionPolicy Bypass -File scripts\guvenlik-duvari.ps1 -Role Client
    powershell -ExecutionPolicy Bypass -File scripts\guvenlik-duvari.ps1 -Remove

Server (audio-manager / audio-probe calisan PC): gelen TCP 49301 (kontrol), UDP 49302 (ses).
Client (audio-client / X-Plane eklentisi calisan PC): gelen UDP 49300 (sunucu duyurusu).
Client'in ses portu, client'in once sunucuya paket gondermesiyle acildigi icin ayrica kural gerekmez.
Portlar ayar dosyasinda degistirildiyse parametrelerle verin.
#>
param(
    [ValidateSet("Server", "Client", "Both")][string]$Role = "Both",
    [int]$DiscoveryPort = 49300,
    [int]$ControlPort = 49301,
    [int]$AudioPort = 49302,
    [switch]$Remove
)

$ErrorActionPreference = "Stop"
$Group = "prime-audio"

$tPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $tPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Yonetici olarak calistirin (PowerShell > Run as administrator)."
}

if ($Remove) {
    Get-NetFirewallRule -Group $Group -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Write-Host "prime-audio kurallari silindi."
    return
}

function Add-Rule([string]$pName, [string]$pProtocol, [int]$pPort) {
    Get-NetFirewallRule -DisplayName $pName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    New-NetFirewallRule -DisplayName $pName -Group $Group -Direction Inbound -Action Allow -Protocol $pProtocol -LocalPort $pPort -Profile Any | Out-Null
    Write-Host "kural: $pName ($pProtocol $pPort gelen)"
}

if ($Role -eq "Server" -or $Role -eq "Both") {
    Add-Rule "prime-audio control (TCP $ControlPort)" "TCP" $ControlPort
    Add-Rule "prime-audio audio (UDP $AudioPort)" "UDP" $AudioPort
}

if ($Role -eq "Client" -or $Role -eq "Both") {
    Add-Rule "prime-audio discovery (UDP $DiscoveryPort)" "UDP" $DiscoveryPort
}

Get-NetFirewallRule -Group $Group | Format-Table DisplayName, Enabled, Direction, Action -AutoSize
