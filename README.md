# fisch-santaletter — SantaLetterAuto v2

Pengganti script Santa's Letter teman lu (yang auto-clicker). Semua tombol diklik lewat
**signal GUI-nya sendiri**, bukan `VirtualInputManager` / klik koordinat layar — jadi
nggak peduli floating window Delta kebuka di atas game atau nggak.

## Pakai cepat (loadstring)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/santa_letter.lua"))()
```

Atau lewat `loader.lua` (isinya sama, satu baris):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/loader.lua"))()
```

Mau tes aman dulu (dry-run, berhenti sebelum SIGN):

```lua
getgenv().SantaLetterConfig = { dryRun = true }
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/santa_letter.lua"))()
```

## File

| File | Isi |
|---|---|
| `santa_letter.lua` | script buat Delta / executor Luau (paste → EXECUTE) |
| `loader.lua` | one-liner `loadstring` buat di-execute langsung di Delta |
| `test/` | mock datamodel + 7 scenario (`luau.exe`), buat validasi logika tanpa Roblox |

## Pakai di Delta

1. Buka editor Delta, paste seluruh isi `santa_letter.lua` (atau one-liner di atas), **EXECUTE** (harus udah masuk game Fisch).
2. Mau atur dulu (opsional, dijalankan sebelum paste):
   ```lua
   getgenv().SantaLetterConfig = { rod = "Halibut Harpoon", dryRun = true }
   ```
   `dryRun = true` = jalanin semua langkah (buka letter, isi rod, pilih enchant) tapi **berhenti
   sebelum SIGN** — enak buat ngetes apakah semua tombol kebaca di versi game sekarang.
3. Setelah yakin, jalankan lagi tanpa `dryRun` (atau `dryRun = false`).

Hasil terakhir ada di `getgenv().SantaAutoLastResult` (`"done"` / `"dry-run"` / `"error"`).

## Alur script

1. buka `SantaLetter` (tombol `Side/SantasLetter`), tunggu `Letter/Main` kebaca visible
2. isi `Letter/Rod/Input`: `CaptureFocus` → `Text = rod` → `ReleaseFocus(true)` → tekan `Suggestion`
3. `Main` → tunggu `hud/safezone/SelectEnchant/Inner/confirm` → tekan confirm (enchant default,
   tanpa scroll/cari) → tunggu text slot berubah. Sama untuk `Secondary`. (yang udah terisi di-skip)
4. `Sign` → `PromptConfirmation/Frame` → cek teks konfirmasi **harus menyebut rod yang benar** →
   tekan `Wish Anyways` (kalau ada) → tunggu 3.2s → cek lagi → tekan `Send Letter`

## Bedanya sama script lama

- `press()` lama: `firesignal(MouseButton1Click)` → kalau gagal fallback `VirtualInputManager`
  (klik mouse sintetis di `AbsolutePosition`). Itu yang bikin harus minimize Delta.
- Versi ini: `getconnections` cek signal mana yang punya handler (urutan `MouseButton1Click`,
  `Activated`, `MouseButton1Up`, `MouseButton1Down`), `firesignal` signal itu, lalu **verifikasi**
  hasilnya; kalau belum berubah baru coba signal berikutnya. Nggak ada fallback klik layar.
- Kalau `firesignal` nggak ada: fallback panggil `conn.Fire()` / `conn.Function()` dari `getconnections`.
- Guard rod: sebelum `Send Letter` ditekan, teks `PromptConfirmation` harus mengandung
  `Halibut Harpoon` (cuma 1 wish — kalau teksnya nggak cocok, script berhenti sebelum kirim).
- Token pembatal pakai nama env yang sama (`SantaAutoToken`) → script lama yang lagi jalan ikut berhenti.

## Test (mock, luau CLI)

```powershell
cd D:\testing\fisch-santaletter\test
powershell -ExecutionPolicy Bypass -File .\run.ps1
```

7 scenario: `default`, `activated` (handler cuma di `Activated`), `nofiresignal` (fallback
`getconnections`), `dryrun`, `prefilled` (slot Main udah keisi), `wrongrod` (harus berhenti sebelum
Send Letter), `nowish` (nggak ada tombol Wish Anyways). `run.ps1` juga nolak kalau script masih
nyentuh `VirtualInputManager` / `SendMouseButton` / `AbsolutePosition`.

## Status

- **Mock test: lulus semua.** Logika alur + guard + cancel-nya udah keuji di luau CLI.
- **Belum dites live di Delta**: Delta belum keinstall di MuMu ini (root juga mati).
  Fakta UI-nya sendiri udah diverifikasi live lewat ADB (lihat `../fisch-recon/NOTES.md`).
- Kalau ada tombol yang ternyata nggak expose signal sama sekali, script bakal bilang
  `Klik gagal: <label> (dicoba: ...)` — itu titik yang perlu dicek manual.
