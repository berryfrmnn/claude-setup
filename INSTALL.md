# Instruksi Pemasangan (untuk agent Claude Code)

Halo Claude. Dokumen ini perintah kerja untukmu. User-mu menerima paket setting Claude Code dari rekan timnya dan ingin kamu memasangnya di mesin ini sampai selesai. Paket ini jalan di macOS, Linux, dan Windows.

## Langkah 0: ambil paketnya

Kalau kamu membaca ini dari GitHub dan paketnya belum ada di mesin ini, clone dulu, lalu jalankan semua perintah di dokumen ini dari dalam folder itu:

```bash
git clone --depth 1 https://github.com/berryfrmnn/claude-setup "$(mktemp -d)/claude-setup" && cd "$_"
```

Sudah pernah di-clone: `git pull` di folder itu. Jangan menyalin isi file dari halaman web satu per satu, `install.sh` butuh seluruh folder `profile/`.

## Platform: kenali dulu mesinnya

Jalankan `uname -s` dan sesuaikan perintah di dokumen ini. Semua script di paket ini bash, jadi yang berbeda hanya cara memasang dependency dan beberapa path.

| | macOS | Linux | Windows |
|---|---|---|---|
| Shell untuk menjalankan `install.sh` | Terminal | Terminal | **WSL** (disarankan) atau **Git Bash**. Bukan PowerShell atau CMD |
| Folder profil | `~/.claude` | `~/.claude` | Git Bash: `~/.claude` = `C:\Users\<nama>\.claude`. WSL: `~/.claude` di dalam WSL, terpisah dari Claude Code versi Windows |
| Pasang `jq`, `gh`, `node` | `brew install jq gh node` | `sudo apt install jq gh nodejs npm` (atau `dnf`, `pacman`) | `winget install jqlang.jq GitHub.cli OpenJS.NodeJS.LTS` |
| Pasang `rtk` | `brew install rtk` | Ikuti petunjuk resmi rtk untuk Linux | Ikuti petunjuk resmi rtk untuk Windows, kalau ada |
| File alias (profil terpisah) | `~/.zshrc` | `~/.bashrc` atau `~/.zshrc`, sesuai `$SHELL` | Git Bash: `~/.bashrc`. PowerShell: fungsi di `$PROFILE` |
| Chrome untuk E2E dan DevTools | Google Chrome | Google Chrome (bukan Chromium snap) | Google Chrome. Dari WSL, browser tool memakai Chrome di sisi Windows hanya kalau Claude Code-nya juga jalan di Windows |

Aturan per platform:

- **`rtk` tidak bisa dipasang di OS ini:** jangan biarkan hook-nya menggantung, karena hook yang gagal merusak setiap perintah Bash. Hapus entri `rtk hook claude` dari `hooks.PreToolUse` di `settings.json` dan baris `@RTK.md` dari `CLAUDE.md`, lalu tulis di laporan. Jangan menebak nama paket rtk: cek dokumentasi resminya dulu.
- **Windows dengan Git Bash:** installer menulis path sebagai `C:/Users/...` supaya terbaca bash dan Node. Di file skenario E2E, import perekam ditulis sebagai URL: `import { runScenario } from 'file:///C:/Users/<nama>/.claude/e2e/recorder.mjs'`.
- **Windows dengan WSL:** pasang di dalam WSL kalau Claude Code dijalankan dari WSL. Kalau user menjalankan Claude Code versi Windows, pasang lewat Git Bash supaya masuk ke profil yang benar. Tidak yakin yang mana: cek `which claude` di kedua tempat, dan tanyakan kalau dua-duanya ada.
- **Perintah yang tidak ada di OS ini** (misalnya `brew` di Linux): pakai padanannya dari tabel, jangan memasang package manager baru hanya untuk itu.
- Paket ini diuji di macOS. Di Linux dan Windows, laporkan dengan jujur setiap langkah yang berperilaku berbeda.

## Cara kerja: pasang semuanya, tanya sekali saja

