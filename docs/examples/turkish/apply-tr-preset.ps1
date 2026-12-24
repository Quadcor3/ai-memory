<#
.SYNOPSIS
    ai-memory için Türkçe optimizasyon ön ayarını uygular (mevcut ayarları ve [auth] bölümünü korur).

.DESCRIPTION
    %LOCALAPPDATA%\ai-memory\config.toml dosyasını oluşturur veya günceller:
      - language = "tr" (-StockUpstream ile "en")
      - Çok dilli gömme modeli: bge-m3 (Ollama 1024d) veya local-e5 (multilingual-e5-small 384d)
      - [consolidation]: input_token_safety_margin = 0.65, output_language = "Turkish"
      - [retrieval]: abstract_vectors = true, query_intent = true, observation_stream = true
      - [search.fts]: turkish_fold = true (-StockUpstream ile eklenmez) ve TR+EN stopwords
    Mevcut dosya varsa zaman damgalı .bak-tr-* yedeği alır, mevcut LLM ve [auth] anahtarlarını korur,
    [auth] bölümünü daima en sonda tutar ve BOM'suz UTF-8 olarak atomik yazar.

.EXAMPLE
    .\apply-tr-preset.ps1
.EXAMPLE
    .\apply-tr-preset.ps1 -Embedding local-e5
.EXAMPLE
    .\apply-tr-preset.ps1 -StockUpstream -PullOllamaModel
#>
[CmdletBinding()]
param(
    [string]$DataDir = $(Join-Path $env:LOCALAPPDATA 'ai-memory'),
    [ValidateSet('bge-m3', 'local-e5')]
    [string]$Embedding = 'bge-m3',
    [switch]$StockUpstream,
    [switch]$PullOllamaModel,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

$TrStopwordsLine = 'stopwords = ["ve", "veya", "ile", "için", "icin", "bir", "bu", "şu", "su", "o", "da", "de", "ki", "mi", "mı", "mu", "mü", "ne", "ya", "ama", "fakat", "ancak", "gibi", "daha", "çok", "cok", "en", "her", "hem", "ise", "olarak", "olan", "kadar", "sonra", "önce", "once", "göre", "gore", "karşı", "karsi", "var", "yok", "ben", "sen", "biz", "siz", "onlar", "bana", "sana", "bunu", "şunu", "sunu", "böyle", "boyle", "şöyle", "soyle", "nasıl", "nasil", "neden", "niçin", "nicin", "hangi", "kim", "nerede", "tüm", "tum", "bütün", "butun", "diğer", "diger", "bazı", "bazi", "şey", "sey", "artık", "artik", "bile", "sadece", "yalnız", "yalniz", "üzere", "uzere", "dolayı", "dolayi", "rağmen", "ragmen", "a", "an", "and", "are", "as", "at", "be", "been", "but", "by", "can", "could", "did", "do", "does", "for", "from", "had", "has", "have", "how", "i", "if", "in", "is", "it", "its", "me", "my", "of", "on", "or", "our", "should", "so", "that", "the", "their", "them", "they", "this", "to", "was", "we", "were", "what", "when", "where", "which", "who", "why", "will", "with", "would", "you", "your"]'

$TargetLanguage = if ($StockUpstream) { 'en' } else { 'tr' }

if ($Embedding -eq 'bge-m3') {
    $TopUpdates = [ordered]@{
        'language'           = "`"$TargetLanguage`""
        'embedding_provider' = '"openai-compat"'
        'embedding_base_url' = '"http://127.0.0.1:11434/v1"'
        'embedding_model'    = '"bge-m3"'
        'embedding_dim'      = '1024'
    }
    $TopRemove = @()
} else {
    $TopUpdates = [ordered]@{
        'language'           = "`"$TargetLanguage`""
        'embedding_provider' = '"local"'
        'embedding_model'    = '"multilingual-e5-small"'
        'embedding_dim'      = '384'
    }
    $TopRemove = @('embedding_base_url')
}

$SectionUpdates = [ordered]@{
    'consolidation' = [ordered]@{
        'input_token_safety_margin' = '0.65'
        'output_language'           = '"Turkish"'
    }
    'retrieval' = [ordered]@{
        'abstract_vectors'   = 'true'
        'query_intent'       = 'true'
        'observation_stream' = 'true'
    }
    'search.fts' = [ordered]@{}
}
$SectionRemove = @{
    'search.fts' = @()
}
if (-not $StockUpstream) {
    $SectionUpdates['search.fts']['turkish_fold'] = 'true'
} else {
    $SectionRemove['search.fts'] = @('turkish_fold')
}
$SectionUpdates['search.fts']['stopwords'] = $TrStopwordsLine

function Set-SectionKey {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Key,
        [string]$AssignmentLine
    )
    $pattern = "^\s*(?:#\s*)?$([regex]::Escape($Key))\s*="
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match $pattern) {
            # Çok satırlı dizi değerini tek satırla değiştirirken devam satırlarını atla.
            if ($Lines[$i] -match '=\s*\[' -and $Lines[$i] -notmatch '\]') {
                $j = $i + 1
                while ($j -lt $Lines.Count -and $Lines[$j] -notmatch '\]') { $j++ }
                if ($j -lt $Lines.Count) {
                    $Lines.RemoveRange($i, $j - $i + 1)
                    $Lines.Insert($i, $AssignmentLine)
                    return
                }
            }
            $Lines[$i] = $AssignmentLine
            return
        }
    }
    $Lines.Add($AssignmentLine)
}

