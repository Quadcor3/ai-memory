# ai-memory Türkçe Optimizasyon ve Hızlı Kurulum Paketi

Bu klasör, `ai-memory`'yi Türkçe çalışma alanlarına ve arkadaşların bilgisayarlarına tek seferde optimize ederek kurmak için hazırlanmış **gizli anahtar içermeyen** yapılandırma şablonunu ve kurulum betiklerini içerir.

## Neler Optimize Edildi?

1. **Türkçe Arayüz (`language = "tr"`):** `Quadcor3/ai-memory` (`tr-optimizations` dalı) ile CLI çıktıları, hata mesajları ve web paneli Türkçe çalışır.
2. **Çok Dilli Gömme (Embedding) Modeli:**
   - **Varsayılan (`bge-m3`):** Ollama üzerinden yerel `bge-m3` (`1024` boyut). Sorgu ön-eki gerektirmeden Türkçe/İngilizce karma teknik metinlerde yüksek isabet sağlar.
   - **Alternatif (`local-e5`):** Ollama kurmak istemeyenler için yerleşik `multilingual-e5-small` (`384` boyut, ek sunucu gerektirmez).
3. **Noktasız `ı` ↔ `i` Arama Katlaması (`[search.fts] turkish_fold = true`):** SQLite FTS5 `unicode61` belirteçleyicisi `ç, ğ, ö, ş, ü, İ` harflerini katlar ancak `ı` harfini `i`'den ayrı tutar. `turkish_fold = true` etkinleştirildiğinde `calisma` → `Çalışma`, `tarim` → `tarım`, `isik` → `Işık` sorguları ek veritabanı migrasyonu olmadan eşleşir.
4. **Türkçe + İngilizce Stopword Listesi:** BM25 skorlamasını bozan yüksek frekanslı Türkçe (`ve, ile, için, bir, bu, ama...`) ve İngilizce işlev sözcüklerini eler; `İ` harfi küçük `i`'ye doğru katlanır.
5. **Türkçe Oturum Hatırlama ve Teşekkür Algılama:** `"geçen sefer ne yaptık"`, `"nerede kalmıştık"`, `"önceki oturum"` gibi sorgular geçmiş oturumlara öncelik verir; `"tamam"`, `"teşekkürler"`, `"eyvallah"` gibi kısa yanıtlar gereksiz görev gürültüsü üretmez.
6. **Eklemeli Dil Token Marjı (`[consolidation]`):** `input_token_safety_margin = 0.65` ve `output_language = "Turkish"` ile Türkçe özetleme tutarlılığı korunur.

---

## Kurulum Seçenekleri

### Seçenek A — `Quadcor3/ai-memory` (`tr-optimizations`) ile Tam Türkçe

Önce hazır Release binary'sini kurun (`ai-memory setup` servisi ve ajan kancalarını bağlar):

**Windows (PowerShell — yönetici izni gerekmez):**
```powershell
irm https://github.com/Quadcor3/ai-memory/releases/latest/download/install.ps1 | iex
ai-memory setup
```

**macOS / Linux:**
```sh
curl -fsSL https://github.com/Quadcor3/ai-memory/releases/latest/download/install.sh | sh
ai-memory setup
```

Ardından Türkçe optimizasyon ön ayarını uygulayın:

**Windows (PowerShell):**
```powershell
.\docs\examples\turkish\apply-tr-preset.ps1 -PullOllamaModel
```

**macOS / Linux:**
```sh
sh docs/examples/turkish/apply-tr-preset.sh --pull-ollama
```

### Seçenek B — Resmi `akitaonrails/ai-memory` (`v3.8.1`) Üzerinde (Derleme Gerektirmez)

Arkadaşınızın bilgisayarında resmi `akitaonrails/ai-memory` kuruluysa, `--stock-upstream` / `-StockUpstream` bayrağını kullanın. Bu mod `language = "en"` ve `turkish_fold` kapalı olarak Türkçe gömme (`bge-m3`), `output_language = "Turkish"`, `input_token_safety_margin = 0.65`, `abstract_vectors = true` ve Türkçe+İngilizce stopword listesini uygular:

**Windows (PowerShell):**
```powershell
.\docs\examples\turkish\apply-tr-preset.ps1 -StockUpstream -PullOllamaModel
```

**macOS / Linux:**
```sh
sh docs/examples/turkish/apply-tr-preset.sh --stock-upstream --pull-ollama
```

Ollama olmadan yerleşik yerel model (`multilingual-e5-small`) için her iki seçenekte de `-Embedding local-e5` / `--embedding=local-e5` ekleyin.

---

## Doğrulama

```sh
ai-memory status
ai-memory doctor
ai-memory reembed   # Mevcut sayfaları yeni gömme modeliyle yeniden indeksler
```

> **Not:** Betikler mevcut `config.toml` dosyanızın zaman damgalı `.bak-tr-*` yedeğini alır, mevcut LLM ve `[auth]` ayarlarınızı korur ve `[auth]` bölümünü daima en sonda tutar.