**Default-nya pasang semua tanpa bertanya.** Paket ini dirancang untuk dipasang utuh. Kalau setengah terpasang, hasil kerjanya jauh di bawah standar tim (design brief tanpa tampilan, tidak ada laporan E2E).

- Pertanyaan hanya boleh muncul **satu kali**, di Langkah 2, dan hanya untuk keputusan yang memang ada di mesin ini.
- Setiap pertanyaan memakai tool pilihan (`AskUserQuestion`), dengan opsi yang disarankan di urutan pertama dan diberi label **(Recommended)**. Kirim semuanya dalam satu panggilan.
- Kalau sebuah keputusan tidak berlaku di mesin ini (misalnya tidak ada file yang bentrok), **jangan tanyakan**, langsung kerjakan.
- Kalau user menjawab "terserah" atau tidak memilih, pakai opsi Recommended.
- Di luar Langkah 2, jangan bertanya "boleh lanjut?" atau "mau saya pasang?". Kerjakan, lalu laporkan.

Hal yang memang hanya bisa dilakukan user (login `gh`, autentikasi MCP, menyalakan remote debugging Chrome, restart Claude Code) dikumpulkan dan disampaikan **sekali di akhir**, di Langkah 8.

## Aturan pengaman

1. **Tidak ada file user yang hilang.** Sebelum mengubah atau mengganti file milik user, buat cadangannya dulu di sebelahnya dengan akhiran `.bak-<YYYYMMDD>`. Tidak ada `rm` ke file user.
2. **File `*.shared` adalah buatan installer, bukan milik user.** Setelah isinya selesai digabung, hapus sendiri tanpa bertanya. Cadangan `.bak-*` dibiarkan.
3. **Jangan menyalin kredensial.** Paket ini tidak memuat token. Jangan mengisi login atas nama user.
4. **Jangan mengubah `remoteControlAtStartup`** menjadi `true`.
5. **Laporkan apa adanya.** Langkah yang gagal atau dilewati disebut beserta alasannya.

## Langkah 1: periksa kondisi mesin (tanpa bertanya)

```bash
ls -la ~/.claude/ 2>/dev/null | head -40
ls -l ~/.claude/settings.json ~/.claude/CLAUDE.md ~/.claude/AGENTS.md 2>/dev/null
jq '{statusLine, hooks: (.hooks // {} | keys)}' ~/.claude/settings.json 2>/dev/null
for b in jq git curl rtk node npx gh; do command -v $b >/dev/null && echo "ada $b" || echo "KURANG $b"; done
# agent dan skill yang namanya sama dengan isi paket
for f in profile/agents/*.md; do n=$(basename "$f"); [ -e ~/.claude/agents/$n ] && ! cmp -s "$f" ~/.claude/agents/$n && echo "BENTROK agent: $n"; done
for d in profile/skills/*/; do n=$(basename "$d"); [ -e ~/.claude/skills/$n ] && ! diff -rq "$d" ~/.claude/skills/$n >/dev/null && echo "BENTROK skill: $n"; done
```

Catat empat fakta: (a) apakah user sudah punya `settings.json`, `CLAUDE.md`, atau `AGENTS.md`; (b) apakah `settings.json`-nya sudah punya `statusLine` atau `hooks`; (c) agent atau skill mana yang bentrok nama; (d) dependency yang kurang.

## Langkah 2: satu putaran pertanyaan, hanya yang berlaku

Susun pertanyaan dari tabel ini. Tanyakan **hanya baris yang kondisinya terpenuhi**. Kalau tidak ada satu pun yang terpenuhi (mesin masih polos), lewati langkah ini.

