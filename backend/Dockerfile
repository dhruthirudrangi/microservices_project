FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY api_gateway ./api_gateway
COPY auth_service ./auth_service
COPY driver_service ./driver_service
COPY ride_service ./ride_service

ENV APP_MODULE=api_gateway.main
ENV PORT=8000

EXPOSE 8000
CMD ["sh", "-c", "uvicorn ${APP_MODULE}:app --host 0.0.0.0 --port ${PORT}"]
