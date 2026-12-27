# fisch-santaletter — SantaLetterAuto v3

Pengganti script Santa's Letter teman lu (yang auto-clicker). Sekarang berupa **menu di dalam game**
dengan toggle, plus **deteksi wish** sebelum & sesudah jalan.

Semua tombol game diklik lewat **handler signal GUI-nya sendiri** (`getconnections` → panggil
function-nya), bukan `VirtualInputManager` / klik koordinat layar — jadi nggak peduli floating
window Delta kebuka di atas game atau nggak.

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
┌─ SantaLetterAuto · geser ─────── [–] ┐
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
- **Geser menu** → tahan title bar (label `SantaLetterAuto · geser`) lalu drag pakai mouse/touch.
  Posisi di-clamp ke layar dan diingat di `getgenv().SantaAutoMenuPos`, jadi nggak balik ke
  pojok kiri atas tiap loadstring ulang.
- **[–]** → lipat/buka menu.
- Muterin script lagi (loadstring ulang) → menu lama dihapus, run lama dihentikan (token).

## Deteksi wish (sebelum & sesudah)

Sumber: `SantaLetter/Letter/Status` (TextLabel, rich text) — cuma terisi **saat letter kebuka**:

| State | Teks live (26 Des 2026) |
|---|---|
| ada wish | `You have <b>1</b> wish! Finish Santa's questline to earn another` |
| habis / sudah diklaim | `Finish Santa's questline in the Winter Village to get a Wish Ticket and wish again` |

Script otomatis buka Santa Letter sebentar (lewat tombol `Side/SantasLetter`, cuma buka UI) kalau
teksnya belum ada, lalu baca `Status`-nya (tag `<b>` dibuang dulu).

| Kondisi | Yang dilakuin |
|---|---|
| **Sebelum run** — kebaca ≥1 wish (`tersedia (N)`) | toggle jalan |
| **Sebelum run** — kebaca 0 / teks "Wish Ticket" (`sudah diklaim (0)`) | ditolak, nggak ada tombol game yang ditekan |
| **Sebelum run** — `SantaLetter` nggak ada | ditolak (`masuk game dulu`) |
| **Sebelum run** — teks nggak kebaca (`tidak kebaca — "..."`) | tetap jalan, di-log hati-hati |
| **Sesudah run** — jumlah wish jadi 0 / teks Wish Ticket | `sudah diklaim ✓ (1 → 0)` |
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
| `test/` | mock datamodel + 17 scenario (`luau.exe`) |
| `test/last_run.txt` | log run terakhir (di-ignore git) |

## Config (opsional, sebelum loadstring)

```lua
getgenv().SantaLetterConfig = {
    rod = "Halibut Harpoon",
    dryRun = false,    -- checkbox Dry run saat menu dibuat
    autoRun = false,   -- true = langsung jalan sekali saat load (perilaku v2)
    claimTimeout = 12, -- detik nunggu bukti wish terklaim setelah Send Letter
    playerWait = 45,   -- detik nunggu LocalPlayer/PlayerGui kalau di-load sebelum game siap
    verbose = true,
}
```

`autoRun = false` (default): script cuma bikin menu, nunggu toggle diklik.

## Kalau menu kadang nggak kebuka

- Script di-load pas game belum siap (masih loading / baru join / lagi teleport)? Dulu langsung
  `assert` mati di `LocalPlayer`/`PlayerGui`, jadi menu nggak pernah dibikin. Sekarang script
  **nunggu dulu** sampai `playerWait` detik (default 45) + log `LocalPlayer belum ada — nunggu masuk
  game dulu...` di console. Kalau tetap nggak ketemu, baru muncul pesan error yang jelas.
- Menu dicoba dibikin di `gethui()` → `CoreGui` → `PlayerGui` (root pertama yang berhasil); kalau
  pembuatan menu error di satu root, otomatis pindah ke root berikutnya + dicoba ulang sampai 3x.
- Kalau menu udah muncul tapi kehapus/dicabut dari layar sama game (respawn / teleport / cleanup),
  **watchdog** ngecek tiap 2 detik: menu dibikin ulang + semua handler (toggle, dry run, min, cek
  ulang, drag) disambungin lagi, label wish/status dikembalikan ke state terakhir. Kalau cuma
  `Enabled`-nya ke-disable, dinyalain lagi tanpa rebuild. (Watchdog pakai `task.delay`, jadi cuma
  aktif di Roblox asli.)
- Kalau masih nggak muncul: cek console Delta — ada log `[SantaAuto]` yang nyebut penyebabnya
  (`LocalPlayer belum ada`, `PlayerGui tidak ketemu`, `Gagal bikin menu: ...`).

## Alur

1. buka `SantaLetter` (tombol `Side/SantasLetter`), tunggu `Letter/Main` kebaca visible
2. isi `Letter/Rod/Input`: `CaptureFocus` → `Text = rod` → `ReleaseFocus(true)` → tekan `Suggestion`
3. `Main` → tunggu `hud/safezone/SelectEnchant/Inner/confirm` → tekan confirm (enchant default,
   tanpa scroll/cari) → tunggu text slot berubah. Sama untuk `Secondary`. (yang udah terisi di-skip)