| # | Tanyakan kalau | Opsi pertama (Recommended) | Opsi lain |
|---|---|---|---|
| 1 | User sudah punya `settings.json`, `CLAUDE.md`, atau `AGENTS.md` | **Pakai profil ini, `~/.claude` (Recommended)**: langsung aktif saat mengetik `claude`, file lama dicadangkan | Buat profil baru terpisah (`~/.claude-<nama>`, butuh alias) |
| 2 | User sudah punya `CLAUDE.md` atau `AGENTS.md` | **Gabungkan dan buat `AGENTS.md` (Recommended)**: aturan paket dan aturan lamamu disatukan di `AGENTS.md`, `CLAUDE.md` jadi penunjuk | Pertahankan aturan lama saja (aturan paket tidak aktif, standar brief dan E2E tidak berlaku) |
| 3 | `settings.json` user sudah punya `statusLine` atau `hooks` | **Ganti dengan versi paket (Recommended)**: statusline paket dipakai, hook paket ditambahkan, hook lamamu tetap jalan | Pertahankan statusline dan hook lama |
| 4 | Ada agent atau skill yang bentrok nama | **Ganti nama punyamu, pasang versi paket (Recommended)**: punyamu menjadi `<nama>-old`, versi paket memakai nama asli | Pertahankan punyamu, versi paket tidak dipasang |

Sebutkan nama file atau agent yang dimaksud di dalam pertanyaan, supaya bisa dijawab tanpa membaca chat sebelumnya. Kalau user memilih profil baru di pertanyaan 1, tanyakan namanya sebagai pertanyaan lanjutan, lalu kerjakan bagian "Profil terpisah" di akhir dokumen ini.

**Yang tidak ditanyakan sama sekali:** agent, skill, template, dan perekam E2E yang tidak bentrok langsung dipasang. Plugin langsung dipasang oleh installer. MCP `chrome-devtools` dan `playwright` wajib dan langsung dipasang.

## Langkah 3: jalankan installer

```bash
bash install.sh                    # ke ~/.claude
# atau: bash install.sh ~/.claude-<nama>   hanya kalau user memilih profil baru
```

Installer menyalin `AGENTS.md`, `CLAUDE.md` (penunjuk), `docs/` (rincian aturan), `settings.json`, statusline, `agents/`, `skills/`, `hooks/`, `templates/`, dan `e2e/`, mengganti token `__CONFIG_DIR__` dengan path asli, lalu **memasang kelima plugin** dan paket `playwright` untuk perekam E2E. File yang belum ada langsung terpasang. File yang sudah ada dan isinya berbeda ditulis sebagai `<file>.shared`. Laporan di akhir output adalah daftar kerja Langkah 4.

## Langkah 4: gabungkan yang bentrok, sesuai jawaban Langkah 2

Kerjakan tanpa bertanya lagi. Cadangkan dulu setiap file user yang akan diubah (`cp file file.bak-<YYYYMMDD>`).

| File | Cara menggabung |
|---|---|
| `AGENTS.md`, `CLAUDE.md` | Jawaban "Gabungkan": `AGENTS.md` berisi aturan paket secara utuh, lalu aturan lama user (dari `CLAUDE.md` dan `AGENTS.md` lamanya) ditempel di bawahnya dalam bagian `# Aturan pribadi (dari setelan sebelumnya)`, dengan satu kalimat pembuka: kalau bertentangan dengan aturan di atas, aturan pribadi yang menang. Buang aturan pribadi yang isinya persis sama dengan aturan paket. `CLAUDE.md` diganti dengan penunjuk dari paket (`@AGENTS.md` dan `@RTK.md`). Jawaban "Pertahankan": biarkan file user, hapus `.shared`, dan catat di laporan bahwa standar paket tidak aktif. |
| `settings.json` | Gabung per key. Key yang belum ada di file user ditambahkan. `enabledPlugins` dan `extraKnownMarketplaces` digabung (punya user tetap, punya paket ditambahkan). `model`, `permissions`, dan `theme` milik user dipertahankan. `statusLine` dan `hooks`: ikuti jawaban pertanyaan 3. Untuk "Ganti", `statusLine` memakai versi paket dan entry hook paket **ditambahkan** ke array `hooks.PreToolUse`, hook lama user tidak dibuang. |
| `settings.local.json` | Gabung array `permissions.allow`, buang duplikat. |
| `agents/`, `skills/` yang bentrok | Jawaban "Ganti nama": ubah nama file atau folder milik user menjadi `<nama>-old` dan ubah juga field `name:` di frontmatter-nya, lalu pindahkan versi `.shared` ke nama asli. Jawaban "Pertahankan": hapus `.shared`-nya saja. |
| `statusline-command.sh`, `hooks/*.sh` | Ikuti jawaban pertanyaan 3. |

