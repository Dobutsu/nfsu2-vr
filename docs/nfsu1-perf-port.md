# Перенос оптимизаций Quest 3 из NFSU1 VR

Источник: `~/orca/workspaces/NFSU VR/main/docs/nfsu2-handoff.md` (Dobutsu/nfsu-vr, `main` = 355e29d).
Начат 2026-12-02.

## Как переносили

VR-рендерер NFSU1 до правок (`nv2a_vk_vr.c` на 00c1746^) и `nv2a_vk.c` NFSU2 отличались на ~200 строк, поэтому все
правки рендерера взяты одним трёхсторонним слиянием (`git merge-file`, база 00c1746^ -> NFSU1 origin/main):
`nv2a_vk.c`, `quest_cockpit_vk.inc`, `quest_xr.c`, `quest_xr.h`, новый `quest_xr_present_vk.inc`.
Конфликтов 8, все в загрузке текстур (у NFSU2 есть подмена texpacks/винилов со своим размером):

- подменённая текстура всегда с одним уровнем (паки без мипов), её не переводим в потоковые;
- `tex_upload_levels` берёт размеры уровня 0 из `gpu_w/gpu_h` (для обычных равны `w/h`).

`quest_copchase_vk.inc` (только NFSU2) переведён на `pass_begin/pass_end` и `pipeline_rendering`, как кокпит,
иначе запасной путь VkRenderPass для Quest 2 ломался бы на нём.

## Шаги

| # | Шаг | Флаг | Статус |
|---|---|---|---|
| 0 | Сборка APK на Маке | `tools/build-quest.sh` | готово, собирается |
| 0 | Профиль вшит в APK | `android/performance.env` | готово (`quest-env.txt` на шлеме перекрывает) |
| 1 | Вывод глаз одной отрисовкой | `NFSU2_VR_XR_DRAW` | слито |
| 2 | Мипы | `RECOMP_VK_MIPS`, `_ANISO`, `_LOD_BIAS` | слито |
| 3 | Инстансинг с multiview | `RECOMP_VK_INSTANCE=1`, `NFSU2_VR_MULTIVIEW_INSTANCES=1` | слито, в профиле; `setenv(RECOMP_VK_INSTANCE=0)` убран |
| 4 | Отложенные очистки | `NFSU2_VR_DEFER_CLEAR` | слито |
| 5 | Кольца фовеации | `NFSU2_VR_FOV_*` | слито |
| 6 | Загрузки в своём CB | `NFSU2_VR_UPLOAD_CB` | слито |
| 7 | Куб между проходами | `NFSU2_VR_CUBE_EARLY` | слито |
| 8 | Blur вполовину | `NFSU2_VR_BLUR_SCALE=0.5` | слито, в профиле; размер 320 в NFSU2 не проверен по CSV |
| 9 | Отражения и зеркало реже | `NFSU2_VR_ENVMAP_EVERY=3`, `NFSU2_VR_MIRROR_EVERY=2` | своя обёртка `sub_000ADF60` (см. ниже) |
| 10 | Потоковые текстуры | `NFSU2_VR_STREAM_TEX` | слито (включается само, если текстура меняется каждые <=4 кадра) |
| 11 | Поток записи Vulkan | `RECOMP_VK_THREAD=1` | слито, в профиле |
| - | Запасной VkRenderPass (Quest 2) | `RECOMP_VK_RENDER_PASS` | слито, на Quest 2 не проверялось |

## Шаг 9 в NFSU2

- Таблица eView: база 0x3F5AC0, шаг 0x70, байт включения +8 (как в NFSU1). Зеркало = вид 3 (0x3F5C10), грани
  динамического куба = виды 16-21 (0x3F61C0..0x3F63F0, включаются один раз в `sub_000A3BC0`).
- Рендер: `sub_000ADF60` (метка PIX «World Render», из главного цикла `sub_000AEA90` в состояниях 3 и 6). В гонке
  обходит виды 16-21 и пропускает вид с нулевым +8 (0xAE150), зеркало пропускает по 0x3F5C18 (0xAE230).
- Обёртка в `src/recomp_manual.c` гасит байты только на время вызова и только в гонке (0x428E34 == 6).

## Отличия от handoff

- `RECOMP_PAD_CMD` в NFSU2 не было (handoff ошибался): перенесён в `usb_gamepad.c` из NFSU1.
- `tools/collect-runtime-notices.py`: путь NDK `windows-x86_64` заменён поиском, как в NFSU1.
- `tools/quest-perf/menu-nfsu2.sh`: черновик меню до старта Quick Race, на шлеме не проверен.

## Открыто

- Проверка на шлеме: меню и гонка (цвета вывода XR, мипы вдали, отражения машины, зеркало кабины, копчейз).
- Замеры A/B по шагам (`tools/quest-perf/race.sh`), старый `files/quest-env.txt` на шлеме удалить (в нём
  `RECOMP_VK_INSTANCE=0`).
- Размеры буферов blur/bloom NFSU2 по CSV проходов (`race.sh cap`), подобрать `NFSU2_VR_BLUR_SCALE`.
