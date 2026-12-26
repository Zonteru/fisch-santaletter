# fisch-santaletter — SantaLetterAuto v3

Pengganti script Santa's Letter teman lu (yang auto-clicker). Sekarang berupa **menu di dalam game**
dengan toggle, plus **deteksi wish** sebelum & sesudah jalan.

Semua tombol game diklik lewat **signal GUI-nya sendiri** (`getconnections` → `firesignal`), bukan
`VirtualInputManager` / klik koordinat layar — jadi nggak peduli floating window Delta kebuka di
atas game atau nggak.

## Pakai cepat (loadstring)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/santa_letter.lua"))()
```

Atau lewat `loader.lua` (isinya satu baris yang sama):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/loader.lua"))()
```

Setelah di-execute, muncul menu kecil di kiri atas:

```
┌─ SantaLetterAuto ─────────────── [–] ┐
│ Wish: tersedia (1)                   │
│ Status: idle                         │
│ [ o]  OFF — klik buat jalan          │
│ [ ]   Dry run (berhenti sebelum SIGN)│
│ [ Cek ulang wish ]                   │
└──────────────────────────────────────┘
```

- **Toggle** → ON = jalankan alur (buka letter → isi rod → enchant default → SIGN → Wish Anyways →
  Send Letter). Selesai → toggle balik OFF; bisa di-toggle lagi kapan aja tanpa loadstring ulang.
  Klik toggle saat lagi jalan di-ignore.
- **Dry run** → jalan sampai semua siap, **berhenti sebelum SIGN** (buat ngetes).
- **Cek ulang wish** → baca ulang status wish dari GUI SantaLetter.
- **[–]** → lipat/buka menu.
- Muterin script lagi (loadstring ulang) → menu lama dihapus, run lama dihentikan (token).

## Deteksi wish (sebelum & sesudah)

Sumber: teks di GUI `SantaLetter` — contoh live: `You have 1 wish! Finish Santa's questline to earn another`.

| Kondisi | Yang dilakuin |
|---|---|
| **Sebelum run** — kebaca ≥1 wish (`tersedia (N)`) | toggle jalan |
| **Sebelum run** — kebaca 0 (`sudah diklaim (0)`) | ditolak, nggak ada tombol game yang ditekan |
| **Sebelum run** — `SantaLetter` nggak ada | ditolak (`masuk game dulu`) |
| **Sebelum run** — teks nggak kebaca (`tidak kebaca — "..."`) | tetap jalan, di-log hati-hati |
| **Sesudah run** — jumlah wish jadi 0 | `sudah diklaim ✓ (1 → 0)` |
| **Sesudah run** — jumlah wish turun (mis. 2 → 1) | `sudah diklaim ✓` |
| **Sesudah run** — GUI `SantaLetter` ilang | `sudah diklaim ✓ (GUI SantaLetter hilang)` |
| **Sesudah run** — muncul teks `wish ... sent` | `sudah diklaim ✓ (teks wish terkirim)` |
| **Sesudah run** — nggak ada perubahan sampai `claimTimeout` | `belum terverifikasi — cek manual` (merah) |

Setelah `Send Letter` ditekan, script poll tiap 0.25s sampai 12s (`claimTimeout`) buat nyari bukti di atas.

Kalau hasilnya **belum terverifikasi**, toggle berikutnya **ditahan** (`Ditahan: run terakhir sudah
kirim, status wish belum pasti`) biar nggak dobel pakai wish — kecuali lu `Cek ulang wish` (kalau
ternyata kebaca 0 → jadi `sudah diklaim`) atau loadstring ulang.

Status juga bisa dibaca dari kode: `getgenv().SantaAuto` (`status`, `wish`, `before`, `claim`,
`evidence`, `used`, `running`, `result`, `message`) dan `getgenv().SantaAutoLastResult`
(`done` / `dry-run` / `blocked` / `error`).

## File

| File | Isi |
|---|---|
| `santa_letter.lua` | script v3: menu + toggle + deteksi wish (paste → EXECUTE / loadstring) |
| `loader.lua` | one-liner `loadstring` |
| `test/` | mock datamodel + 13 scenario (`luau.exe`) |
| `test/last_run.txt` | log run terakhir (di-ignore git) |

## Config (opsional, sebelum loadstring)