Setelah semua digabung, **hapus semua file `*.shared`** dan pastikan tidak ada yang tersisa:

```bash
find ~/.claude -name '*.shared' -not -path '*/projects/*' -print
```

Perintah itu harus tidak mencetak apa-apa.

## Langkah 5: dependency dan plugin (langsung pasang)

```bash
# hanya yang KURANG di Langkah 1; perintah per OS ada di tabel Platform
brew install jq rtk gh node     # macOS
```

`rtk` wajib karena `settings.json` memasang hook `rtk hook claude`. Tanpa rtk, hook itu gagal di setiap perintah Bash.

Plugin **sudah dipasang oleh installer** di Langkah 3 (lima plugin: `superpowers`, `frontend-design`, `code-simplifier`, `diagram-design`, `ponytail`), supaya user tinggal restart di akhir. Di sini cukup buktikan:

```bash
claude plugin list
```

Kelima plugin harus muncul. `superpowers` **wajib**: aturan memakainya untuk brainstorming design brief dan kerja subagent paralel. Kalau installer melaporkan `GAGAL` untuk sebuah plugin, pasang ulang sekarang dengan `claude plugin install <nama>@<marketplace>` dan tulis pesan error-nya di laporan kalau tetap gagal. Untuk profil terpisah, awali perintah `claude` dengan `CLAUDE_CONFIG_DIR=<path profil>`.

## Langkah 6: MCP server

Sumbernya `mcp-servers.example.json`. Tulis ke key `mcpServers` di `~/.claude.json` (untuk profil terpisah: `<profil>/.claude.json`). **Gabung, jangan timpa seluruh file.** Cadangkan dulu file itu. Server yang sudah ada dengan nama yang sama dibiarkan, kecuali `chrome-devtools` tanpa `--autoConnect`: tambahkan flag itu.

| Server | Status | Tindakan |
|---|---|---|
| `chrome-devtools` (dengan `--autoConnect`) | **Wajib** | Pasang tanpa bertanya. Dipakai untuk verifikasi tampilan di Chrome yang sedang dipakai user, termasuk halaman yang butuh login |
| `playwright` | **Wajib** | Pasang tanpa bertanya. Dipakai untuk E2E dan perekaman video |
| `clickup` (`https://mcp.clickup.com/mcp`) | **Recommended** | Pasang tanpa bertanya. Dipakai untuk membaca task dan acceptance criteria. Kalau user ternyata tidak memakai ClickUp, dia cukup tidak login |
| `claude-design`, `flownest-mcp` | Opsional | Jangan dipasang, cukup sebutkan di laporan akhir bahwa keduanya tersedia di `optionalMcpServers` |

## Langkah 7: verifikasi, dengan bukti

```bash
C=~/.claude    # ganti dengan path profil kalau terpisah
python3 -c "import json; json.load(open('$C/settings.json')); print('settings.json valid')"
bash -n $C/statusline-command.sh && echo "statusline sehat"
grep -c "__CONFIG_DIR__\|__CONFIG_JSON__" $C/settings.json $C/statusline-command.sh $C/AGENTS.md $C/e2e/README.md $C/docs/*.md
wc -l $C/AGENTS.md      # harus di bawah 500
grep -c "@AGENTS.md" $C/CLAUDE.md
grep -c "Feature E2E Test Report" $C/AGENTS.md
ls $C/templates/design-brief.html $C/templates/e2e-report-example/index.html $C/e2e/recorder.mjs $C/e2e/node_modules/playwright/package.json
find $C -name '*.shared' -not -path '*/projects/*' | wc -l
rtk --version && claude plugin list
```

Yang harus terjadi:

- Baris `grep -c` token menghasilkan `0` untuk semua file.
- `@AGENTS.md` ada di `CLAUDE.md` (hasil `1`), dan `AGENTS.md` memuat bagian E2E (hasil `1`). Kalau user memilih mempertahankan aturan lama, tulis itu di laporan.
- Keempat file di baris `ls` ada.
- Jumlah file `.shared` adalah `0`.

Buktikan hook pengaman benar-benar memblokir:

```bash
# Harus mencetak "deny"
echo '{"tool_name":"Bash","cwd":"'"$PWD"'","tool_input":{"command":"git push --force origin main"}}' \
  | bash ~/.claude/hooks/guard-git-push.sh | jq -r '.hookSpecificOutput.permissionDecision'
```

Buktikan perekam E2E jalan (sekitar 40 detik, memakai Chrome yang terpasang):

```bash
cd ~/.claude/e2e && node example/invite.e2e.mjs /tmp/e2e-example && node build-report.mjs /tmp/e2e-example
ls /tmp/e2e-example/media/*.webm | wc -l     # harus 4
```

Kalau salah satu bukti gagal, jangan lapor selesai. Cari penyebabnya dulu.

## Langkah 8: serahkan ke user, satu daftar

Tutup dengan laporan singkat: apa yang terpasang, apa yang digabung, cadangan apa yang dibuat, dan apa yang gagal. Lalu berikan **satu daftar** hal yang hanya bisa dilakukan user, berurutan:

1. **Nyalakan remote debugging di Chrome.** Buka `chrome://inspect/#remote-debugging`, centang "Allow remote debugging for this browser instance". Butuh Chrome 144 atau lebih baru. Saat agent pertama kali menyambung, Chrome menampilkan dialog, klik **Allow**. Kalau perintah browser terasa menggantung, dialog itulah yang sedang menunggu.
2. **Tutup Claude Code lalu buka lagi.** `settings.json`, hook, statusline, plugin, dan MCP hanya dibaca saat start.
3. **Ketik `/mcp`**, pilih `clickup`, lalu login lewat browser. `chrome-devtools` dan `playwright` harus berstatus connected tanpa login.
4. **`gh auth login`** kalau `gh auth status` menunjukkan belum login (pilih GitHub.com, HTTPS, lewat browser). Kalau ada lebih dari satu akun, sebutkan akun mana yang dipakai per repo, lihat `AGENTS.md` bagian "GitHub accounts".
5. **Coba hasilnya:** di sebuah repo, minta fitur kecil. Claude harus menawarkan design brief, dan setelah selesai menawarkan E2E dengan video.

## Profil terpisah (hanya kalau dipilih di Langkah 2)

Namanya dari user, polanya `~/.claude-<nama>`. Setelah `bash install.sh ~/.claude-<nama>`, profil itu butuh satu baris alias. File tujuannya mengikuti tabel Platform (contoh di bawah memakai `~/.zshrc`). Cek dulu `echo $SHELL` dan `grep -n "CLAUDE_CONFIG_DIR" ~/.zshrc`. Kalau alias dengan nama itu belum ada, tambahkan di baris paling bawah dengan `>>` (bukan `>`), lalu tunjukkan `tail -3 ~/.zshrc`:

```bash
echo "alias <nama>='CLAUDE_CONFIG_DIR=\$HOME/.claude-<nama> claude'" >> ~/.zshrc
```

Memilih profil terpisah sudah berarti setuju aliasnya dibuat, jadi tidak perlu bertanya lagi. Ingatkan user untuk menjalankan `source ~/.zshrc` atau membuka Terminal baru.

## Yang tidak ada di paket ini (disengaja)

- **Kredensial dan akun.** User login dengan akunnya sendiri.
- **Riwayat percakapan dan memori** (`projects/`, `sessions/`, `history.jsonl`).
- **Folder `plugins/`.** Plugin dipasang oleh installer dari marketplace-nya.
- **Aturan khusus project.** Paket ini hanya aturan global. Aturan project (lokasi dokumen, bahasa laporan, alur PR) ditulis di `AGENTS.md` masing-masing repo.
