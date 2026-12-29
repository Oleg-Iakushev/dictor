<div align="center">

![Dictor — Локальный голосовой ввод для macOS](docs/assets/social-preview.png)

# Dictor

**Мгновенный 100% локальный голосовой ввод для macOS (Apple Silicon) на базе [`tinyasr`](https://github.com/dkaraush/tinyasr).**  
Зажал клавишу -> сказал фразу -> отпустил -> готовый текст с пунктуацией вставился в любое окно за **~45 мс**.

[English](README.md) · **Русский** · [Для AI-агентов (`llms.txt`)](llms.txt)

[![Скачать macOS DMG](https://img.shields.io/github/v/release/Oleg-Iakushev/dictor?label=Download%20macOS%20DMG&style=for-the-badge)](https://github.com/Oleg-Iakushev/dictor/releases/latest)
[![Скачивания](https://img.shields.io/github/downloads/Oleg-Iakushev/dictor/total?label=Downloads&style=for-the-badge&color=success)](https://github.com/Oleg-Iakushev/dictor/releases)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg?style=for-the-badge)](LICENSE)

> Если Dictor сэкономил тебе время — поставь **⭐ Star** этому репозиторию, это лучшая поддержка проекта!

</div>

---

## Почему Dictor

- **Молниеносный отклик (~45 мс после отпускания на Apple M3):** INT4-модель Zapformer (~36 МБ) работает нативно через ARM NEON / `i8mm` + Apple GCD на всех P-ядрах, а расшифровка идёт инкрементально *прямо пока ты говоришь*.
- **100% оффлайн и приватно:** никаких облаков, ключей API, подписок и телеметрии. Модели вшиты прямо внутрь релизного `.dmg`.
- **Русский, English, Українська** из коробки в одной модели (`en-ru-uk.tzf`), переключение в 1 клик в меню.
- **Чистый Push-to-Talk без конфликтов:** `Правый ⌘` (по умолчанию), `Правый ⌥` или `Левый ⌃ + ⌥`. Случайный `Правый ⌘ + C` тихо отменяет запись и не ломает копирование; `Esc` отменяет запись.
- **Глушит музыку и видео во время диктовки:** встроенный CoreAudio Mute выключает звук (YouTube, Spotify и т.д.) на время удержания клавиши и мгновенно возвращает его обратно.
- **Не портит буфер обмена:** сохраняет и восстанавливает твой буфер после вставки (и не затирает, если ты успел скопировать что-то новое).
- **Минимальный след:** нативный бинарник **1.3 МБ** (~80–105 МБ RAM вместе с моделью, идеально для 8 GB Mac), микрофон включается *только* пока зажата клавиша (AirPods не застревают в HFP).

---

## Установка на macOS (Apple Silicon M1–M4, macOS 14+)

1. Скачай последний **`Dictor-vX.Y.Z-macOS-arm64.dmg`** из раздела [**Releases**](https://github.com/Oleg-Iakushev/dictor/releases/latest).
2. Открой `.dmg` и перетащи **Dictor** в папку **Программы (`Applications`)**.
3. Запусти **Dictor**.
   - *Примечание про Gatekeeper:* приложение распространяется бесплатно без платной подписи Apple Developer ID. Если macOS предупредит о неизвестном разработчике — открой **Системные настройки -> Конфиденциальность и безопасность -> «Всё равно открыть»** (или выполни один раз в Терминале: `xattr -cr /Applications/Dictor.app`).
4. В окне приветствия выдай два разрешения: **Микрофон** и **Универсальный доступ (Accessibility)**. Окно закроется само, как только оба доступа активны.
5. Зажми **Правый `⌘`**, скажи фразу и отпусти!

---

## Windows

Windows-версия (нативный Rust-бинарник `.exe` поверх `tinyasr` + Win32/WASAPI по единой спецификации [`docs/specs/dictor-spec.md`](docs/specs/dictor-spec.md)) — в разработке. См. [`windows/README.md`](windows/README.md).

---

## Сборка из исходников (macOS)

Требуются macOS 14+ (Apple Silicon), Swift 6+ (Command Line Tools) и Rust (`cargo`):

```bash
git clone https://github.com/Oleg-Iakushev/dictor.git
cd dictor/macos

./Scripts/build-tinyasr.sh        # Собрать статическую libtinyasr.a (зафиксированный коммит)
./Scripts/setup-models.sh         # Скачать en-ru-uk.tzf, silero_vad.onnx, tinypar.tpar
swift run DictorTests             # Прогнать все тесты
./Scripts/package-dmg.sh v1.0.0   # Собрать самодостаточный Dictor.dmg
```

---

## Лицензия и атрибуция

Распространяется под лицензией **GNU General Public License v3.0 or later** ([`LICENSE`](LICENSE)).

- Speech recognition engine & INT4 models: [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) / [`TelegramMessenger/TinyASR`](https://huggingface.co/TelegramMessenger/TinyASR) (GPL-3.0-or-later)
- Voice Activity Detection: [`Silero VAD`](https://github.com/snakers4/silero-vad) (MIT)
- Training corpus attribution: [`YODAS v3`](https://huggingface.co/datasets/espnet/yodas3) (ESPnet, CC BY 3.0)