```lua
getgenv().SantaLetterConfig = {
    rod = "Halibut Harpoon",
    dryRun = false,    -- checkbox Dry run saat menu dibuat
    autoRun = false,   -- true = langsung jalan sekali saat load (perilaku v2)
    claimTimeout = 12, -- detik nunggu bukti wish terklaim setelah Send Letter
    verbose = true,
}
```

`autoRun = false` (default): script cuma bikin menu, nunggu toggle diklik.

## Alur (sama kayak v2)

1. buka `SantaLetter` (tombol `Side/SantasLetter`), tunggu `Letter/Main` kebaca visible
2. isi `Letter/Rod/Input`: `CaptureFocus` → `Text = rod` → `ReleaseFocus(true)` → tekan `Suggestion`
3. `Main` → tunggu `hud/safezone/SelectEnchant/Inner/confirm` → tekan confirm (enchant default,
   tanpa scroll/cari) → tunggu text slot berubah. Sama untuk `Secondary`. (yang udah terisi di-skip)
4. `Sign` → `PromptConfirmation/Frame` → cek teks konfirmasi **harus menyebut rod yang benar** →
   tekan `Wish Anyways` (kalau ada) → tunggu 3.2s → cek lagi → tekan `Send Letter`
5. verifikasi wish (lihat tabel di atas)

## Bedanya sama script lama

- `press()` lama: `firesignal(MouseButton1Click)` → kalau gagal fallback `VirtualInputManager`
  (klik mouse sintetis di `AbsolutePosition`). Itu yang bikin harus minimize Delta.
- Versi ini: `getconnections` cek signal mana yang punya handler (urutan `MouseButton1Click`,
  `Activated`, `MouseButton1Up`, `MouseButton1Down`), `firesignal` signal itu, lalu **verifikasi**
  hasilnya; kalau belum berubah baru coba signal berikutnya. Nggak ada fallback klik layar.
- Kalau `firesignal` nggak ada: fallback panggil `conn.Fire()` / `conn.Function()` dari `getconnections`.
- Guard rod: sebelum `Send Letter` ditekan, teks `PromptConfirmation` harus mengandung
  `Halibut Harpoon` (cuma 1 wish — kalau teksnya nggak cocok, script berhenti sebelum kirim).

## Test (mock, luau CLI)

```powershell
cd D:\testing\fisch-santaletter\test
powershell -ExecutionPolicy Bypass -File .\run.ps1
```

- Alur (autoRun): `default`, `activated` (handler cuma di `Activated`), `nofiresignal` (fallback
  `getconnections`), `dryrun`, `prefilled` (slot Main udah keisi), `wrongrod` (harus berhenti sebelum
  Send Letter), `nowish` (nggak ada tombol Wish Anyways).
- Menu/toggle: `menu_default` (toggle → done → `sudah diklaim ✓` → toggle ke-2 ditolak),
  `menu_preclaimed` (wish 0 dari awal → ditolak tanpa nyentuh apa-apa), `menu_unconfirmed` (teks wish
  nggak berubah → `belum terverifikasi` + toggle berikutnya ditahan), `menu_gui_gone` (GUI SantaLetter
  ilang → dianggap terklaim), `menu_dryrun` (checkbox dry run → berhenti sebelum SIGN → lalu real run),
  `menu_unknown` (teks wish nggak kebaca → tetap jalan → terverifikasi setelah kirim).
- `run.ps1` juga nolak kalau script masih nyentuh `VirtualInputManager` / `SendMouseButton` /
  `AbsolutePosition`.

## Status / batasan

- **Mock test: lulus semua** (13 scenario, 0 fail). Logika alur + guard + menu + deteksi wish udah
  keuji di luau CLI.
- **Belum dites live di Delta**: Delta belum keinstall di MuMu ini (root juga mati). UI asli
  (nama GUI, teks `You have 1 wish!`) udah diverifikasi live lewat ADB (lihat `../fisch-recon/NOTES.md`).
- **Teks wish SETELAH klaim belum pernah diliat live** (1 wish, belum berani dipakai). Script nebak
  dari pola umum (`You have 0 wishes!`, GUI ilang, dll); kalau teks aslinya beda, menu bakal nunjukin
  `Wish: tidak kebaca — "<teks asli>"` atau `belum terverifikasi` — kirim teksnya biar pattern di
  `parseWishCount` / `verifyClaim` dikoreksi.
- Kalau ada tombol yang ternyata nggak expose signal sama sekali, script bakal bilang
  `Klik gagal: <label> (dicoba: ...)` — itu titik yang perlu dicek manual.
