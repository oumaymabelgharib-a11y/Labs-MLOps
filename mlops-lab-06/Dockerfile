FROM python:3.12-slim
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN python -m venv /opt/venv_mlops && /opt/venv_mlops/bin/python -m pip install --no-cache-dir --upgrade pip && /opt/venv_mlops/bin/python -m pip install --no-cache-dir --no-compile -r requirements.txt
ENV PATH="/opt/venv_mlops/bin:$PATH"
COPY src/ src/
COPY training_gate.txt .
EXPOSE 8000
CMD ["sh","-c","exec uvicorn src.api:app --host 0.0.0.0 --port 8000 --log-level ${LOG_LEVEL:-info}"]
