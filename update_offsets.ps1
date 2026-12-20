# =====================================================================
#  CS2 Offset Auto-Updater
#  Fetches latest verified offsets from a2x/cs2-dumper output
# =====================================================================

$mainCpp = "$PSScriptRoot\VOLD-LINE\main.cpp"
$autoUpdaterHpp = "$PSScriptRoot\VOLD-LINE\AutoUpdater.hpp"

Write-Host "====================================================" -ForegroundColor Cyan
Write-Host "  CS2 ESP Offset Auto-Updater" -ForegroundColor Cyan
Write-Host "====================================================" -ForegroundColor Cyan

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$wc = New-Object System.Net.WebClient
$wc.Headers.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)")

$sources = @(
    @{
        Name = "sezzyaep/CS2-OFFSETS"
        Api = "https://api.github.com/repos/sezzyaep/CS2-OFFSETS/commits?per_page=1"
        Offsets = "https://raw.githubusercontent.com/sezzyaep/CS2-OFFSETS/refs/heads/main/offsets.hpp"
        Client = "https://raw.githubusercontent.com/sezzyaep/CS2-OFFSETS/refs/heads/main/client_dll.hpp"
    },
    @{
        Name = "a2x/cs2-dumper"
        Api = "https://api.github.com/repos/a2x/cs2-dumper/commits?per_page=1"
        Offsets = "https://raw.githubusercontent.com/a2x/cs2-dumper/main/output/offsets.hpp"
        Client = "https://raw.githubusercontent.com/a2x/cs2-dumper/main/output/client_dll.hpp"
    },
    @{
        Name = "Menalix/CS2-OFFSETS"
        Api = "https://api.github.com/repos/Menalix/CS2-OFFSETS/commits?per_page=1"
        Offsets = "https://raw.githubusercontent.com/Menalix/CS2-OFFSETS/main/offsets.hpp"
        Client = "https://raw.githubusercontent.com/Menalix/CS2-OFFSETS/main/client_dll.hpp"
    }
)

$candidates = @()
Write-Host "[*] Checking available offset sources for latest update..." -ForegroundColor Yellow
foreach ($src in $sources) {
    $date = [DateTime]::MinValue
    try {
        $commitJson = $wc.DownloadString($src.Api) | ConvertFrom-Json
        if ($commitJson -and $commitJson[0].commit.committer.date) {
            $date = [DateTime]::Parse($commitJson[0].commit.committer.date).ToUniversalTime()
        }
    } catch { }
    $candidates += [PSCustomObject]@{ Source = $src; Date = $date }
}

$orderedSources = $candidates | Sort-Object -Property Date -Descending
$offsetsText = $null
$clientText = $null

foreach ($cand in $orderedSources) {
    $src = $cand.Source
    $dateStr = if ($cand.Date -gt [DateTime]::MinValue) { $cand.Date.ToString("yyyy-MM-dd HH:mm:ss UTC") } else { "Unknown date" }
    Write-Host "[*] Trying $($src.Name) ($dateStr)..." -ForegroundColor Yellow
    try {
        $oText = $wc.DownloadString($src.Offsets)
        $cText = $wc.DownloadString($src.Client)
        if ($oText -and $cText) {
            $offsetsText = $oText
            $clientText = $cText
            Write-Host "[+] Selected source: $($src.Name)" -ForegroundColor Green
            break
        }
    }
    catch {
        Write-Host "[-] $($src.Name) unavailable: $($_.Exception.Message)" -ForegroundColor DarkGray
    }
}

if (-not $offsetsText -or -not $clientText) {
    Write-Host "[-] Failed to download offsets from all sources." -ForegroundColor Red
    return
}

function ExtractHex($text, $pattern) {
    if ($text -match $pattern) {
        return $matches[1]
    }
    return $null
}

$dwEntityList = ExtractHex $offsetsText 'constexpr std::ptrdiff_t dwEntityList = (0x[0-9A-Fa-f]+);'
$dwViewMatrix = ExtractHex $offsetsText 'constexpr std::ptrdiff_t dwViewMatrix = (0x[0-9A-Fa-f]+);'
$dwLocalPlayerPawn = ExtractHex $offsetsText 'constexpr std::ptrdiff_t dwLocalPlayerPawn = (0x[0-9A-Fa-f]+);'
$dwViewAngles = ExtractHex $offsetsText 'constexpr std::ptrdiff_t dwViewAngles = (0x[0-9A-Fa-f]+);'

