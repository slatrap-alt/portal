@echo off
rem ============================================================
rem  GitHub Yedekleme Araci - tek tikla tum depolari yedekler
rem  Bu dosyayi Masaustune kopyalayip cift tiklamaniz yeterli.
rem ============================================================
chcp 65001 >nul
set "YEDEK_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:YEDEK_BAT,[Text.Encoding]::UTF8); $i=$s.IndexOf('#'+'PS-BASLA'); Invoke-Expression $s.Substring($i)"
echo.
pause
exit /b
#PS-BASLA
# ---------------- AYARLAR ----------------
$Kullanici  = 'slatrap-alt'           # GitHub kullanıcı adı
$KlasorAdi  = 'GitHub-Yedek'          # Bu .bat dosyasının yanında oluşturulacak klasör
# Gizli depolar için (isteğe bağlı): .bat dosyasının yanına token.txt koyun
# ya da GITHUB_TOKEN ortam değişkenini ayarlayın. GitHub CLI (gh) giriş yapılmışsa
# onun anahtarı da otomatik kullanılır.
# -----------------------------------------

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$env:GIT_TERMINAL_PROMPT = '0'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Yaz($metin, $renk = 'Gray') { Write-Host $metin -ForegroundColor $renk }

Yaz ''
Yaz '  ===============================================' 'DarkYellow'
Yaz '     GitHub Yedekleme Aracı' 'Yellow'
Yaz '  ===============================================' 'DarkYellow'
Yaz ''

# Yedek, .bat dosyası hangi klasördeyse onun içine alınır
# (Masaüstündeyse Masaüstü\GitHub-Yedek, CLOUDE klasöründeyse CLOUDE\GitHub-Yedek)
$batKlasor = Split-Path -Parent $env:YEDEK_BAT
$Hedef = Join-Path $batKlasor $KlasorAdi
if (-not (Test-Path $Hedef)) { New-Item -ItemType Directory -Path $Hedef | Out-Null }
Yaz "  Hedef klasör : $Hedef"

# --- Anahtar (token) bul ---
$Token = $null
$tokenDosya = Join-Path $batKlasor 'token.txt'
if (Test-Path $tokenDosya) { $Token = (Get-Content $tokenDosya -Raw).Trim() }
elseif ($env:GITHUB_TOKEN) { $Token = $env:GITHUB_TOKEN.Trim() }
elseif (Get-Command gh -ErrorAction SilentlyContinue) {
  $t = (& gh auth token 2>$null | Out-String).Trim()
  if ($LASTEXITCODE -eq 0 -and $t) { $Token = $t }
}
$Basliklar = @{ 'User-Agent' = 'github-yedek'; 'Accept' = 'application/vnd.github+json' }
if ($Token) { $Basliklar['Authorization'] = "Bearer $Token"; Yaz '  Anahtar      : var (gizli depolar da alınacak)' 'Green' }
else { Yaz '  Anahtar      : yok (yalnızca herkese açık depolar)' 'DarkGray' }

$GitVar = [bool](Get-Command git -ErrorAction SilentlyContinue)
if ($GitVar) { Yaz '  Yöntem       : git (klonla / güncelle)' 'Green' }
else { Yaz '  Yöntem       : ZIP indirme (git kurulu değil)' 'DarkGray' }
Yaz ''

# --- Depo listesini al ---
Yaz '  Depo listesi alınıyor...'
$Depolar = @()
$sayfa = 1
try {
  do {
    if ($Token) { $url = "https://api.github.com/user/repos?per_page=100&page=$sayfa&affiliation=owner&sort=full_name" }
    else { $url = "https://api.github.com/users/$Kullanici/repos?per_page=100&page=$sayfa&type=owner&sort=full_name" }
    # PowerShell 5.1 diziyi tek nesne döndürür; ForEach ile tek tek açıyoruz
    $parca = @((Invoke-RestMethod -Uri $url -Headers $Basliklar -UseBasicParsing) | ForEach-Object { $_ })
    $Depolar += $parca
    $sayfa++
  } while ($parca.Count -eq 100)
} catch {
  Yaz "  HATA: Depo listesi alınamadı. İnternet bağlantınızı kontrol edin." 'Red'
  Yaz "  ($($_.Exception.Message))" 'DarkRed'
  exit 1
}
if ($Token) { $Depolar = @($Depolar | Where-Object { $_.owner.login -ieq $Kullanici }) }
Yaz "  $($Depolar.Count) depo bulundu." 'Green'
Yaz ''

