"""Import UniTools recipes into the existing HealthFuel CouchDB catalog.
Default: validate and preview only. Use --apply to write new documents.
Recipe data: UniTools — https://theunitools.com/ru/data, CC BY-SA 4.0.
"""
import argparse
from collections import Counter
from datetime import datetime, timezone
import json
import math
from pathlib import Path
import sys
from ingredient_units import localize_ingredient_line
from recipe_nutrition import normalize_recipe_document

SOURCE = 'https://theunitools.com/ru/data'
LICENSE = 'https://creativecommons.org/licenses/by-sa/4.0/'


def ru(value):
    if isinstance(value, dict):
        value = value.get('ru')
    return value.strip() if isinstance(value, str) else ''


def required_text(value, field):
    text = ru(value)
    if not text:
        raise ValueError(f'Отсутствует русский текст: {field}')
    return text


def number(value, field):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ValueError(f'{field}: ожидается число')
    if not math.isfinite(value) or value < 0:
        raise ValueError(f'{field}: некорректное число')
    return value


def integer(value, field, minimum=0):
    n = number(value, field)
    if int(n) != n or n < minimum:
        raise ValueError(f'{field}: некорректное целое число')
    return int(n)


# A source dish category is not necessarily a meal type. This is a
# provisional mapping only for the existing MVP category filter.
CATEGORY = {
    'breakfast': 'Завтрак', 'завтрак': 'Завтрак',
    'lunch': 'Обед', 'обед': 'Обед', 'soup': 'Обед', 'soups': 'Обед',
    'суп': 'Обед', 'супы': 'Обед', 'main': 'Обед', 'main-course': 'Обед',
    'main-dish': 'Обед', 'main courses': 'Обед', 'основное блюдо': 'Обед',
    'dinner': 'Ужин', 'ужин': 'Ужин',
    'snack': 'Перекус', 'snacks': 'Перекус', 'перекус': 'Перекус',
    'dessert': 'Перекус', 'desserts': 'Перекус', 'десерт': 'Перекус',
    'десерты': 'Перекус', 'appetizer': 'Перекус', 'appetizers': 'Перекус',
    'закуска': 'Перекус', 'закуски': 'Перекус',
    'drink': 'Перекус', 'drinks': 'Перекус', 'beverage': 'Перекус',
    'напиток': 'Перекус', 'напитки': 'Перекус',
}


def meal_category(value):
    label = ru(value) or (value.get('en', '') if isinstance(value, dict) else '')
    key = str(label).strip().lower().replace('_', '-').replace(' ', '-')
    return CATEGORY.get(key, CATEGORY.get(str(label).strip().lower(), 'Другое'))


def ingredient_line(item):
    name = required_text(item.get('name'), 'ingredients.name')
    qty = item.get('quantity')
    if isinstance(qty, dict):
        qty = required_text(qty, 'ingredients.quantity')
    if isinstance(qty, (int, float)) and not isinstance(qty, bool):
        qty = format(number(qty, 'ingredients.quantity'), 'g')
    elif qty is not None and not isinstance(qty, str):
        raise ValueError('Неизвестный формат количества ингредиента')
    unit = ru(item.get('unit'))
    note = ru(item.get('note'))
    amount = ' '.join(x for x in [qty, unit] if x)
    return localize_ingredient_line(name + (f' — {amount}' if amount else '') + (f' ({note})' if note else ''))


def step_line(step):
    text = required_text(step.get('text'), 'steps.text')
    minutes = step.get('minutes')
    if minutes is not None:
        minutes = number(minutes, 'steps.minutes')
        if minutes:
            text += f' ({minutes:g} мин.)'
    return text


def locate_recipes(data):
    if isinstance(data, list) and data and all(isinstance(x, dict) and 'slug' in x for x in data):
        return data
    if isinstance(data, dict):
        for key in ('recipes', 'items', 'data', 'dishes'):
            if key in data:
                try:
                    return locate_recipes(data[key])
                except ValueError:
                    pass
    raise ValueError('Не найдена коллекция рецептов с полем slug. Проверьте структуру JSON.')