4. `Sign` → `PromptConfirmation/Frame`:
   - pertama prompt "Heads up!" (kalau rod di atas level): body harus menyebut rod yang benar →
     tekan `Wish Anyways`
   - lanjut prompt "Santa's Letter": `Wish for Halibut Harpoon with <Main> and <Secondary>?` →
     cek lagi rod-nya → tunggu 3.2s → tekan `Send Letter`
5. verifikasi wish (lihat tabel di atas)

## Bedanya sama script lama

- `press()` lama: `firesignal(MouseButton1Click)` → kalau gagal fallback `VirtualInputManager`
  (klik mouse sintetis di `AbsolutePosition`). Itu yang bikin harus minimize Delta.
- Versi ini: `getconnections` cek signal mana yang punya handler (urutan `MouseButton1Click`,
  `Activated`, `MouseButton1Up`, `MouseButton1Down`); tiap handler dicoba lewat
  `conn.Function()` → `conn:Fire()` → `firesignal()`, dijalankan di `task.spawn` (handler game
  bisa yield, mis. SIGN nunggu pilihan prompt), lalu **hasilnya diverifikasi**; kalau belum berubah
  baru coba cara/signal berikutnya. Nggak ada fallback klik layar.
  - Temuan live: `firesignal(Activated)` bisa "sukses" tanpa handler jalan (tombol opsi prompt), dan
    panggilan `conn.Function()` langsung bisa nge-block kalau handler-nya yield — makanya urutannya
    begini.
- Guard rod: sebelum `Send Letter` ditekan, teks `PromptConfirmation` harus mengandung
  `Halibut Harpoon` (cuma 1 wish — kalau teksnya nggak cocok, script berhenti sebelum kirim).

## Test (mock, luau CLI)

```powershell
cd D:\testing\fisch-santaletter\test
powershell -ExecutionPolicy Bypass -File .\run.ps1
```

- Alur (autoRun): `default`, `activated` (handler cuma di `Activated`), `nofiresignal` (fallback
  `getconnections`), `liarfire` (`firesignal` "sukses" tapi handler nggak jalan → tetap harus jalan
  lewat `conn.Function`), `dryrun`, `prefilled` (slot Main udah keisi), `wrongrod` (harus berhenti
  sebelum Send Letter), `nowish` (nggak ada tombol Wish Anyways).
- Menu/toggle: `menu_default` (toggle → done → `sudah diklaim ✓` → toggle ke-2 ditolak),
  `menu_preclaimed` (wish 0 dari awal → ditolak tanpa nyentuh apa-apa), `menu_afterclaim` (teks asli
  pasca-klaim "Wish Ticket" → `sudah diklaim` + ditolak), `menu_unconfirmed` (teks wish nggak berubah
  → `belum terverifikasi` + toggle berikutnya ditahan), `menu_gui_gone` (GUI SantaLetter ilang →
  dianggap terklaim), `menu_dryrun` (checkbox dry run → berhenti sebelum SIGN → lalu real run),
  `menu_unknown` (teks wish nggak kebaca → tetap jalan → terverifikasi setelah kirim), `drag`
  (geser menu lewat title bar: mouse + touch, clamp kanan/kiri/atas/bawah, klik kanan nggak
  mulai drag, saat dilipat clamp pakai tinggi title bar, posisi tersimpan di
  `env.SantaAutoMenuPos`), `watchdog` (menu dihapus di tengah jalan → tick `task.delay` bikin
  ulang menu baru, label wish/status ke-restore, listener drag ke-connect ulang, toggle masih
  jalan penuh; `Enabled=false` → dinyalain lagi tanpa rebuild).
- Mock meniru live: teks wish ada di `Letter/Status`, pakai rich text `<b>1</b>`, dan kosong sampai
  letter dibuka.
- `run.ps1` juga nolak kalau script masih nyentuh `VirtualInputManager` / `SendMouseButton` /
  `AbsolutePosition`.

## Status / catatan live (26–27 Des 2026)

- **Mock test: lulus semua** (17 scenario, 0 fail).
- **27 Des — hardening "menu kadang nggak kebuka"**: bootstrap nunggu LocalPlayer/PlayerGui
  (nggak langsung assert), menu fallback gethui → CoreGui → PlayerGui + retry 3x, dan watchdog
  yang bikin ulang menu kalau kehapus game. Belum dites live (nunggu hasil tes user).
- **Live di Delta/MuMu**: 1 wish dipakai buat tes penuh — buka letter → isi rod → enchant → SIGN →
  Wish Anyways → Send Letter → **wish benar-benar terkirim** (letter reset, `Status` berubah jadi
  teks "Wish Ticket"). Setelah itu reload script → menu baca `Wish: sudah diklaim (0)` dan toggle
  ditolak (`Wish sudah diklaim — tidak dijalankan`).
- Waktu tes pertama, teks pasca-klaim itu belum ketangkep parser → muncul `belum terverifikasi`;
  polanya udah ditambahin (`wish ticket` / `wish again` → 0) dan kebaca beneran pas reload.
- Kalau ada tombol yang ternyata nggak expose signal sama sekali, script bakal bilang
  `Klik gagal: <label> (dicoba: ...)` — itu titik yang perlu dicek manual.