function Remove-SectionKey {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Key
    )
    $pattern = "^\s*$([regex]::Escape($Key))\s*="
    for ($i = $Lines.Count - 1; $i -ge 0; $i--) {
        if ($Lines[$i] -match $pattern) {
            $Lines.RemoveAt($i)
        }
    }
}

function Build-FreshConfig {
    $out = [System.Collections.Generic.List[string]]::new()
    $out.Add('# ai-memory Türkçe Optimizasyon Yapılandırması')
    $out.Add("language = `"$TargetLanguage`"")
    $out.Add('bind = "127.0.0.1:49374"')
    $out.Add('allowed_hosts = ["localhost", "127.0.0.1", "::1"]')
    $out.Add('log_level = "info"')
    $out.Add('')
    foreach ($k in $TopUpdates.Keys) {
        if ($k -eq 'language') { continue }
        $out.Add("$k = $($TopUpdates[$k])")
    }
    foreach ($sec in $SectionUpdates.Keys) {
        $out.Add('')
        $out.Add("[$sec]")
        foreach ($k in $SectionUpdates[$sec].Keys) {
            if ($k -eq 'stopwords') {
                $out.Add($SectionUpdates[$sec][$k])
            } else {
                $out.Add("$k = $($SectionUpdates[$sec][$k])")
            }
        }
    }
    $out.Add('')
    $out.Add('[auth]')
    $out.Add('secure_cookie = false')
    return ($out -join "`n") + "`n"
}

function Update-ExistingConfig {
    param([string]$RawText)

    $rawLines = $RawText -split "\r?\n"
    # Dosya sonundaki boş satırları temizle
    while ($rawLines.Count -gt 0 -and $rawLines[$rawLines.Count - 1] -eq '') {
        if ($rawLines.Count -eq 1) { $rawLines = @(); break }
        $rawLines = $rawLines[0..($rawLines.Count - 2)]
    }

    # Bölümlere ayır: "" = top-level
    $blocks = [System.Collections.Generic.List[object]]::new()
    $currentName = ''
    $currentLines = [System.Collections.Generic.List[string]]::new()

    foreach ($line in $rawLines) {
        if ($line -match '^\s*\[([^\[\]]+)\]\s*$') {
            $blocks.Add([pscustomobject]@{ Name = $currentName; Lines = $currentLines })
            $currentName = $Matches[1].Trim()
            $currentLines = [System.Collections.Generic.List[string]]::new()
            $currentLines.Add($line)
        } else {
            $currentLines.Add($line)
        }
    }
    $blocks.Add([pscustomobject]@{ Name = $currentName; Lines = $currentLines })

    # Top-level bloğunu güncelle
    $topBlock = $blocks | Where-Object { $_.Name -eq '' } | Select-Object -First 1
    foreach ($k in $TopRemove) {
        Remove-SectionKey -Lines $topBlock.Lines -Key $k
    }
    foreach ($k in $TopUpdates.Keys) {
        Set-SectionKey -Lines $topBlock.Lines -Key $k -AssignmentLine "$k = $($TopUpdates[$k])"
    }

    # Hedef bölümleri güncelle veya oluştur ([auth]'tan önce ekle)
    $authBlock = $blocks | Where-Object { $_.Name -eq 'auth' } | Select-Object -First 1
    foreach ($sec in $SectionUpdates.Keys) {
        $blk = $blocks | Where-Object { $_.Name -eq $sec } | Select-Object -First 1
        if ($null -eq $blk) {
            $newLines = [System.Collections.Generic.List[string]]::new()
            $newLines.Add('')
            $newLines.Add("[$sec]")
            $blk = [pscustomobject]@{ Name = $sec; Lines = $newLines }
            if ($null -ne $authBlock) {
                $authIdx = $blocks.IndexOf($authBlock)
                $blocks.Insert($authIdx, $blk)
            } else {
                $blocks.Add($blk)
            }
        }
        if ($SectionRemove.ContainsKey($sec)) {
            foreach ($rk in $SectionRemove[$sec]) {
                Remove-SectionKey -Lines $blk.Lines -Key $rk
            }
        }
        foreach ($k in $SectionUpdates[$sec].Keys) {
            $assign = if ($k -eq 'stopwords') { $SectionUpdates[$sec][$k] } else { "$k = $($SectionUpdates[$sec][$k])" }
            Set-SectionKey -Lines $blk.Lines -Key $k -AssignmentLine $assign
        }
    }

    # [auth] yoksa ekle; varsa en sonda olduğundan emin ol
    if ($null -eq $authBlock) {
        $authLines = [System.Collections.Generic.List[string]]::new()
        $authLines.Add('')
        $authLines.Add('[auth]')
        $authLines.Add('secure_cookie = false')
        $blocks.Add([pscustomobject]@{ Name = 'auth'; Lines = $authLines })
    } else {
        $blocks.Remove($authBlock) | Out-Null
        $blocks.Add($authBlock)
    }

    $merged = [System.Collections.Generic.List[string]]::new()
    foreach ($b in $blocks) {
        foreach ($l in $b.Lines) {
            $merged.Add($l)
        }
    }
    return ($merged -join "`n") + "`n"
}

$ConfigPath = Join-Path $DataDir 'config.toml'
if (Test-Path -LiteralPath $ConfigPath) {
    $raw = [System.IO.File]::ReadAllText($ConfigPath, $utf8NoBom)
    $rendered = Update-ExistingConfig -RawText $raw
    $mode = 'updated'
} else {
    $rendered = Build-FreshConfig
    $mode = 'created'
}

if ($DryRun) {
    Write-Host "[DryRun] Hedef: $ConfigPath ($mode, embedding=$Embedding, stockUpstream=$StockUpstream)"
    Write-Output $rendered
    exit 0
}

if (-not (Test-Path -LiteralPath $DataDir)) {
    New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
}

if ($mode -eq 'updated') {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $bakPath = "$ConfigPath.bak-tr-$stamp"
    [System.IO.File]::Copy($ConfigPath, $bakPath, $true)
    Write-Host "Yedek alındı: $bakPath"
}

$tmpPath = "$ConfigPath.tmp.$PID"
try {
    [System.IO.File]::WriteAllText($tmpPath, $rendered, $utf8NoBom)
    # Python varsa yazılan TOML sözdizimini atomik yer değiştirmeden önce doğrula.
    $py = Get-Command python -ErrorAction SilentlyContinue
    if ($null -ne $py) {
        $check = & python -c "import tomllib, pathlib, sys; tomllib.loads(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8'))" $tmpPath 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "Oluşturulan TOML doğrulanamadı: $check"
        }
    }
    Move-Item -LiteralPath $tmpPath -Destination $ConfigPath -Force
} finally {
    if (Test-Path -LiteralPath $tmpPath) {
        Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "Türkçe ön ayarı uygulandı ($mode): $ConfigPath"

if ($PullOllamaModel -and $Embedding -eq 'bge-m3') {
    $ollama = Get-Command ollama -ErrorAction SilentlyContinue
    if ($null -eq $ollama) {
        Write-Warning "ollama komutu bulunamadı; bge-m3 modelini kurduktan sonra 'ollama pull bge-m3' çalıştırın."
    } else {
        Write-Host "Ollama bge-m3 modeli çekiliyor..."
        & ollama pull bge-m3
    }
}

Write-Host ""
Write-Host "Sonraki adımlar:"
if ($Embedding -eq 'bge-m3' -and -not $PullOllamaModel) {
    Write-Host "  1. Ollama'nın çalıştığından emin olun ve modeli çekin: ollama pull bge-m3"
}
Write-Host "  2. ai-memory status"
Write-Host "  3. ai-memory doctor"
Write-Host "  4. Mevcut sayfaları yeni gömme modeliyle güncellemek için: ai-memory reembed"
