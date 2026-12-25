from typing import Literal

from pydantic import BaseModel, Field


class RegisterRequest(BaseModel):
    email: str = Field(min_length=3, max_length=255)
    password: str = Field(min_length=8, max_length=128)


class LoginRequest(BaseModel):
    email: str
    password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str
    user_id: str


class ProfileRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)

    gender: Literal["Мужской", "Женский"]
    age: int = Field(ge=1, le=120)

    height: float = Field(ge=100, le=250)
    weight: float = Field(ge=30, le=300)
    target_weight: float | None = Field(default=None, ge=30, le=300)

    activity_level: Literal["Сидячий", "Умеренный", "Высокий"]
    goal: Literal["Похудение", "Поддержание веса", "Набор массы"]

    allergens: list[str] = Field(default_factory=list)

    # Optional, user-supplied reference figures, not prescribed by the app.
    protein_reference: float | None = Field(default=None, gt=0, le=10000)
    fat_reference: float | None = Field(default=None, gt=0, le=10000)
    carbs_reference: float | None = Field(default=None, gt=0, le=10000)


class DiaryEntryCreate(BaseModel):
    date: str | None = None
    meal_type: Literal["Завтрак", "Обед", "Ужин", "Перекус"]
    product_name: str = Field(min_length=1, max_length=255)
    recipe_id: str | None = Field(default=None, max_length=255)
    amount: float = Field(gt=0, le=10000)

    calories: float = Field(ge=0)
    protein: float = Field(ge=0)
    fat: float = Field(ge=0)
    carbs: float = Field(ge=0)

class DiaryEntryUpdate(BaseModel):
    meal_type: Literal["Завтрак", "Обед", "Ужин", "Перекус"]
    amount: float | None = Field(default=None, gt=0, le=10000)


class ProductCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)

    calories: float = Field(ge=0)
    protein: float = Field(ge=0)
    fat: float = Field(ge=0)
    carbs: float = Field(ge=0)

class RecipeCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str = Field(default="", max_length=500)

    category: Literal["Завтрак", "Обед", "Ужин", "Перекус"]

    prep_minutes: int = Field(default=15, ge=0, le=1440)
    servings: int = Field(default=1, ge=1, le=20)

    calories: float = Field(ge=0)
    protein: float = Field(ge=0)
    fat: float = Field(ge=0)
    carbs: float = Field(ge=0)

    ingredients: list[str] = Field(default_factory=list)
    steps: list[str] = Field(default_factory=list)