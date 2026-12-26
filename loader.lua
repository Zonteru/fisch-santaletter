-- loader.lua — one-liner loadstring untuk SantaLetterAuto (Fisch — Santa's Letter)
-- Jalankan di Delta / executor Luau saat sudah masuk game Fisch.
-- Dry-run dulu (berhenti sebelum SIGN):
--   getgenv().SantaLetterConfig = { dryRun = true }
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/loader.lua"))()
loadstring(game:HttpGet('https://raw.githubusercontent.com/Zonteru/fisch-santaletter/main/santa_letter.lua'))()
