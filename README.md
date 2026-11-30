# HealthFuel

Учебный проект: мобильное приложение для планирования здорового питания, подбора диет и рецептов, учёта калорий и БЖУ.

## Структура

- `healthfuel/` — клиент Flutter / Cubit.
- `healthfuel_backend/` — REST API FastAPI, CouchDB, Open Food Facts.

Текущая версия — MVP: авторизация, профиль, продукты, дневник питания, рецепты, базовая аналитика.

## Запуск (Windows, PowerShell / VS Code)

Необходимы Git, Flutter SDK, Python, CouchDB (например, в Docker), инструменты сборки Windows или Android.

1. Запустите существующий контейнер CouchDB. Проверьте http://127.0.0.1:5984/_utils. Для новой установки требуется отдельно настроить CouchDB.
2. В каталоге `healthfuel_backend`:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
Copy-Item .env.example .env
.\.venv\Scripts\python.exe -c "import secrets; print(secrets.token_hex(32))"
```

Заполните `.env` фактическими реквизитами CouchDB и полученным случайным ключом JWT. Не перезаписывайте уже настроенный `.env`.

```powershell
.\.venv\Scripts\python.exe -m uvicorn main:app --reload
```

Swagger: http://127.0.0.1:8000/docs

3. В другом терминале, в каталоге `healthfuel`:

```powershell
flutter pub get
flutter run -d windows
```

Для Android-эмулятора укажите `--dart-define=API_BASE_URL=http://10.0.2.2:8000` и идентификатор устройства из `flutter devices`.

## Хранение данных

Git хранит исходный код, а не содержимое CouchDB. База данных и локальные секреты резервируются отдельно. При смене ключа JWT необходимо повторно войти в приложение; учётные записи в CouchDB не удаляются.