Write-Host "[*] Checking hexui.com/offsets/api/ for latest core offsets..." -ForegroundColor Yellow
try {
    $hexJson = $wc.DownloadString('https://hexui.com/offsets/api/?file=offsets') | ConvertFrom-Json
    $cDll = $hexJson.'client.dll'
    if ($cDll) {
        if ($cDll.dwEntityList)      { $dwEntityList      = "0x" + ([int64]$cDll.dwEntityList).ToString("X") }
        if ($cDll.dwViewMatrix)      { $dwViewMatrix      = "0x" + ([int64]$cDll.dwViewMatrix).ToString("X") }
        if ($cDll.dwLocalPlayerPawn) { $dwLocalPlayerPawn = "0x" + ([int64]$cDll.dwLocalPlayerPawn).ToString("X") }
        if ($cDll.dwViewAngles)      { $dwViewAngles      = "0x" + ([int64]$cDll.dwViewAngles).ToString("X") }
        Write-Host "[+] Core offsets synced from hexui.com/offsets/api/" -ForegroundColor Green
    }
}
catch {
    Write-Host "[-] hexui.com/offsets/api/ unavailable, using GitHub offsets." -ForegroundColor DarkGray
}

$m_hPlayerPawn = ExtractHex $clientText 'constexpr std::ptrdiff_t m_hPlayerPawn = (0x[0-9A-Fa-f]+);'
$m_iszPlayerName = ExtractHex $clientText 'constexpr std::ptrdiff_t m_iszPlayerName = (0x[0-9A-Fa-f]+);'
$m_iHealth = ExtractHex $clientText 'constexpr std::ptrdiff_t m_iHealth = (0x[0-9A-Fa-f]+);'
$m_lifeState = ExtractHex $clientText 'constexpr std::ptrdiff_t m_lifeState = (0x[0-9A-Fa-f]+);'
$m_iTeamNum = ExtractHex $clientText 'constexpr std::ptrdiff_t m_iTeamNum = (0x[0-9A-Fa-f]+);'
$m_vOldOrigin = ExtractHex $clientText 'constexpr std::ptrdiff_t m_vOldOrigin = (0x[0-9A-Fa-f]+);'
$m_vecViewOffset = ExtractHex $clientText 'constexpr std::ptrdiff_t m_vecViewOffset = (0x[0-9A-Fa-f]+);'
$m_Glow = ExtractHex $clientText 'constexpr std::ptrdiff_t m_Glow = (0x[0-9A-Fa-f]+);'
$m_glowColorOverride = ExtractHex $clientText 'constexpr std::ptrdiff_t m_glowColorOverride = (0x[0-9A-Fa-f]+);'
$m_bGlowing = ExtractHex $clientText 'constexpr std::ptrdiff_t m_bGlowing = (0x[0-9A-Fa-f]+);'
$m_pWeaponServices = ExtractHex $clientText 'constexpr std::ptrdiff_t m_pWeaponServices = (0x[0-9A-Fa-f]+);'
$m_hActiveWeapon = ExtractHex $clientText 'constexpr std::ptrdiff_t m_hActiveWeapon = (0x[0-9A-Fa-f]+);'
$m_iItemDefinitionIndex = ExtractHex $clientText 'constexpr std::ptrdiff_t m_iItemDefinitionIndex = (0x[0-9A-Fa-f]+);'
$m_pGameSceneNode = ExtractHex $clientText 'constexpr std::ptrdiff_t m_pGameSceneNode = (0x[0-9A-Fa-f]+);'
$m_vecAbsOrigin = ExtractHex $clientText 'constexpr std::ptrdiff_t m_vecAbsOrigin = (0x[0-9A-Fa-f]+);'
$m_hOwnerEntity = ExtractHex $clientText 'constexpr std::ptrdiff_t m_hOwnerEntity = (0x[0-9A-Fa-f]+);'
$m_iClip1 = ExtractHex $clientText 'constexpr std::ptrdiff_t m_iClip1 = (0x[0-9A-Fa-f]+);'
$m_pReserveAmmo = ExtractHex $clientText 'constexpr std::ptrdiff_t m_pReserveAmmo = (0x[0-9A-Fa-f]+);'

Write-Host "`nFetched Values:" -ForegroundColor Green
Write-Host "dwEntityList      = $dwEntityList"
Write-Host "dwViewMatrix      = $dwViewMatrix"
Write-Host "dwLocalPlayerPawn = $dwLocalPlayerPawn"
Write-Host "dwViewAngles      = $dwViewAngles"
Write-Host "m_hPlayerPawn     = $m_hPlayerPawn"
Write-Host "m_iHealth         = $m_iHealth"
Write-Host "m_lifeState       = $m_lifeState"
Write-Host "m_iTeamNum        = $m_iTeamNum"
Write-Host "m_vOldOrigin      = $m_vOldOrigin"
Write-Host "m_vecViewOffset   = $m_vecViewOffset"

$content = Get-Content $mainCpp -Raw
$original = $content

