# ai-memory __TAG__ (Türkçe Fork Sürümü)

Bu sürüm, resmi `akitaonrails/ai-memory` (`v3.8.1`) tabanlı herkese açık **`Quadcor3/ai-memory`** fork'unun ilk Türkçe derlemesidir (`tr-optimizations`).

## Öne Çıkan Türkçe Özellikler

- **Tam Türkçe Arayüz (`language = "tr"`):** CLI çıktıları, yardım metinleri, hata/tanı mesajları ve web paneli (5 Fluent kataloğu: `cli`, `cli-help`, `common`, `diagnostics`, `web`).
- **Noktasız `ı` ↔ `i` Arama Katlaması (`[search.fts] turkish_fold = true`):** Ek veritabanı migrasyonu olmadan sorgu anında `calisma` → `Çalışma`, `tarim` → `tarım`, `isik` → `Işık` eşleşmesi.
- **Türkçe `'İ'` Stopword Düzeltmesi:** Rust `str::to_lowercase()` birleşen nokta (`i\u{0307}`) farkı giderildi.
- **Türkçe Oturum Hatırlama ve Teşekkür Algılama:** `"geçen sefer ne yaptık"`, `"nerede kalmıştık"`, `"önceki oturum"` sorguları geçmiş oturumları öne çıkarır; `"tamam"`, `"teşekkürler"`, `"eyvallah"` gibi kısa yanıtlar gereksiz görev gürültüsü üretmez.
- **Sıfır Fork DB Migrasyonu:** Upstream `refinery` şeması korunur; `akitaonrails/ai-memory` veritabanlarıyla tam uyumludur.
- **Türkçe Hızlı Kurulum Paketi:** `config.tr.toml`, `apply-tr-preset.ps1`, `apply-tr-preset.sh` (`bge-m3` veya `local-e5`, TR+EN stopwords, `output_language = "Turkish"`, `input_token_safety_margin = 0.65`).

## Hızlı Kurulum

### Windows (PowerShell — yönetici izni gerekmez)

```powershell
irm https://github.com/Quadcor3/ai-memory/releases/download/__TAG__/install.ps1 | iex
ai-memory setup
```

Türkçe ön ayarı uygulamak için (mevcut `config.toml` yedeğini alır, LLM ve `[auth]` ayarlarını korur):

```powershell
Invoke-WebRequest -UseBasicParsing "https://github.com/Quadcor3/ai-memory/releases/download/__TAG__/apply-tr-preset.ps1" -OutFile "$env:TEMP\apply-tr-preset.ps1"
& "$env:TEMP\apply-tr-preset.ps1" -PullOllamaModel
# Ollama istemiyorsanız:
# & "$env:TEMP\apply-tr-preset.ps1" -Embedding local-e5
```

### macOS / Linux

```bash
curl -fsSL https://github.com/Quadcor3/ai-memory/releases/download/__TAG__/install.sh | sh
ai-memory setup
```

Türkçe ön ayarı uygulamak için:

```bash
curl -fsSL "https://github.com/Quadcor3/ai-memory/releases/download/__TAG__/apply-tr-preset.sh" -o /tmp/apply-tr-preset.sh
sh /tmp/apply-tr-preset.sh --pull-ollama
# Ollama istemiyorsanız:
# sh /tmp/apply-tr-preset.sh --embedding local-e5
```

## Doğrulama ve Notlar

```sh
ai-memory status
ai-memory doctor
ai-memory reembed
```

- Windows `ai-memory.exe` bu sürümde imzasızdır (SignPath Foundation sertifikası upstream'de bekleniyor). `install.ps1` ve `install.sh` dosyaları arşivleri açmadan önce `.sha256` özetini otomatik doğrular.
