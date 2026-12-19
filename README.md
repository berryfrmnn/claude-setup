# Paket Setting Claude Code (v2)

Konfigurasi Claude Code siap pakai untuk macOS, Linux, dan Windows (lewat WSL atau Git Bash): aturan kerja tim, agent khusus, skill, template design brief, perekam E2E dengan video, statusline, plugin, dan MCP server.

## Cara memasang

Buka Claude Code di folder mana saja, lalu tempel kalimat ini:

> Clone https://github.com/berryfrmnn/claude-setup ke folder sementara, baca INSTALL.md di dalamnya, lalu kerjakan langkahnya sampai selesai.

Claude memasang semuanya sendiri. Dia hanya bertanya **satu kali**, dan hanya kalau kamu sudah punya setelan sendiri (file aturan, statusline, hook, atau agent bernama sama). Setiap pertanyaan sudah punya opsi **(Recommended)**: kalau ragu, pilih itu.

Tidak ada file kamu yang hilang. File lama yang diubah dicadangkan dulu sebagai `<file>.bak-<tanggal>`.

Mau memasang tanpa agent:

```bash
git clone https://github.com/berryfrmnn/claude-setup && cd claude-setup && bash install.sh
```

lalu ikuti `INSTALL.md` mulai Langkah 4.

**Memperbarui:** tempel kalimat yang sama lagi. File yang sudah identik dilewati, yang berubah digabung.

## Yang perlu kamu lakukan sendiri setelah itu

Claude akan menyebutkannya lagi di akhir pemasangan.

1. **Nyalakan remote debugging di Chrome:** buka `chrome://inspect/#remote-debugging`, centang "Allow remote debugging for this browser instance" (Chrome 144 ke atas). Saat Claude pertama kali menyambung, klik **Allow** di dialog Chrome.
2. **Tutup Claude Code lalu buka lagi.**
3. **Ketik `/mcp`**, pilih `clickup`, login lewat browser.
4. **`gh auth login`** kalau belum pernah.

## Isi paket

| Bagian | Gunanya |
|---|---|
| `AGENTS.md` | Semua aturan kerja global. Ditaruh di `AGENTS.md` supaya harness lain (Codex, Cursor, Copilot) ikut membacanya |
| `docs/` | Rincian aturan (design brief, E2E, Feature Map, verifikasi). `AGENTS.md` dijaga di bawah 500 baris dan menyebut kapan tiap dokumen wajib dibaca |
| `CLAUDE.md` | Hanya penunjuk yang meng-import `AGENTS.md`. Aturan baru ditulis di `AGENTS.md`, bukan di sini |
| `templates/design-brief.html` | Contoh design brief standar: ringkasan, task dan AC, keputusan, flowchart, sequence, ERD, mockup, skenario negatif. Buka di browser untuk melihat hasilnya |
| `templates/e2e-report-example/` | Contoh laporan E2E dengan video, chapter, dan screenshot |
| `e2e/` | Perekam E2E (`recorder.mjs`) dan pembuat laporan (`build-report.mjs`). Sekali jalan menghasilkan video, screenshot, dan hasil per langkah. Lihat `e2e/README.md` |
| `agents/` | 9 agent khusus: Go, JS, Python, Flutter, UI/UX, design review, QA, security, technical writer |
| `skills/` | 30 skill (React, Go, Python, Flutter, Playwright, UX heuristics, test case, security) |
| `settings.json` | Model, statusline, hook pengaman git, hook rtk, 5 plugin |
| `hooks/guard-git-push.sh` | Menolak force push dan push langsung ke branch terlindungi |
| `mcp-servers.example.json` | `chrome-devtools` dan `playwright` (wajib), `clickup` (disarankan), dua lainnya opsional |

## Apa yang berubah pada cara kerja Claude

Setelah terpasang, Claude akan bertanya dengan pilihan di saat-saat berikut. Opsi yang disarankan selalu di urutan pertama.

| Saat | Pertanyaan | Recommended |
|---|---|---|
| Kamu minta fitur baru tanpa menyebut brief | Mau design brief dulu? | Ya, tulis brief |
| Fitur selesai dikerjakan | Mau E2E dengan video dan laporan HTML? | Ya, dengan video |
| Sebelum commit atau PR | Jalankan code review medium dan security audit? | Code review medium |
| Selesai E2E atau smoke test | Simpan skenarionya sebagai automation test? | Ya |
| Perlu branch baru | Nama branch untuk fitur ini? | Satu branch per fitur sampai rilis |
| Repo belum punya folder `docs/` | Buat `docs/`? | Ya |
| Perubahan menyentuh query database | Catat index di `docs/db-index/<fitur>.md`? | Ya |

Design brief selalu dimulai dari `templates/design-brief.html`, jadi tampilannya seragam. Laporan E2E selalu memuat kasus positif **dan** negatif, dan setiap skenario dipetakan ke task dan acceptance criteria (ClickUp, Jira, atau Flownest) kalau ada.

Aturan menulis kode yang ikut berlaku: nama variabel yang terbaca (`user`, `users`, `product`, bukan `u`, `p`), file kode baru maksimal 1000 baris, komentar maksimal 3 baris (disarankan 1), dan kerja dibagi ke subagent secara paralel dengan sesi utama sebagai orchestrator.

Mau mengubah template? Minta Claude mengubah `templates/design-brief.html` atau `e2e/build-report.mjs` di folder profilmu. Brief dan laporan berikutnya mengikuti.

## Tiga jenis dokumen

| Dokumen | Kapan | Menjawab |
|---|---|---|
| **Design brief** (`docs/<fitur>/index.html`) | Sebelum fitur dibangun | Kita mau bangun apa dan kenapa |
| **Feature Map** (`docs/maps/<fitur>.md`) | Sebelum menyentuh kode yang sudah ada | Fitur ini sekarang ada di mana |
| **Laporan E2E** (`docs/reports/<FITUR>/index.html`) | Setelah implementasi diuji | Sudah terbukti jalan atau belum |

## Catatan

- **Pakai langganan Claude, bukan API key.** Saat `/login` pilih "Claude account with subscription". Kalau header menampilkan "API Usage Billing", yang terpakai adalah API key.
- **`rtk` wajib** (cara pasang per OS ada di `INSTALL.md` bagian Platform). Tanpa itu hook di `settings.json` gagal di setiap perintah Bash. Kalau rtk tidak tersedia di OS kamu, Claude akan mencabut hook itu saat memasang.
- **Platform:** paket ini diuji di macOS. Di Linux dan Windows script-nya memakai bash yang sama, tapi belum diuji langsung. Di Windows, pakai WSL (disarankan) atau Git Bash, bukan PowerShell atau CMD.
- **Aturan khusus project** (lokasi dokumen, bahasa laporan, alur PR) tidak ada di paket ini. Tulis di `AGENTS.md` repo masing-masing. Kalau bertentangan dengan aturan global, aturan project yang menang.
- Paket ini tidak memuat kredensial, riwayat percakapan, atau memori.
