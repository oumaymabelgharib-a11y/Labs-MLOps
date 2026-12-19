FROM python:3.10-slim AS base
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

FROM base AS api
COPY src/api.py src/api.py
COPY registry/current_model.txt registry/metadata.json registry/
COPY models/churn_model_*.joblib models/
RUN mkdir -p logs && python -c "from src.api import get_current_model_name, load_model; load_model(get_current_model_name())"
EXPOSE 8000
CMD ["uvicorn", "src.api:app", "--host", "0.0.0.0", "--port", "8000"]