# --- Her depoyu yedekle ---
$Sonuclar = @()
$n = 0
foreach ($d in $Depolar) {
  $n++
  $ad = $d.name
  $yol = Join-Path $Hedef $ad
  $durum = ''; $renk = 'Green'
  Write-Host ("  [{0,2}/{1}] {2,-28}" -f $n, $Depolar.Count, $ad) -NoNewline

  try {
    if ($GitVar) {
      $cloneUrl = $d.clone_url
      if ($Token) { $cloneUrl = $cloneUrl -replace '^https://', "https://x-access-token:$Token@" }
      if (Test-Path (Join-Path $yol '.git')) {
        $null = & git -C $yol fetch --all --prune --quiet 2>&1
        $cikti = (& git -C $yol pull --ff-only --quiet 2>&1 | Out-String)
        if ($LASTEXITCODE -eq 0) { $durum = 'Güncellendi' }
        else { $durum = 'Güncellenemedi (klasörde yerel değişiklik olabilir)'; $renk = 'Yellow' }
      } elseif ((Test-Path $yol) -and -not (Test-Path (Join-Path $yol '.yedek-zip'))) {
        $durum = 'Atlandı (klasör zaten var ve git deposu değil)'; $renk = 'Yellow'
      } else {
        if (Test-Path $yol) { Remove-Item $yol -Recurse -Force }
        $cikti = (& git clone --quiet $cloneUrl $yol 2>&1 | Out-String)
        if ($LASTEXITCODE -eq 0) {
          if ($Token) { & git -C $yol remote set-url origin $d.clone_url 2>&1 | Out-Null }
          $durum = 'Klonlandı'
        } else { throw "git clone başarısız: $cikti" }
      }
    } else {
      if ((Test-Path $yol) -and -not (Test-Path (Join-Path $yol '.yedek-zip')) -and -not (Test-Path (Join-Path $yol '.git'))) {
        $durum = 'Atlandı (klasör zaten var)'; $renk = 'Yellow'
      } else {
        $gecici = Join-Path $env:TEMP ("gh-yedek-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $gecici | Out-Null
        $zip = Join-Path $gecici 'depo.zip'
        Invoke-WebRequest -Uri "https://api.github.com/repos/$($d.full_name)/zipball" -Headers $Basliklar -OutFile $zip -UseBasicParsing
        $acik = Join-Path $gecici 'acik'
        Expand-Archive -Path $zip -DestinationPath $acik -Force
        $ic = Get-ChildItem $acik -Directory | Select-Object -First 1
        if (Test-Path $yol) { Remove-Item $yol -Recurse -Force }
        Move-Item $ic.FullName $yol
        Set-Content -Path (Join-Path $yol '.yedek-zip') -Value (Get-Date -Format 'yyyy-MM-dd HH:mm') -Encoding UTF8
        Remove-Item $gecici -Recurse -Force -ErrorAction SilentlyContinue
        $durum = 'ZIP indirildi'
      }
    }
  } catch {
    $durum = 'HATA: ' + $_.Exception.Message; $renk = 'Red'
  }
  Yaz $durum $renk
  $Sonuclar += [pscustomobject]@{ Ad = $ad; Durum = $durum; Gizli = [bool]$d.private; Aciklama = $d.description; Url = $d.html_url; Guncel = $d.pushed_at; Yol = $yol }
}

# --- HTML rapor ---
function Kac($s) { if ($null -eq $s) { return '' }; return [Net.WebUtility]::HtmlEncode([string]$s) }
$tarih = Get-Date -Format 'dd.MM.yyyy HH:mm'
$satirlar = foreach ($s in $Sonuclar) {
  $ac = ''
  if (Test-Path (Join-Path $s.Yol 'index.html')) { $ac = " &middot; <a href=""$([Uri]::EscapeDataString($s.Ad))/index.html"">Aç (index.html)</a>" }
  $sinif = if ($s.Durum -like 'HATA*') { 'hata' } elseif ($s.Durum -like 'Atlandı*' -or $s.Durum -like 'Güncellenemedi*') { 'uyari' } else { 'tamam' }
  $gizli = if ($s.Gizli) { ' <span class="etiket">gizli</span>' } else { '' }
  "<tr><td><b>$(Kac $s.Ad)</b>$gizli<div class=""acik"">$(Kac $s.Aciklama)</div></td><td class=""$sinif"">$(Kac $s.Durum)</td><td><a href=""$([Uri]::EscapeDataString($s.Ad))/"">Klasör</a>$ac &middot; <a href=""$(Kac $s.Url)"">GitHub</a></td></tr>"
}
$rapor = @"
<!DOCTYPE html>
<html lang="tr"><head><meta charset="utf-8"><title>GitHub Yedek Raporu - $tarih</title>
<style>
body{font-family:"Segoe UI",system-ui,sans-serif;background:#0a0f0e;color:#eef1ea;margin:0;padding:32px}
h1{color:#d9b06a;margin:0 0 4px}p{color:#8d998f;margin:0 0 20px}
table{width:100%;border-collapse:collapse;background:#121a18;border-radius:12px;overflow:hidden}
th,td{text-align:left;padding:10px 14px;border-bottom:1px solid rgba(255,255,255,.07);vertical-align:top}
th{background:#0d1312;color:#8d998f;font-weight:600}a{color:#f2d9a4}
.acik{color:#8d998f;font-size:13px}.tamam{color:#7fd08a}.uyari{color:#e6c35c}.hata{color:#ff6b6b}
.etiket{font-size:11px;background:#3a2a10;color:#f2d9a4;padding:2px 6px;border-radius:6px}
</style></head><body>
<h1>GitHub Yedek Raporu</h1>
<p>$(Kac $Kullanici) &middot; $tarih &middot; $($Sonuclar.Count) depo &middot; $(Kac $Hedef)</p>
<table><tr><th>Depo</th><th>Durum</th><th>Bağlantılar</th></tr>
$($satirlar -join "`n")
</table></body></html>
"@
$raporYol = Join-Path $Hedef 'yedek-raporu.html'
[IO.File]::WriteAllText($raporYol, $rapor, (New-Object Text.UTF8Encoding $true))

$hata = @($Sonuclar | Where-Object { $_.Durum -like 'HATA*' }).Count
Yaz ''
if ($hata -eq 0) { Yaz "  Yedekleme tamamlandı. $($Sonuclar.Count) depo: $Hedef" 'Green' }
else { Yaz "  Yedekleme bitti, $hata depoda hata var. Ayrıntılar raporda." 'Yellow' }
Yaz "  Rapor: $raporYol"
try { Start-Process $raporYol } catch {}
