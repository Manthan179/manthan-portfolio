# syntax=docker/dockerfile:1
FROM python:3.12-slim AS build
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --only-binary=:all: --prefix=/install -r requirements.txt

FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN useradd --uid 10001 --no-create-home pulse
WORKDIR /app
COPY --from=build /install /usr/local
COPY pulse ./pulse
USER 10001
EXPOSE 8080
CMD ["uvicorn", "pulse.main:app", "--host", "0.0.0.0", "--port", "8080", "--no-access-log"]