function UpdateOffset($cnt, $name, $val) {
    if (-not $val) { return $cnt }
    $p = "(constexpr uintptr_t $name\s*=\s*)(0x[0-9A-Fa-f]+)(;)"
    return [regex]::Replace($cnt, $p, "`${1}$val`${3}")
}

$content = UpdateOffset $content 'dwEntityList' $dwEntityList
$content = UpdateOffset $content 'dwViewMatrix' $dwViewMatrix
$content = UpdateOffset $content 'dwLocalPlayerPawn' $dwLocalPlayerPawn
$content = UpdateOffset $content 'dwViewAngles' $dwViewAngles
$content = UpdateOffset $content 'm_hPlayerPawn' $m_hPlayerPawn
$content = UpdateOffset $content 'm_iszPlayerName' $m_iszPlayerName
$content = UpdateOffset $content 'm_iHealth' $m_iHealth
$content = UpdateOffset $content 'm_lifeState' $m_lifeState
$content = UpdateOffset $content 'm_iTeamNum' $m_iTeamNum
$content = UpdateOffset $content 'm_vOldOrigin' $m_vOldOrigin
$content = UpdateOffset $content 'm_vecViewOffset' $m_vecViewOffset
$content = UpdateOffset $content 'm_Glow' $m_Glow
$content = UpdateOffset $content 'm_glowColorOverride' $m_glowColorOverride
$content = UpdateOffset $content 'm_bGlowing' $m_bGlowing
$content = UpdateOffset $content 'm_pWeaponServices' $m_pWeaponServices
$content = UpdateOffset $content 'm_hActiveWeapon' $m_hActiveWeapon
$content = UpdateOffset $content 'm_iItemDefinitionIndex' $m_iItemDefinitionIndex
$content = UpdateOffset $content 'm_pGameSceneNode' $m_pGameSceneNode
$content = UpdateOffset $content 'm_vecAbsOrigin' $m_vecAbsOrigin
$content = UpdateOffset $content 'm_hOwnerEntity' $m_hOwnerEntity
$content = UpdateOffset $content 'm_iClip1' $m_iClip1
$content = UpdateOffset $content 'm_pReserveAmmo' $m_pReserveAmmo

if (-not $dwEntityList -or -not $dwViewMatrix) {
    Write-Host "`n[-] Offsets could not be extracted. main.cpp was not modified." -ForegroundColor Red
    return
}

if ($content -ne $original) {
    Set-Content $mainCpp $content -NoNewline
    Write-Host "`n[+] main.cpp successfully updated!" -ForegroundColor Green
}
else {
    Write-Host "`n[=] main.cpp is already matching latest offsets." -ForegroundColor Cyan
}

# =====================================================================
#  AutoUpdater.hpp Version Update Prompt
# =====================================================================
if (Test-Path $autoUpdaterHpp) {
    $autoUpdaterContent = Get-Content $autoUpdaterHpp -Raw
    $versionPattern = '(inline\s+const\s+std::string\s+CURRENT_VERSION\s*=\s*")([^"]+)(";)'

    if ($autoUpdaterContent -match $versionPattern) {
        $currentVer = $matches[2]

        # Calculate auto-incremented patch version (e.g. 1.0.2 -> 1.0.3)
        $parts = $currentVer.Split('.')
        if ($parts.Length -eq 3 -and [int]::TryParse($parts[2], [ref]$null)) {
            $suggestedVer = "$($parts[0]).$($parts[1]).$([int]$parts[2] + 1)"
        }
        else {
            $suggestedVer = $currentVer
        }

        Write-Host "`n====================================================" -ForegroundColor Cyan
        Write-Host "  AutoUpdater Version Manager" -ForegroundColor Cyan
        Write-Host "====================================================" -ForegroundColor Cyan
        $choice = Read-Host "[?] Do you want to update the version number in AutoUpdater.hpp? (Current: $currentVer) [y/N]"

        if ($choice -match '^[yY]') {
            $inputVer = Read-Host "[?] Enter new version (Press Enter for auto-increment '$suggestedVer')"
            $newVer = if ([string]::IsNullOrWhiteSpace($inputVer)) { $suggestedVer } else { $inputVer.Trim() }

            $newAutoContent = [regex]::Replace($autoUpdaterContent, $versionPattern, "`${1}$newVer`${3}")
            Set-Content $autoUpdaterHpp $newAutoContent -NoNewline
            Write-Host "`n[+] AutoUpdater.hpp version updated successfully: $currentVer -> $newVer" -ForegroundColor Green
        }
        else {
            Write-Host "`n[=] AutoUpdater.hpp version left unchanged ($currentVer)." -ForegroundColor Yellow
        }
    }
}
