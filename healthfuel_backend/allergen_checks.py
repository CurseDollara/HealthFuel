"""Non-exhaustive visibility hints, not a medical or safety certification."""
import re

# Search common ingredient words and inflected forms. Composite ingredients and
# manufacturing cross-contact cannot be resolved from recipe text.
PATTERNS = {
    "Молоко": r"(?<![а-я])(?:молок[а-я]*|молоч[а-я]*|сливк[а-я]*|творог[а-я]*|творож[а-я]*|сыр(?:а|ом|ы|ный|ная|ные)?|йогурт[а-я]*|кефир[а-я]*|сметан[а-я]*|сыворотк[а-я]*|сливочн[а-я]*\s+масл[а-я]*)(?![а-я])",
    "Яйца": r"(?<![а-я])(?:яйц[а-я]*|яичн[а-я]*|яйца|яиц|меланж)(?![а-я])",
    "Орехи": r"(?<![а-я])(?:орех[а-я]*|миндал[а-я]*|фундук[а-я]*|кешью|фисташ[а-я]*|пекан[а-я]*|макадами[а-я]*)(?![а-я])",
    "Арахис": r"(?<![а-я])арахис[а-я]*(?![а-я])",
    "Рыба": r"(?<![а-я])(?:рыб[а-я]*|лосос[а-я]*|семг[а-я]*|тун[ец][а-я]*|треск[а-я]*|форел[а-я]*|анчоус[а-я]*|сардин[а-я]*|скумбри[а-я]*|сельд[а-я]*|селед[а-я]*)(?![а-я])",
    "Соя": r"(?<![а-я])(?:со[яи]|соев[а-я]*|тофу|темпе|м[ии]со)(?![а-я])",
    "Глютен": r"(?<![а-я])(?:пшен[а-я]*|ячмен[а-я]*|рожь|ржан[а-я]*|ржи|манн[а-я]*\s+круп[а-я]*|булгур[а-я]*|кускус[а-я]*|глютен[а-я]*)(?![а-я])",
    "Кунжут": r"(?<![а-я])(?:кунжут[а-я]*|тахин[а-я]*|тахини)(?![а-я])",
    "Ракообразные": r"(?<![а-я])(?:кревет[а-я]*|краб[а-я]*|омар[а-я]*|лангуст[а-я]*|рак(?:и|ов|ами)?)(?![а-я])",
    "Моллюски": r"(?<![а-я])(?:мид[а-я]*|устриц[а-я]*|кальмар[а-я]*|осьминог[а-я]*|гребеш[а-я]*|моллюск[а-я]*)(?![а-я])",
}
OFF_TAGS = {
    "milk": "Молоко", "eggs": "Яйца", "nuts": "Орехи", "peanuts": "Арахис",
    "fish": "Рыба", "soybeans": "Соя", "gluten": "Глютен", "sesame-seeds": "Кунжут",
    "sesame": "Кунжут", "crustaceans": "Ракообразные", "molluscs": "Моллюски",
    "wheat": "Глютен",
}


def possible_allergens(ingredients):
    text = " ".join(line for line in ingredients if isinstance(line, str)).casefold().replace("ё", "е")
    return [label for label, pattern in PATTERNS.items() if re.search(pattern, text)]


def off_allergens(tags):
    if not isinstance(tags, list):
        return []
    found = set()
    for tag in tags:
        if isinstance(tag, str):
            label = OFF_TAGS.get(tag.casefold().split(":")[-1])
            if label:
                found.add(label)
    return sorted(found)
