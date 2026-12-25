"""Russian display labels for common UniTools ingredient units.

Translate only the quantity/unit segment, never ingredient names or notes.
Quantities are not converted or recalculated.
"""
import re

UNIT_LABELS = {
    "g": "г", "gram": "г", "grams": "г",
    "kg": "кг", "kilogram": "кг", "kilograms": "кг",
    "mg": "мг", "milligram": "мг", "milligrams": "мг",
    "ml": "мл", "milliliter": "мл", "milliliters": "мл", "millilitre": "мл", "millilitres": "мл",
    "l": "л", "liter": "л", "liters": "л", "litre": "л", "litres": "л",
    "clove": "зубч.", "cloves": "зубч.",
    "tbsp": "ст. л.", "tablespoon": "ст. л.", "tablespoons": "ст. л.",
    "tsp": "ч. л.", "teaspoon": "ч. л.", "teaspoons": "ч. л.",
    "totaste": "по вкусу", "to taste": "по вкусу",
    "pcs": "шт.", "pc": "шт.", "piece": "шт.", "pieces": "шт.",
    "whole": "шт.", "unit": "шт.", "units": "шт.",
    "pinch": "щеп.", "pinches": "щеп.",
    "handful": "горсть", "handfuls": "горст.",
    "cup": "чаш.", "cups": "чаш.",
    "slice": "ломт.", "slices": "ломт.",
    "sprig": "веточ.", "sprigs": "веточ.",
    "stalk": "стеб.", "stalks": "стеб.",
    "bunch": "пуч.", "bunches": "пуч.",
    "leaf": "лист.", "leaves": "лист.",
    "head": "головк.", "heads": "головк.",
    "can": "банк.", "cans": "банк.",
    "pack": "упак.", "packs": "упак.", "packet": "упак.", "packets": "упак.",
    "drop": "кап.", "drops": "кап.",
    "stick": "палоч.", "sticks": "палоч.",
    "fillet": "филе", "fillets": "филе",
    "dash": "щеп.", "dashes": "щеп.",
    "pod": "струч.", "pods": "струч.",
    "sheet": "лист.", "sheets": "лист.",
    "strip": "полоск.", "strips": "полоск.",
    "oz": "унц.", "ounce": "унц.", "ounces": "унц.",
    "lb": "фунт.", "lbs": "фунт.",
}

_PATTERN = re.compile(
    r"(?<![A-Za-z])(?:"
    + "|".join(re.escape(x) for x in sorted(UNIT_LABELS, key=len, reverse=True))
    + r")(?![A-Za-z])",
    flags=re.IGNORECASE,
)
_LATIN = re.compile(r"[A-Za-z]+")


def _parts(line: str) -> tuple[str, str, str] | None:
    name, separator, remainder = line.partition(" — ")
    if not separator:
        return None
    # The importer appends its ingredient note in parentheses.
    amount, note_separator, note = remainder.partition(" (")
    return name + separator, amount, note_separator + note


def localize_ingredient_line(line: str) -> str:
    if not isinstance(line, str):
        return line
    parts = _parts(line)
    if parts is None:
        return line
    prefix, amount, note = parts
    amount = _PATTERN.sub(lambda m: UNIT_LABELS[m.group(0).casefold()], amount)
    return prefix + amount + note


def remaining_english_units(line: str) -> list[str]:
    if not isinstance(line, str):
        return []
    parts = _parts(line)
    if parts is None:
        return []
    return _LATIN.findall(parts[1])
