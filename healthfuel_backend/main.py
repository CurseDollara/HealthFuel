from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from database import init_db
from catalog_maintenance import clarify_seed_labels
from routers import auth, diary, products, profile, recipes, sync


@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    clarify_seed_labels()
    recipes.ensure_seed_recipes()
    yield


app = FastAPI(
    title="HealthFuel API",
    version="0.1.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health_check():
    return {
        "status": "ok",
        "service": "HealthFuel API",
    }


app.include_router(auth.router)
app.include_router(profile.router)
app.include_router(products.router)
app.include_router(diary.router)
app.include_router(recipes.router)
app.include_router(sync.router)
