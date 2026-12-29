# Dictor

**Мгновенный 100% локальный голосовой ввод для macOS (Apple Silicon) на базе [`tinyasr`](https://github.com/dkaraush/tinyasr).**  
Зажал клавишу -> сказал фразу -> отпустил -> готовый текст с пунктуацией вставился в любое окно за **~45 мс**.

> Если Dictor сэкономил тебе время — поставь **⭐ Star** этому репозиторию, это лучшая поддержка проекта!

---

## Почему Dictor

- **Молниеносный отклик (~45 мс после отпускания на Apple M3):** INT4-модель Zapformer (~36 МБ) работает нативно через ARM NEON / `i8mm` + Apple GCD на всех P-ядрах, а расшифровка идёт инкрементально *прямо пока ты говоришь*.
- **100% оффлайн и приватно:** никаких облаков, ключей API, подписок и телеметрии. Модели вшиты прямо внутрь релизного `.dmg`.
- **Русский, English, Українська** из коробки в одной модели (`en-ru-uk.tzf`), переключение в 1 клик в меню.
- **Чистый Push-to-Talk без конфликтов:** `Правый ⌘` (по умолчанию), `Правый ⌥` или `Левый ⌃ + ⌥`. Случайный `Правый ⌘ + C` тихо отменяет запись и не ломает копирование; `Esc` отменяет запись.
- **Глушит музыку и видео во время диктовки:** встроенный CoreAudio Mute выключает звук (YouTube, Spotify и т.д.) на время удержания клавиши и мгновенно возвращает его обратно.
- **Не портит буфер обмена:** сохраняет и восстанавливает твой буфер после вставки (и не затирает, если ты успел скопировать что-то новое).
- **Минимальный след:** нативный бинарник **1.3 МБ** без Python и Electron, микрофон включается *только* пока зажата клавиша (AirPods не застревают в HFP).

---

## Установка на macOS (Apple Silicon M1–M4, macOS 14+)

1. Скачай последний **`Dictor-vX.Y.Z-macOS-arm64.dmg`** из раздела [**Releases**](https://github.com/Oleg-Iakushev/dictor/releases).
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

Требуются macOS 14+ (Apple Silicon), Swift 6+ (Xcode Command Line Tools) и Rust (`cargo`):

```bash
git clone https://github.com/Oleg-Iakushev/dictor.git
cd dictor/macos

# 1. Собрать статическую библиотеку libtinyasr.a (зафиксированный коммит)
./Scripts/build-tinyasr.sh

# 2. Скачать модели в ~/Library/Application Support/Dictor/models/
./Scripts/setup-models.sh

# 3. Прогнать все тесты
swift run DictorTests

# 4. Собрать самодостаточный Dictor.dmg (с моделями внутри)
./Scripts/package-dmg.sh v1.0.0
```

---

## Архитектура

- [`docs/specs/dictor-spec.md`](docs/specs/dictor-spec.md) — кроссплатформенная спецификация (state machine, протокол PTT, правила вставки и mute).
- [`shared/test-vectors/`](shared/test-vectors/) — общие JSON test vectors для проверки идентичности поведения на macOS и Windows.
- [`macos/`](macos/) — нативный SwiftPM-проект (`CTinyASR` + `DictorCore` + `Dictor` + `DictorTests`).

---

## Лицензия и атрибуция

Распространяется под лицензией **GNU General Public License v3.0 or later** ([`LICENSE`](LICENSE)).

- Speech recognition engine & INT4 models: [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) / [`TelegramMessenger/TinyASR`](https://huggingface.co/TelegramMessenger/TinyASR) (GPL-3.0-or-later)
- Voice Activity Detection: [`Silero VAD`](https://github.com/snakers4/silero-vad) (MIT)
- Training corpus attribution: [`YODAS v3`](https://huggingface.co/datasets/espnet/yodas3) (ESPnet, CC BY 3.0)
