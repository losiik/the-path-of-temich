# «Ночной двор» — исходники окружения

Новая игровая арена — res://scenes/minigames/night_garden_yard.tscn. Исходная арена доступна как res://scenes/minigames/night_garden_arena.tscn. Сцена боя подключает окружение как дочернюю сцену Arena.

Положение дома, крыльца, хвойных деревьев и лестницы основано на ночном референсе. Геометрия дома, крыльца, лестницы, крупной сосны и клевера подготовлена для проекта. Объекты и текстуры загружаются с диска.

## Сторонние материалы и модели

Все перечисленные ресурсы выпущены под CC0 1.0.

| Ресурс | Автор | Использование и адаптация |
|---|---|---|
| [Wooden Rough Planks](https://polyhaven.com/a/wooden_rough_planks) | Rob Tuytel | Дерево фасада и крыльца. Тёплая коррекция albedo, UV по брёвнам, нормали и ARM |
| [Roof 09](https://polyhaven.com/a/roof_09) | Rob Tuytel | Карты покрытия для отдельных рядов кровли. Приглушённый цвет и умеренная сила нормалей |
| [Rock Boulder Cracked](https://polyhaven.com/a/rock_boulder_cracked) | Dario Barresi, Dimitrios Savva | PBR-карты геометрии цоколя |
| [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) | Rico Cilliers, Rob Tuytel | Карты коры и фототекстура хвои. Фрагмент атласа выделен с альфа-маской для новой сетки ветвей |
| [Pine Sapling Small](https://polyhaven.com/a/pine_sapling_small) | Rico Cilliers, Rob Tuytel | Варианты хвойных для переднего и дальнего планов. Упрощение сетки, локальные масштабы и тонирование |
| [Fir Sapling](https://polyhaven.com/a/fir_sapling) | Rico Cilliers, Rob Tuytel | Три варианта переднего плана в роли декоративной изгороди. Сужение и вытягивание крон, упрощение сетки, alpha-cutout |
| [Tree Small 02](https://polyhaven.com/a/tree_small_02) | Rico Cilliers | Лиственные деревья в глубине. Упрощение сетки и alpha-cutout |
| [Wild Rooibos Bush](https://polyhaven.com/a/wild_rooibos_bush) | James Ray Cock, Jenelle van Heerden | Пять форм для кустарников и изгороди. Упрощение сетки, alpha-cutout, масштаб и тонирование |
| [Fern 02](https://polyhaven.com/a/fern_02) | Rico Cilliers, Rob Tuytel | Группы папоротников вдоль фасада и ограды |
| [Rock 07](https://polyhaven.com/a/rock_07) | Jenelle van Heerden | Небольшие камни, упрощение сетки |
| [Grass Bermuda 01](https://polyhaven.com/a/grass_bermuda_01) | Rico Cilliers | Несколько форм травы, MultiMesh, альфа-отсечение и лёгкий ветер |
| [Forest Ground 04](https://polyhaven.com/a/forest_ground_04) | Rob Tuytel, Rico Cilliers | Карты грунта для вытоптанных участков и переходов к посадкам |
| [Grass 005](https://ambientcg.com/a/Grass005) | Lennart Demes / ambientCG | Albedo и Normal GL газона. AO и roughness упакованы в ARM |

Условия лицензий — [Poly Haven](https://polyhaven.com/license) и [ambientCG](https://docs.ambientcg.com/license/).

## Сборка

Для обработки карт prepare_yard_textures.py использует Python, NumPy и OpenCV. В аргументах передаются папка библиотеки и папка экспорта. После обработки запускается Blender.

    python prepare_yard_textures.py LIBRARY EXPORT_DIRECTORY
    blender --background --factory-startup --python build_yard.py -- LIBRARY EXPORT_DIRECTORY

Имена подкаталогов совпадают с идентификаторами Poly Haven. Модели скачиваются в glTF 1K с файлом .bin и текстурами. Дополнительная карта Alpha каждой модели растительности сохраняется как textures/coverage.png. PBR-карты Poly Haven — diff, nor_gl, arm в JPG 1K. Для pine_tree_01 используются только карты bark_*, twig_* и twig_alpha. Материал ambientCG берётся из Grass005_1K-JPG.

Четыре GLB и текстуры земли импортируются в Godot по пути assets/minigames/night_yard. Импорт Godot создаёт LOD для сложных мешей. Размещение и разрежение растительности задаются сценой и скриптом night_yard_vegetation.gd. Боевая площадка использует собственную плоскую коллизию.
