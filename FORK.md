# NFSU2 VR: наш форк

Форк [DR-89/nfsu2-vr](https://github.com/DR-89/nfsu2-vr) (база `aa22e04`, 0.7.2-dev, 2026-11-10).
Начат 2026-11-29.

**Цели:**
1. Руль Logitech G923 PS проводом к Quest 3: оси, педали, кнопки, FFB.
2. Стабильные 72 FPS в гонках на Quest 3.

## Почему этот форк, а не nfsu2-recompiled

Сравнение от 2026-11-29. Android-рекомпайл PC-версии (codepdbh/nfsu2-recompiled) выдаёт 35-51 FPS **в моно** при
1170×540 на Snapdragon 8 Gen 3. Его узкое место CPU: D3DX effect state и мост D3D9 → DXVK. Для VR пикселей нужно
примерно в 9 раз больше, а draw calls вдвое, поэтому быстрее он не станет. VR пришлось бы писать с нуля.

## Руль

Что уже есть в соседних проектах (с 2026-11-29 NFSU1 вынесен из Wheel VR в отдельный проект NFSU VR):

| Что | Где |
|---|---|
| SDL2 lg4ff-драйвер для G923, база `release-2.32.10` (та же, что здесь) | NFSU VR: `patches/sdl2-g923-lg4ff.diff` |
| Патч готового APK заменой `libSDL2.so`, проверен в NFSU1 | NFSU VR: `tools/nfsu-wheel/build.sh` |
| Библиотека на `SDL_hid_*` без форка SDL | Wheel VR: `external/lg4ff-hid` |
| Интеграция на стороне игры (NFSU1) | NFSU VR: PR DR-89/nfsu-vr#2, ветка `usb-racing-wheel` |

Android-нюансы, которые нужно учесть: HIDAPI на Android выключен по умолчанию, `hid_set_nonblocking` возвращает -1,
нужен хинт `SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1` (иначе потеря фокуса отпускает USB и FFB падает).

Шаги:
- [x] 1. Патч официального APK 0.7.2-dev нашей `libSDL2.so`: руль как game controller. **Проверен в игре 2026-11-29**
      (`tools/nfsu2-wheel/build.sh` → `build/wheel/NFSU2VR-wheel.apk`): mode switch, `lg4ff ready`, `[VR] gamepad
      connected: Logitech G923`, пользователь подтвердил «всё работает».
      Отличия от NFSU1: настройки из `NFSU2VR/vr-settings.ini`; лепестки на X/Y (в NFSU2 это upshift/downshift),
      правый стик не трогаем, он отвечает за действия карьеры. Передачи переключаются только при ручной коробке.
      Подпись не официальная: официальный APK придётся удалить, вместе с ним пропадут импортированные данные.
- [ ] 2. Из исходников: снять фильтр `SDL_IsGameController` (`android/runtime/quest_vr_runtime.inc:309`), отдельные
      оси газа и тормоза, компенсация 24 % deadzone (здесь уже есть для руля руками, 0.3.1-dev), виртуальный руль
      синхронно с физическим.
- [ ] 3. FFB: центровка от скорости и демпфер, потом удары из Xbox-вибрации, потом self-aligning torque из физики.
- [ ] 4. PR в upstream (issue [#2](https://github.com/DR-89/nfsu2-vr/issues/2)).

## Производительность

Исходные данные из `android/README.md` (замеры автора на Quest 3, 1680×1760 на глаз):
- С разблокировкой 60 FPS медиана 36-38 FPS, окна 19-52 FPS.
- В плотных сценах GPU тратит 19-22 мс на main image и ~4 мс на отражения, примерно 40 render pass за кадр.
- `NFSU2_VR_72FPS=1` переключает дисплей на 72 Гц, но кадр в 13,9 мс не укладывается.
- Уже пробовали: fixed foveation (был регресс в меню), uniform reuse между глазами, load clears, single shader.

Наш замер 2026-11-29 (релиз 0.7.2-dev как есть, 90 Гц): гонка **17-32 FPS**, GPU 30-49 мс/кадр, CPU draw 10-33 мс.
Причина: все принятые автором оптимизации в релизе выключены (opt-in через `files/quest-env.txt`).
`android/quest-env-fast.txt` (с 2026-12-02 `android/performance.env`, вшит в APK) включает их (multiview, foveation, specializations, bulk pushbuffer, 72 Гц); на шлеме
записан, флаги подтверждены в логе. **Замер 2026-11-29** (одна и та же карьера, свободная езда, не идентичный
маршрут): без конфига 11 окон, медиана **23 FPS** (16-32); с конфигом 62 окна, медиана **38 FPS** (30-52), GPU медиана
24,5 мс, CPU draw 4-14 мс. Кадр ≈ время GPU: упор в GPU. Один кадр 162 мс (похоже на известный таймаут flip у автора). У автора с похожим набором: 27-75 FPS, ~45 в среднем.
Следующие простые шаги: `NFSU2_VR_RESOLUTION=0.75` (1260x1320), QGO только CPU/GPU level (не разрешение).

**Перенос из NFSU1 VR (2026-12-02, ветка `quest-perf-port`, на шлеме не проверен).** В NFSU1 те же шаги подняли
кокпит с 40 до 70 FPS при полном разрешении. Перенесено всё из `docs/nfsu2-handoff.md` NFSU1: вывод XR одной
отрисовкой, мипы, инстансинг с multiview, отложенные очистки, кольца фовеации, загрузки до кадра, куб между
проходами, blur вполовину, отражения и зеркало реже (своя обёртка `sub_000ADF60`), потоковые текстуры, поток записи
Vulkan. Профиль теперь вшит в APK (`android/performance.env`), `quest-env-fast.txt` удалён; старый
`files/quest-env.txt` на шлеме нужно удалить (в нём `RECOMP_VK_INSTANCE=0`). Подробности и статус по шагам:
[docs/nfsu1-perf-port.md](docs/nfsu1-perf-port.md). Замеры: `tools/quest-perf/race.sh`.

Направления (не проверены):
- **Multiview** (`VK_KHR_multiview`): оба глаза за один проход, вдвое меньше CPU на draw calls и смены состояния.
- **Application SpaceWarp** (`XR_FB_space_warp`): рендер 36 FPS с экстраполяцией до 72. Нужны motion vectors и depth.
- Динамическое разрешение глаза по времени GPU кадра.
- Свой профиль: `NFSU2_VR_GPU_PROFILE=1`, `simpleperf`, OVR Metrics.

## Данные игры

Образ пользователя `~/Downloads/NFS-U2_ENG-RUStext.iso` (XISO, сборник с меню, `eng.xbe`/`rus.xbe`, рядом Burnout 3)
проверен 2026-11-29: `eng.xbe` равен эталонному `default.xbe`, все `ZZDATA*.BIN` и `ZDIR.BIN` совпадают, только у
`ZZDATA2.BIN` в конец дописан русский текст (первые 248 778 752 байта как в оригинале).
`tools/nfsu2-wheel/make_retail_zip.py` собирает из него точный набор NTSC-U →
`build/gamedata/NFSU2-Xbox-NTSC-U.zip` (2,4 ГБ, все 12 хешей манифеста сходятся). Этот ZIP подходит и импортёру
на Quest, и для `tools/regen.py` при сборке из исходников.

**Импортёр терпимее к сборникам (2026-11-29).** Импортёр (`GameDataImporter`, собирается без Gradle через
`tools/nfsu2-wheel/build-java.sh` и подменяет `classes4.dex`) ставит на шлем по-прежнему только эталонные байты,
но находит их в большем числе вариантов: исполняемый файл берётся из любого `*.xbe` рядом с `NFSUNDER`, если его
хеш эталонный (ставится как `default.xbe`); файлы данных могут быть длиннее эталона (читается эталонная длина,
сверяется хеш). Твой ISO теперь импортируется напрямую: на Маке `RetailImportSmoke` прошёл, 12 файлов.
EU (PAL) и PC так не заработают: код игры перекомпилирован из NTSC-U `default.xbe`, другой exe значит другую
перекомпиляцию. Если когда-нибудь будет дамп PAL, сначала сравнить его `default.xbe` и `ZZDATA*` с NTSC-U.

## Открытые вопросы

- ~~Сборка на Маке~~: `tools/build-quest.sh` (2026-12-02). Перед ней `tools/regen.py game` (игра в `game/`,
  можно ссылкой на `build/gamedata/stage`). Поверх wheel-APK: `--sdl build/wheel/SDL2/build-android/libSDL2.so
  --keystore ~/.android/wheelvr-debug.keystore`.
