import uuid

from fastapi import APIRouter, Depends, HTTPException, Query, status

from database import clean_doc, db, utc_now
from schemas import RecipeCreate
from security import get_current_user_id

router = APIRouter(prefix="/recipes", tags=["recipes"])


SEED_RECIPES = [
    {
        "_id": "recipe:oatmeal_pancake",
        "recipe_id": "oatmeal_pancake",
        "type": "recipe",
        "source": "seed",
        "name": "Овсяноблин с творогом",
        "description": "Простой белковый завтрак на основе овсянки, яйца и творога.",
        "category": "Завтрак",
        "goal": "Похудение",
        "prep_minutes": 15,
        "servings": 1,
        "calories": 340,
        "protein": 27,
        "fat": 11,
        "carbs": 32,
        "ingredients": [
            "Овсяные хлопья — 40 г",
            "Яйцо — 1 шт.",
            "Творог 5% — 100 г",
            "Молоко — 30 мл",
            "Соль — по вкусу",
        ],
        "steps": [
            "Смешать овсяные хлопья, яйцо и молоко.",
            "Вылить смесь на антипригарную сковороду.",
            "Обжарить с двух сторон до готовности.",
            "Выложить творог внутрь овсяноблина и сложить пополам.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:cottage_cheese_casserole",
        "recipe_id": "cottage_cheese_casserole",
        "type": "recipe",
        "source": "seed",
        "name": "Творожная запеканка без сахара",
        "description": "Лёгкая запеканка из творога, яйца и банана без добавления сахара.",
        "category": "Завтрак",
        "goal": "Похудение",
        "prep_minutes": 40,
        "servings": 2,
        "calories": 260,
        "protein": 24,
        "fat": 8,
        "carbs": 22,
        "ingredients": [
            "Творог 5% — 300 г",
            "Яйцо — 1 шт.",
            "Банан — 1 шт.",
            "Манная крупа — 20 г",
            "Ванилин — по вкусу",
        ],
        "steps": [
            "Размять банан вилкой.",
            "Смешать творог, яйцо, банан и манную крупу.",
            "Выложить массу в форму для запекания.",
            "Запекать около 30 минут при 180 °C.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:chicken_buckwheat",
        "recipe_id": "chicken_buckwheat",
        "type": "recipe",
        "source": "seed",
        "name": "Куриная грудка с гречкой и овощами",
        "description": "Сбалансированный обед с белком, сложными углеводами и овощами.",
        "category": "Обед",
        "goal": "Поддержание веса",
        "prep_minutes": 35,
        "servings": 1,
        "calories": 520,
        "protein": 45,
        "fat": 12,
        "carbs": 58,
        "ingredients": [
            "Куриная грудка — 150 г",
            "Гречка сухая — 70 г",
            "Морковь — 50 г",
            "Брокколи — 100 г",
            "Оливковое масло — 5 г",
            "Соль и специи — по вкусу",
        ],
        "steps": [
            "Отварить гречку до готовности.",
            "Куриную грудку нарезать и обжарить или потушить со специями.",
            "Овощи приготовить на пару или потушить.",
            "Соединить гречку, курицу и овощи в одной тарелке.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:tuna_egg_salad",
        "recipe_id": "tuna_egg_salad",
        "type": "recipe",
        "source": "seed",
        "name": "Салат с тунцом и яйцом",
        "description": "Белковый салат для лёгкого ужина или перекуса.",
        "category": "Ужин",
        "goal": "Похудение",
        "prep_minutes": 15,
        "servings": 1,
        "calories": 310,
        "protein": 34,
        "fat": 15,
        "carbs": 9,
        "ingredients": [
            "Тунец консервированный в собственном соку — 120 г",
            "Яйцо — 1 шт.",
            "Огурец — 100 г",
            "Листья салата — 50 г",
            "Йогурт натуральный — 30 г",
            "Соль — по вкусу",
        ],
        "steps": [
            "Отварить яйцо и нарезать его.",
            "Нарезать огурец и листья салата.",
            "Смешать овощи, яйцо и тунец.",
            "Заправить натуральным йогуртом.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:lentil_soup",
        "recipe_id": "lentil_soup",
        "type": "recipe",
        "source": "seed",
        "name": "Чечевичный суп",
        "description": "Питательный суп с чечевицей, овощами и специями.",
        "category": "Обед",
        "goal": "Поддержание веса",
        "prep_minutes": 45,
        "servings": 3,
        "calories": 360,
        "protein": 20,
        "fat": 8,
        "carbs": 50,
        "ingredients": [
            "Красная чечевица — 150 г",
            "Картофель — 150 г",
            "Морковь — 80 г",
            "Лук — 80 г",
            "Томатная паста — 20 г",
            "Растительное масло — 10 г",
            "Соль и специи — по вкусу",
        ],
        "steps": [
            "Промыть чечевицу.",
            "Нарезать картофель, морковь и лук.",
            "Слегка обжарить лук и морковь.",
            "Добавить чечевицу, картофель, воду и специи.",
            "Варить до мягкости чечевицы и овощей.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:vegetable_omelet",
        "recipe_id": "vegetable_omelet",
        "type": "recipe",
        "source": "seed",
        "name": "Омлет с овощами",
        "description": "Быстрый завтрак из яиц, молока и овощей.",
        "category": "Завтрак",
        "goal": "Поддержание веса",
        "prep_minutes": 15,
        "servings": 1,
        "calories": 330,
        "protein": 23,
        "fat": 22,
        "carbs": 10,
        "ingredients": [
            "Яйца — 2 шт.",
            "Молоко — 50 мл",
            "Помидор — 80 г",
            "Болгарский перец — 60 г",
            "Зелень — по вкусу",
            "Соль — по вкусу",
        ],
        "steps": [
            "Взбить яйца с молоком и солью.",
            "Нарезать овощи.",
            "Вылить яичную смесь на сковороду.",
            "Добавить овощи и готовить под крышкой до готовности.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:turkey_rice",
        "recipe_id": "turkey_rice",
        "type": "recipe",
        "source": "seed",
        "name": "Индейка с рисом",
        "description": "Сытное блюдо для набора массы и восстановления после тренировки.",
        "category": "Обед",
        "goal": "Набор массы",
        "prep_minutes": 35,
        "servings": 1,
        "calories": 690,
        "protein": 48,
        "fat": 18,
        "carbs": 82,
        "ingredients": [
            "Филе индейки — 170 г",
            "Рис сухой — 90 г",
            "Оливковое масло — 10 г",
            "Морковь — 60 г",
            "Лук — 50 г",
            "Соль и специи — по вкусу",
        ],
        "steps": [
            "Отварить рис до готовности.",
            "Нарезать индейку и овощи.",
            "Потушить индейку с овощами и специями.",
            "Подать индейку вместе с рисом.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:chicken_pasta",
        "recipe_id": "chicken_pasta",
        "type": "recipe",
        "source": "seed",
        "name": "Паста с курицей и томатами",
        "description": "Калорийное блюдо с большим количеством углеводов и белка.",
        "category": "Обед",
        "goal": "Набор массы",
        "prep_minutes": 30,
        "servings": 1,
        "calories": 760,
        "protein": 46,
        "fat": 20,
        "carbs": 96,
        "ingredients": [
            "Макароны из твёрдых сортов пшеницы — 100 г",
            "Куриная грудка — 150 г",
            "Томаты — 150 г",
            "Оливковое масло — 10 г",
            "Сыр — 20 г",
            "Соль и специи — по вкусу",
        ],
        "steps": [
            "Отварить макароны до готовности.",
            "Куриную грудку нарезать и обжарить.",
            "Добавить томаты и специи.",
            "Соединить пасту с курицей и посыпать сыром.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:banana_cottage_smoothie",
        "recipe_id": "banana_cottage_smoothie",
        "type": "recipe",
        "source": "seed",
        "name": "Смузи с бананом и творогом",
        "description": "Быстрый калорийный перекус с белком и углеводами.",
        "category": "Перекус",
        "goal": "Набор массы",
        "prep_minutes": 5,
        "servings": 1,
        "calories": 470,
        "protein": 32,
        "fat": 10,
        "carbs": 62,
        "ingredients": [
            "Банан — 1 шт.",
            "Творог 5% — 150 г",
            "Молоко — 200 мл",
            "Овсяные хлопья — 30 г",
            "Мёд — 10 г",
        ],
        "steps": [
            "Очистить банан.",
            "Добавить все ингредиенты в чашу блендера.",
            "Взбить до однородной консистенции.",
            "Перелить в стакан и подать охлаждённым.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
    {
        "_id": "recipe:chicken_greek_salad",
        "recipe_id": "chicken_greek_salad",
        "type": "recipe",
        "source": "seed",
        "name": "Греческий салат с курицей",
        "description": "Лёгкий салат с овощами, курицей и сыром.",
        "category": "Ужин",
        "goal": "Похудение",
        "prep_minutes": 20,
        "servings": 1,
        "calories": 390,
        "protein": 35,
        "fat": 21,
        "carbs": 12,
        "ingredients": [
            "Куриная грудка — 120 г",
            "Огурец — 100 г",
            "Помидор — 100 г",
            "Сыр фета — 40 г",
            "Маслины — 20 г",
            "Оливковое масло — 5 г",
        ],
        "steps": [
            "Куриную грудку отварить или обжарить без лишнего масла.",
            "Нарезать овощи.",
            "Добавить сыр фета и маслины.",
            "Выложить курицу сверху и заправить оливковым маслом.",
        ],
        "source_name": "Учебная адаптация на основе открытых кулинарных материалов",
        "source_url": "",
        "note": "Пищевая ценность указана приблизительно для одной порции.",
    },
]


def _ensure_seed_recipes() -> None:
    for recipe in SEED_RECIPES:
        existing_recipe = db.get_doc(recipe["_id"])

        if existing_recipe is not None:
            continue

        recipe_doc = {
            **recipe,
            "created_at": utc_now(),
            "updated_at": utc_now(),
        }

        db.put_doc(recipe_doc)


def _get_visible_recipes(user_id: str) -> list[dict]:
    recipes = db.find_many(
        {
            "type": "recipe",
        },
        limit=1000,
    )

    visible_recipes = []

    for recipe in recipes:
        recipe_source = recipe.get("source")
        recipe_user_id = recipe.get("user_id")

        if recipe_source == "user" and recipe_user_id != user_id:
            continue

        visible_recipes.append(recipe)

    return visible_recipes


def _filter_recipes(
    recipes: list[dict],
    query: str,
    goal: str,
    category: str,
) -> list[dict]:
    normalized_query = query.strip().lower()
    normalized_goal = goal.strip()
    normalized_category = category.strip()

    filtered_recipes = recipes

    if normalized_query:
        filtered_recipes = [
            recipe
            for recipe in filtered_recipes
            if normalized_query in recipe.get("name", "").lower()
            or normalized_query in recipe.get("description", "").lower()
            or normalized_query in recipe.get("category", "").lower()
        ]

    if normalized_goal and normalized_goal != "Все":
        filtered_recipes = [
            recipe
            for recipe in filtered_recipes
            if recipe.get("goal") == normalized_goal
        ]

    if normalized_category and normalized_category != "Все":
        filtered_recipes = [
            recipe
            for recipe in filtered_recipes
            if recipe.get("category") == normalized_category
        ]

    return filtered_recipes


@router.get("")
def get_recipes(
    query: str = Query(default=""),
    goal: str = Query(default=""),
    category: str = Query(default=""),
    user_id: str = Depends(get_current_user_id),
):
    _ensure_seed_recipes()

    recipes = _get_visible_recipes(user_id)

    filtered_recipes = _filter_recipes(
        recipes=recipes,
        query=query,
        goal=goal,
        category=category,
    )

    filtered_recipes.sort(
        key=lambda recipe: (
            recipe.get("category", ""),
            recipe.get("name", ""),
        )
    )

    return {
        "items": [clean_doc(recipe) for recipe in filtered_recipes],
        "count": len(filtered_recipes),
    }


@router.post("", status_code=status.HTTP_201_CREATED)
def create_recipe(
    payload: RecipeCreate,
    user_id: str = Depends(get_current_user_id),
):
    ingredients = [
        ingredient.strip()
        for ingredient in payload.ingredients
        if ingredient.strip()
    ]

    steps = [
        step.strip()
        for step in payload.steps
        if step.strip()
    ]

    if not ingredients:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Добавьте хотя бы один ингредиент",
        )

    if not steps:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Добавьте хотя бы один шаг приготовления",
        )

    recipe_id = str(uuid.uuid4())

    recipe_doc = {
        "_id": f"recipe:user:{user_id}:{recipe_id}",
        "recipe_id": recipe_id,
        "type": "recipe",
        "source": "user",
        "user_id": user_id,
        "name": payload.name.strip(),
        "description": payload.description.strip(),
        "category": payload.category,
        "goal": payload.goal,
        "prep_minutes": payload.prep_minutes,
        "servings": payload.servings,
        "calories": round(payload.calories, 2),
        "protein": round(payload.protein, 2),
        "fat": round(payload.fat, 2),
        "carbs": round(payload.carbs, 2),
        "ingredients": ingredients,
        "steps": steps,
        "source_name": "Пользовательский рецепт",
        "source_url": "",
        "note": "Рецепт создан пользователем.",
        "created_at": utc_now(),
        "updated_at": utc_now(),
    }

    db.put_doc(recipe_doc)

    return clean_doc(recipe_doc)


@router.get("/{recipe_id}")
def get_recipe_by_id(
    recipe_id: str,
    user_id: str = Depends(get_current_user_id),
):
    _ensure_seed_recipes()

    doc_id = recipe_id

    if not doc_id.startswith("recipe:"):
        doc_id = f"recipe:{recipe_id}"

    recipe = db.get_doc(doc_id)

    if recipe is None or recipe.get("type") != "recipe":
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Рецепт не найден",
        )

    if recipe.get("source") == "user" and recipe.get("user_id") != user_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Рецепт не найден",
        )

    return clean_doc(recipe)