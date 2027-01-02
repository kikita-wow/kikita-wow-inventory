# Kikita WoW Inventory

## Обязательно прочитать

Перед анализом и изменениями получить и полностью прочитать актуальный [основной контракт](https://github.com/kikita-wow/.github/blob/main/AGENTS.md) и соблюдать его. Локальная копия — `../.github/AGENTS.md`. Если актуальный контракт недоступен, явно сообщить об этом и не продолжать зависимую разработку на предположениях.

Темы: [настройки и экспорт](../.github/docs/registration-and-export.md), [интерфейс и языки](../.github/docs/ui.md), [сумки и ресурсы](../.github/docs/game-and-resources.md), [выпуск](../.github/docs/release.md).

## Что это

Все сумки в одном окне и сортировка. Публичное название — Inventory; постоянный ID `bag-sort` сохранён ради старых экспортов. Не регистрировать второй ID того же модуля.

## Где что лежит

- Исходники — `KikitaWoWInventory/`: окно `Window.lua`, ячейки и поиск `Bags.lua`, редактор схемы `SchemaView.lua`, окно настроек `Options.lua`, команды сумок `Inventory.lua`, хранение `Config.lua` (`KikitaWoWInventoryDB`), сортировка `Sort.lua`.
- `Lib` — копии из `.github/shared`, `Locales` — тексты.

## Особенности

- Команды: единое окно — обычная клавиша сумок или `/kiinv`; сортировка — `/kisort` и старый `/sqs`. Шестерёнка и `/kikita` → Inventory вызывают одну функцию `OpenSettings`.
- Не удалять и не использовать предметы. Новые операции строятся по подтверждённому состоянию сумок: стопки, курсор, специальность сумок, блокировки и бой.
- Привязка назначается внутри своего окна. `Bindings.xml` дополнительно даёт действие в стандартном разделе привязок.
- `Inventory.lua` рисует только контейнеры 0–4. Кнопка сохраняет реальный ID сумки у родителя и ID ячейки, используя `ContainerFrameItemButtonTemplate`.
- Не переписывать базовые API контейнеров и не выдумывать результат `IsBagOpen`. Банк и ключи остаются штатными. При другом известном bag UI не перехватывать его команды.
- Настройки аккаунта принадлежат Inventory, центр их не хранит. Схема экспорта 3 принимает старые схемы 1 и 2; будущие отклонять.
- Языки: ruRU и enUS (запасной), строки в `Locales`, общие — в `Lib/Locale*.lua`, как в Who Filter. Вне файлов языков кириллицы в коде нет. Названия аукционных классов и предметов берутся из клиента; сокращения на ячейках схемы — данные `game` в `Locales`.

## Проверка

```
uv run --no-project --with lupa python tools/check.py KikitaWoWInventory --test tests/sort.lua --test tests/settings.lua --test tests/inventory.lua --test tests/locale.lua
python tools/package.py KikitaWoWInventory KikitaWoWInventory dist/kikita-wow-inventory.zip
```

Ещё: интеграция импорта в репозитории центра (`tests/ecosystem.lua`). Перед стабильным релизом проверить в клиенте реальные клики, перетаскивание, бой и клавишу сумок.
