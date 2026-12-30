<div align="center">

![Dictor — Локальный голосовой ввод для macOS](docs/assets/social-preview.png)

# Dictor

**Зажал `Правый ⌘` → сказал фразу → отпустил → готовый текст с пунктуацией вставился за ~45 мс.**  
Бесплатный 100% оффлайн голосовой ввод для macOS (Apple Silicon) на базе [`tinyasr`](https://github.com/dkaraush/tinyasr).

[English](README.md) · **Русский** · [Для AI-агентов (`llms.txt`)](llms.txt)

[![Скачать macOS DMG](https://img.shields.io/github/v/release/Oleg-Iakushev/dictor?label=Download%20macOS%20DMG&style=for-the-badge&color=0A84FF)](https://github.com/Oleg-Iakushev/dictor/releases/latest)
[![macOS 14+ Apple Silicon](https://img.shields.io/badge/macOS%2014%2B-Apple%20Silicon-111111?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/Oleg-Iakushev/dictor/releases/latest)
[![GitHub Stars](https://img.shields.io/github/stars/Oleg-Iakushev/dictor?style=for-the-badge&color=F59E0B)](https://github.com/Oleg-Iakushev/dictor/stargazers)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-2EA043?style=for-the-badge)](LICENSE)

</div>

---

![Интерфейс Dictor на macOS — меню-бар, онбординг и плавающий HUD записи](docs/assets/showcase-ru.png)

---

## Почему Dictor

- **⚡ Молниеносный отклик (~45 мс на Apple M3):** INT4-модель Zapformer (~36 МБ) работает нативно через ARM NEON / `i8mm` + Apple GCD на всех P-ядрах, а расшифровка идёт *прямо пока ты говоришь*.
- **🔒 100% оффлайн и бесплатно:** никаких облаков, ключей API, подписок и телеметрии. Модели вшиты прямо внутрь `.dmg`.
- **🌍 3 языка диктовки + RU/EN интерфейс:** **Русский, English, Українська** из коробки в одной модели с автоматической пунктуацией (`tinypar`). Интерфейс сам подстраивается под язык macOS (и переключается в меню без перезапуска).
- **⌨️ Push-to-Talk без конфликтов:** `Правый ⌘` (по умолчанию), `Правый ⌥` или `Левый ⌃ + ⌥`. Случайный `Правый ⌘ + C` тихо отменяет запись и не ломает копирование; `Esc` отменяет запись.
- **🔇 Авто-мьют музыки и видео:** нативный CoreAudio Mute глушит YouTube/Spotify на время диктовки и возвращает звук в момент отпускания клавиши.
- **📋 Бережный буфер обмена:** сохраняет и возвращает твой буфер обмена после вставки (даже при нескольких быстрых диктовках подряд).
- **🎧 Дружелюбен к AirPods + автообновления в 1 клик:** микрофон включается *только* пока зажата клавиша (бинарник 1.3 МБ, ~90 МБ RAM). Подписанные EdDSA обновления через Sparkle прямо из меню.

---

## Установка на macOS (Apple Silicon M1–M4, macOS 14+)

1. Скачай последний **`Dictor-vX.Y.Z-macOS-arm64.dmg`** из раздела [**Releases**](https://github.com/Oleg-Iakushev/dictor/releases/latest).
2. Открой `.dmg` и перетащи **Dictor** в папку **Программы (`Applications`)**.
3. Запусти **Dictor** и пройди 2 шага настройки (**Микрофон** → **Универсальный доступ**).
   - *Примечание про Gatekeeper:* приложение open-source с ad-hoc подписью. При первом запуске разреши его в **Системные настройки → Конфиденциальность и безопасность → «Всё равно открыть»** (или выполни один раз в Терминале: `xattr -cr /Applications/Dictor.app`).
4. Зажми **Правый `⌘`**, скажи фразу и отпусти!

---

<details>
<summary><strong>🛠️ Сборка из исходников и Windows</strong></summary>

Требуются macOS 14+ (Apple Silicon), Swift 6+ (Command Line Tools) и Rust (`cargo`):

```bash
git clone https://github.com/Oleg-Iakushev/dictor.git
cd dictor/macos

./Scripts/build-tinyasr.sh        # Собрать статическую libtinyasr.a (зафиксированный коммит)
./Scripts/setup-models.sh         # Скачать en-ru-uk.tzf, silero_vad.onnx, tinypar.tpar
swift run DictorTests             # Прогнать все тесты
./Scripts/package-dmg.sh v1.4.0   # Собрать самодостаточный Dictor.dmg
```

Windows-версия (нативный Rust-бинарник `.exe` поверх `tinyasr` + Win32/WASAPI по единой спецификации [`docs/specs/dictor-spec.md`](docs/specs/dictor-spec.md)) — в разработке. См. [`windows/README.md`](windows/README.md).

</details>

---

## Лицензия и атрибуция

Распространяется под лицензией **GNU General Public License v3.0 or later** ([`LICENSE`](LICENSE)).

- Speech recognition engine & INT4 models: [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) / [`TelegramMessenger/TinyASR`](https://huggingface.co/TelegramMessenger/TinyASR) (GPL-3.0-or-later)
- Voice Activity Detection: [`Silero VAD`](https://github.com/snakers4/silero-vad) (MIT)
- Training corpus attribution: [`YODAS v3`](https://huggingface.co/datasets/espnet/yodas3) (ESPnet, CC BY 3.0)