def adapt(row):
    slug = required_text(row.get('slug'), 'slug')
    if not all(c.isascii() and (c.isalnum() or c in '-_') for c in slug):
        raise ValueError('Неожиданный формат slug')
    ingredients = [ingredient_line(x) for x in row['ingredients']]
    steps = [step_line(x) for x in row['steps']]
    if not ingredients or not steps:
        raise ValueError('Пустой список ингредиентов или шагов')
    nutrition = row['nutritionPerServing']
    now = datetime.now(timezone.utc).isoformat()
    photo = row.get('photo')
    doc = {
        '_id': f'recipe:unitools:{slug}', 'recipe_id': f'unitools:{slug}',
        'type': 'recipe', 'source': 'unitools',
        'name': required_text(row.get('name'), 'name'),
        'description': ru(row.get('summary')),
        'category': meal_category(row.get('category')),
        'goal': 'Не указана',  # do not invent dietary recommendations
        'prep_minutes': integer(row['prepMinutes'], 'prepMinutes') + integer(row['cookMinutes'], 'cookMinutes'),
        'servings': integer(row['baseServings'], 'baseServings', 1),
        **{k: number(nutrition[k], k) for k in ('calories','protein','fat','carbs')},
        'ingredients': ingredients, 'steps': steps,
        'source_name': 'UniTools — theunitools.com (CC BY-SA 4.0)',
        'source_url': SOURCE, 'source_license': LICENSE,
        'note': 'Адаптировано для HealthFuel. КБЖУ расчётные, на одну порцию; ингредиенты — на указанное число порций. ' + SOURCE,
        'source_slug': slug, 'source_category': row.get('category'),
        'country': row.get('country'), 'diets': row.get('diets'),
        'difficulty': row.get('difficulty'), 'photo': photo,
        'prep_minutes_original': row['prepMinutes'], 'cook_minutes': row['cookMinutes'],
        'ingredients_original': row['ingredients'], 'steps_original': row['steps'],
        'created_at': now, 'updated_at': now,
    }
    return normalize_recipe_document(doc)


def validate(path):
    data = json.loads(path.read_text(encoding='utf-8-sig'))
    rows = locate_recipes(data)
    docs, errors, ids = [], [], set()
    for i, row in enumerate(rows, 1):
        try:
            doc = adapt(row)
            if doc['_id'] in ids:
                raise ValueError('Повторяющийся slug')
            ids.add(doc['_id'])
            docs.append(doc)
        except (ValueError, KeyError, TypeError, AttributeError) as e:
            errors.append(f"{i}. {row.get('slug', '?')}: {e}")
    if errors:
        for error in errors[:20]:
            print(error, file=sys.stderr)
        raise ValueError(f'Ошибок: {len(errors)} из {len(rows)}. Запись в БД отменена.')
    return docs


def save(docs):
    import httpx
    from database import COUCHDB_DB, COUCHDB_URL
    from urllib.parse import quote
    base = f'{COUCHDB_URL}/{quote(COUCHDB_DB, safe="")}'
    inserted = skipped = failed = 0
    with httpx.Client(timeout=60) as client:
        for start in range(0, len(docs), 50):
            chunk = docs[start:start+50]
            response = client.post(base+'/_all_docs', json={'keys':[d['_id'] for d in chunk]})
            response.raise_for_status()
            rows = response.json()['rows']
            if len(rows) != len(chunk):
                raise ValueError('CouchDB вернула неполный список идентификаторов')
            pending = []
            for doc, row in zip(chunk, rows):
                if row.get('key') != doc['_id']:
                    raise ValueError('CouchDB вернула неожиданный идентификатор')
                if row.get('error') == 'not_found':
                    pending.append(doc)
                elif 'value' in row and not row['value'].get('deleted'):
                    skipped += 1
                else:
                    failed += 1
                    print('Не удалось проверить:', doc['_id'])
            if not pending:
                continue
            response = client.post(base+'/_bulk_docs', json={'docs':pending})
            response.raise_for_status()
            results = response.json()
            if len(results) != len(pending):
                raise ValueError('Неполный ответ CouchDB при записи')
            for row in results:
                if row.get('ok'):
                    inserted += 1
                else:
                    failed += 1
                    print('Ошибка записи:', row.get('id'), row.get('error'))
            print(f'Добавлено: {inserted}; уже есть: {skipped}; ошибок: {failed}')
    print(f'Итого: добавлено {inserted}, пропущено {skipped}, ошибок {failed}.')
    return 1 if failed else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('file', type=Path, help='Скачанный JSON UniTools')
    parser.add_argument('--apply', action='store_true', help='Записать новые документы в CouchDB')
    args = parser.parse_args()
    try:
        docs = validate(args.file)
        print('Рецептов проверено:', len(docs))
        print('Исходные категории:', dict(Counter(json.dumps(d['source_category'], ensure_ascii=False) for d in docs)))
        print('Категории HealthFuel:', dict(Counter(d['category'] for d in docs)))
        print('Пример:', docs[0]['name'], '—', docs[0]['calories'], 'ккал/100 г')
        if not args.apply:
            print('Проверка завершена. База не изменена. Для импорта добавьте --apply.')
            return 0
        return save(docs)
    except (OSError, ValueError, KeyError) as e:
        print('Ошибка:', e, file=sys.stderr)
        return 1
    except Exception as e:
        # Avoid dumping connection URLs containing credentials.
        status = getattr(getattr(e, 'response', None), 'status_code', None)
        print(f'Ошибка: {type(e).__name__}' + (f' (HTTP {status})' if status else '') + '. Проверьте CouchDB и настройки .env. Повторный запуск пропустит уже добавленные документы.', file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
