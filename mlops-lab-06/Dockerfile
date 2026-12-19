FROM python:3.10-slim AS base
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

FROM base AS api
COPY src/ src/
COPY training_gate.txt .
EXPOSE 8000
CMD ["sh", "-c", "exec uvicorn src.api:app --host 0.0.0.0 --port 8000 --log-level ${LOG_LEVEL:-info}"]
