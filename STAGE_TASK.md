# Задача: новая сцена боя «ночная дача» (2.5D из картинки)

Проект: Godot 4.7, Forward+. Сцена боя: `res://scenes/minigames/night_garden_fight.tscn`.
Подробности подхода, подводные камни и таблица калибровки: `res://stage/SPEC.md`.

Уже лежит в проекте и проверено (Godot 4.4.1, на атласах Тёмыча и Кота):
- `res://stage/shaders/*` и `res://stage/scripts/*` — готовый код. **Не переписывать.**
- `res://stage/art/bg_dacha_night.png` — фон 4406×1888.

Делай по шагам. После каждого шага запусти сцену боя, сделай скриншот, опиши, что изменил, и жди моего «дальше».

## Шаг 1. Импорт

1. Открой проект, дождись импорта. В Output не должно быть `SHADER ERROR` и `Parse Error` по `res://stage/`.
2. Импорт `res://stage/art/bg_dacha_night.png`: `Compress > Mode = Lossless`, `Mipmaps > Generate = On`. Reimport.

## Шаг 2. Старая арена (`res://scenes/minigames/night_garden_yard.tscn`)

1. Поставь `visible = false` узлам: `Environment` (и убери у него `environment`, чтобы не конфликтовал), `Terrain`, `Architecture`, `Props`, `Vegetation`, `Lighting`. Не удаляй.
2. `FightLane.position = (0, 0, 0)` (было `(0, 0, 1.2)`). Новая сцена рассчитана на бойцов на z = 0.
3. `FightLane/LeftLimit.position.x = -3.6`, `FightLane/RightLimit.position.x = 3.6`. Шире нельзя: за краем картинки нет изображения.
4. `Camera3D`:
   - скрипт заменить на `res://stage/scripts/stage_camera.gd` (старый `night_garden_camera.gd` не удалять, просто отцепить);
   - `position = (0, 1.1, 5.9)`, `rotation = (0, 0, 0)`, `fov = 30`, `near = 0.05`, `far = 200`, `keep_aspect = KEEP_HEIGHT`.

## Шаг 3. Сцена боя (`res://scenes/minigames/night_garden_fight.tscn`)

1. Добавь дочерний узел корня `Node3D` с именем `Stage` и скриптом `res://stage/scripts/stage_setup.gd`. Поля:
   - `Bg Texture` = `res://stage/art/bg_dacha_night.png`
   - `Seam Row` = `0.68`
   - `Rest Camera Position` = `(0, 1.1, 5.9)`, `Camera Fov Deg` = `30`
   - `Fighter A` = `Player/Sprite3D`, `Fighter B` = `Opponent/Sprite3D`
   - `Camera` = `Arena/Camera3D`
   - `Porch X` = `-0.3`, `Post Canvas Layer` = `5`
2. `HUD` (CanvasLayer): `layer = 10`. Иначе виньетка и зерно лягут на HUD.
3. `Player/Shadow` и `Opponent/Shadow`: `visible = false`. Тени теперь рисует `FighterLighting`.
4. Остальное у бойцов не трогать: `arena_duelist.gd` сам ставит `texture`, `flip_h`, `pixel_size`, `offset`, `modulate`. Шейдер это поддерживает, включая атласы и мигание при ударе.

## Шаг 4. Геймплей (`res://scripts/minigames/arena_fight.gd`), минимальные правки

1. **Максимальная дистанция между бойцами 4.3 м** (иначе один уходит за край кадра). В `_move_pair` после вычисления `next_left`/`next_right` и проверки на `gap`: если `next_right - next_left > 4.3`, отменить шаг того, кто увеличивает дистанцию (вернуть его к текущей позиции). Толкать соперника нельзя. Константу назови `MAX_SEPARATION := 4.3`.
2. **Тряска камеры** в `_show_impact`: получить `$Arena/Camera3D` как `StageCamera` и вызвать `add_shake(...)`: сильный удар `1.0`, лёгкий `0.45`, блок `0.15`. Если в `_show_impact` нет нужной информации, сделай это там, где определяется тип попадания.
3. Больше в геймплее ничего не менять.

## Шаг 5. Проверка и калибровка

Скриншоты: (а) старт раунда, (б) бойцы у правой границы, (в) бойцы у левой границы, (г) момент сильного удара.

Ожидаемо:
- в покое фон совпадает с картинкой, бойцы стоят на газоне, ступни в траве;
- под ногами мягкая тень, у края силуэта справа тонкая холодная подсветка;
- окна и фонарь светятся, у земли лёгкий туман, летают светлячки;
- при движении камеры края картинки не видны;
- HUD без виньетки;
- в Output строка `StageSetup: wall_z = ..., max_pan = ...` (ожидаемо `max_pan ≈ 1.5`).

Если что-то не так, смотри таблицу калибровки в `res://stage/SPEC.md`, раздел «Шаг 6». Меняй только параметры из таблицы. Код в `res://stage/` не правь: если он не работает, пришли ошибку.
