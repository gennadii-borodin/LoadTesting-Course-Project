 # Архитектура Docker Compose - Система нагрузочного тестирования PostgreSQL

## Обзор

Документ описывает архитектуру системы регрессионного нагрузочного тестирования PostgreSQL, реализованной с помощью Docker Compose.

## Структура файла docker-compose.yml

```yaml
version: '3.8'

services:
  # 2x PostgreSQL для baseline и regression
  postgres-baseline:
  postgres-rc:
  
  # Мониторинг
  pmm-server:
  
  # Клиенты тестирования
  pgbench-runner-baseline:
  pgbench-runner-rc:

volumes:
  postgres_rc_data:
  postgres_baseline_data:
  pmm-data:

networks:
  monitoring-net:
```

## Детальное описание сервисов

### 1. PostgreSQL Baseline (`postgres-baseline`)

**Назначение**: Базовая линия для сравнения производительности

**Конфигурация**:
- Образ: `postgres:17`
- Контейнер: `pgbench_baseline_postgres`
- База данных: `pgbench`
- Пользователь: `pgbench` / `pgbenchpass`
- Environment: `PGBENCH_SCALE=1`
- Ресурсы: 0.2 CPU, 256MB RAM
- Healthcheck: `pg_isready -U pgbench` (10s/5s/5)
- Инициализация: `./init-pgbench.sh` → `/docker-entrypoint-initdb.d/init-pgbench.sh:ro`
- Volume: `postgres_baseline_data:/var/lib/postgresql/data`
- Сеть: `monitoring-net`
- Restart: `always`

### 2. PostgreSQL RC (`postgres-rc`)

**Назначение**: Регрессионная версия для тестирования изменений

**Конфигурация**: идентична baseline, за исключением:
- Контейнер: `pgbench_rc_postgres`
- Volume: `postgres_rc_data`

### 3. PMM Server (`pmm-server`)

**Назначение**: Центральный сервер мониторинга Percona

**Конфигурация**:
- Образ: `percona/pmm-server:3`
- Контейнер: `pmm-server`
- Порты: 
  - `80:8080` (HTTP)
  - `443:8443` (HTTPS)
- Volume: 
  - `pmm-data:/srv`
  - `./pmm-external-exporters:/srv/external-exporters`
- Healthcheck: `curl -f http://localhost` (30s/20s/10)
- Сеть: `monitoring-net`
- Restart: `always`

### 4. pgbench-runner-baseline

**Назначение**: Запуск базовых нагрузочных тестов

**Конфигурация**:
- Образ: `postgres:17`
- Контейнер: `pgbench_client_baseline`
- Profile: `test` (не автозапускается без `--profile test`)
- Environment:
  - `PGHOST=postgres-baseline`
  - `PGUSER=pgbench`
  - `PGPASSWORD=pgbenchpass`
  - `PGDATABASE=pgbench`
- Volume: `./pgbench-scripts:/scripts`
- Entrypoint: `sleep`
- Command: `infinity` (ожидает ручного запуска)
- Depends_on: `postgres-baseline` (condition: healthy)
- Сеть: `monitoring-net`

### 5. pgbench-runner-rc

**Назначение**: Запуск регрессионных тестов

**Конфигурация**: идентична baseline, за исключением:
- Контейнер: `pgbench_client_rc`
- `PGHOST=postgres-rc`
- Depends_on: `postgres-rc`

## Граф зависимостей

```
                    ┌─────────────────────┐
                    │   docker-compose    │
                    │       up --profile  │
                    │       test          │
                    └──────────┬──────────┘
                               │
                    ┌──────────▼─────────────────────────────┐
                    │                                         │
           ┌────────▼────────┐                      ┌────────▼────────┐
           │ pgbench-runner- │                      │ pgbench-runner- │
           │   baseline      │                      │      rc         │
           └────────┬────────┘                      └────────┬────────┘
                    │                                       │
                    └───────────────┬───────────────────────┘
                                    │
                    ┌───────────────▼───────────────────────┐
                    │                                         │
           ┌────────▼────────┐                      ┌────────▼────────┐
           │ postgres-       │                      │ postgres-       │
           │ baseline        │                      │ rc              │
           └─────────────────┘                      └─────────────────┘
                    │                                       │
                    └───────────────┬───────────────────────┘
                                    │
                          ┌─────────▼──────────┐
                          │   monitoring-net   │
                          │    (bridge)        │
                          └─────────┬──────────┘
                                    │
                          ┌─────────▼──────────┐
                          │    pmm-server      │
                          │  (8080, 8443)      │
                          └────────────────────┘
```

## Volume Bind Mounts

```
Хост (локальная ФС)              →          Контейнер
────────────────────────────────────────────────────────────

./init-pgbench.sh
                    ──────────────────────────────>
            /docker-entrypoint-initdb.d/init-pgbench.sh:ro
            (в postgres-baseline и postgres-rc)

./pgbench-scripts/
                    ──────────────────────────────>
            /scripts
            (в pgbench-runner-baseline и pgbench-runner-rc)

./pmm-external-exporters/
                    ──────────────────────────────>
            /srv/external-exporters
            (в pmm-server)
```

## Схема сети

```
┌─────────────────────────────────────────────────────────────┐
│                    monitoring-net (bridge)                  │
│                                                             │
│  ┌──────────────────┐  ┌──────────────────┐               │
│  │ postgres-        │  │ postgres-        │               │
│  │ baseline         │  │ rc               │               │
│  │ 172.20.0.x       │  │ 172.20.0.x       │               │
│  └──────────────────┘  └──────────────────┘               │
│                                                             │
│  ┌──────────────────┐  ┌──────────────────┐               │
│  │ pgbench-runner-  │  │ pgbench-runner-  │               │
│  │ baseline         │  │ rc               │               │
│  │ 172.20.0.x       │  │ 172.20.0.x       │               │
│  └──────────────────┘  └──────────────────┘               │
│                                                             │
│  ┌──────────────────┐                                       │
│  │ pmm-server       │                                       │
│  │ 172.20.0.x       │                                       │
│  └──────────────────┘                                       │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## Хранилища (Volumes)

```
Docker Managed Volumes:
────────────────────────────────────────────────────────────

postgres_baseline_data
  └─> /var/lib/postgresql/data (postgres-baseline)
       └─> база данных pgbench, таблицы pgbench

postgres_rc_data
  └─> /var/lib/postgresql/data (postgres-rc)
       └─> база данных pgbench, таблицы pgbench

pmm-data
  └─> /srv (pmm-server)
       └─> конфигурация PMM, метрики, данные QAN
```

## Healthcheck стратегия

### PostgreSQL (postgres-baseline, postgres-rc)

```yaml
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U pgbench"]
  interval: 10s
  timeout: 5s
  retries: 5
```

**Логика**: Проверяет готовность PostgreSQL принимать подключения. Используется для `depends_on` в runner'ах.

### PMM Server

```yaml
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost"]
  interval: 30s
  timeout: 20s
  retries: 10
```

**Логика**: Проверяет доступность веб-интерфейса PMM.

## Профили (Profiles)

```yaml
pgbench-runner-baseline:
  profiles: ["test"]

pgbench-runner-rc:
  profiles: ["test"]
```

**Назначение**: Контролируют автозапуск сервисов.

### Поведение:

```bash
# Только инфраструктура (PostgreSQL + PMM)
docker-compose up -d
# Запускает: postgres-baseline, postgres-rc, pmm-server

# Инфраструктура + тесты
docker-compose --profile test up -d
# Запускает ВСЕ сервисы

# Запуск конкретного runner'а
docker-compose up pgbench-runner-baseline
# Запускает: postgres-baseline (depends_on) + runner
```

## Порты (Ports)

```
pmm-server:
  ├─ 80:8080   →  HTTP интерфейс PMM (http://localhost)
  └─ 443:8443  →  HTTPS интерфейс PMM (https://localhost)

PostgreSQL порты (5432) ЗАКОММЕНТИРОВАНЫ
  └─ Не открыты наружу, доступ только внутри сети monitoring-net
```

## Директивы управления

### Запуск инфраструктуры:

```bash
# Первый запуск (создание volumes)
docker-compose up -d postgres-baseline postgres-rc pmm-server

# Или с тестами
docker-compose --profile test up -d
```

### Запуск тестов:

```bash
# Baseline тесты
docker-compose exec pgbench-runner-baseline \
  bash -c "cd /scripts && ./run-pgbench.sh"

# Или через внешний скрипт
./scripts/run_baseline.sh

# Regression тесты
docker-compose exec pgbench-runner-rc \
  bash -c "cd /scripts && ./run-pgbench.sh"

# Или
./scripts/run_regression.sh
```

### Просмотр статуса:

```bash
# Все контейнеры
docker-compose ps

# Логи конкретного сервиса
docker-compose logs -f postgres-baseline
docker-compose logs -f pmm-server

# Логи runner'а (во время теста)
docker-compose logs -f pgbench-runner-baseline
```

### Остановка:

```bash
# Остановка контейнеров (сохраняя volumes)
docker-compose stop

# Остановка и удаление контейнеров
docker-compose down

# Остановка, удаление контейнеров И volumes (ОПАСНО - потеря данных!)
docker-compose down -v
```

### Очистка:

```bash
# Удаление неиспользуемых volumes
docker volume prune

# Просмотр volumes
docker volume ls | grep pgbench
```

## Инициализация данных

### Автоматическая (через Docker entrypoint):

1. Контейнер PostgreSQL запускается
2. Выполняются скрипты из `/docker-entrypoint-initdb.d/`
3. `init-pgbench.sh`:
   - Ждет готовности PostgreSQL
   - Запускает `pgbench -i -s 1` для создания тестовых данных
   - Создает базу `pgbench` с таблицами pgbench

### Ручная (если нужно):

```bash
# Инициализация baseline
docker-compose exec postgres-baseline \
  bash -c "pgbench -U pgbench -i pgbench -s 1"

# Инициализация rc
docker-compose exec postgres-rc \
  bash -c "pgbench -U pgbench -i pgbench -s 1"
```

## Мониторинг через PMM

### Доступ к PMM:

- HTTP: http://localhost (порт 80 → 8080)
- HTTPS: https://localhost (порт 443 → 8443)
- Логин: `admin` / пароль: при первом запуске генерируется автоматически

### Что мониторится:

- **PostgreSQL Metrics**: через pg_stat_statements (если включен)
- **System Metrics**: CPU, Memory, Disk I/O, Network
- **QAN (Query Analytics)**: анализ запросов
- **Dashboards**: готовые дашборды PostgreSQL

### Настройка мониторинга:

В `pmm-external-exporters/` можно разместить конфигурации:
- `postgres-exporter.yaml` - настройки экспортера PostgreSQL
- Другие конфиги для внешних экспортеров

## Работа с результатами тестов

### Локация результатов:

```
reports/
├── oltp_read_write.json    # Результаты baseline
├── select_only.json
├── ...
├── differences.csv         # Сравнение baseline vs regression
└── ...

baseline/                   # Базовые тесты (если используются отдельно)
regression/                 # Регрессионные тесты

logs/                       # Логи pgbench
├── oltp_read_write.log
└── ...
```

### Формат JSON-отчетов:

```json
{
  "latency": {
    "avg": 0.5,
    "min": 0.1,
    "max": 2.3,
    "stddev": 0.2
  },
  "tps": 1500.5,
  "clients": 10,
  "duration": 300
}
```

### Генерация итогового отчета:

```bash
./scripts/generate_report.sh
# Создает сводный отчет в reports/
```

## Альтернативные конфигурации

### o__docker-compose.yml

Упрощенная конфигурация для быстрого тестирования:
- PostgreSQL 15 вместо 17
- Единый `postgres` вместо разделения baseline/rc
- `test-runner` автоматически выполняет все тесты
- Порт 5432 открыт наружу

### fail_docker-compose.yml

Конфигурация для тестирования отказоустойчивости:
- PostgreSQL 16 с `pg_stat_statements`
- SCRAM-SHA-256 аутентификация
- PMM client с привилегиями
- Настройки для симуляции сбоев

### docker-compose copy.yml

Копия основного с небольшими отличиями:
- Порт 5432 открыт для baseline
- Возможны изменения в `deploy.resources`

## Лучшие практики

### 1. Изоляция данных

Baseline и RC используют отдельные volumes → полная изоляция данных.

### 2. Ресурсы

Ограничение CPU и Memory через `deploy.resources.limits` обеспечивает воспроизводимость.

### 3. Health checks

Все сервисы имеют healthcheck → `depends_on` гарантирует порядок запуска.

### 4. Profiles

Runners не автозапускаются → можно запускать только инфраструктуру.

### 5. Read-only mounts

Скрипты инициализации монтируются как `:ro` → безопасность.

### 6. Сеть

Изолированная сеть `monitoring-net` → безопасность и производительность.

## Типичный workflow

```bash
# 1. Запуск инфраструктуры
docker-compose up -d postgres-baseline postgres-rc pmm-server

# 2. Инициализация (автоматически или вручную)
# Автоматически через init-pgbench.sh

# 3. Запуск baseline тестов
./scripts/run_baseline.sh
# или
docker-compose exec pgbench-runner-baseline /scripts/run-pgbench.sh

# 4. Запуск regression тестов
./scripts/run_regression.sh
# или
docker-compose exec pgbench-runner-rc /scripts/run-pgbench.sh

# 5. Генерация отчета
./scripts/generate_report.sh

# 6. Доступ к PMM для анализа
# Открыть http://localhost

# 7. Остановка
docker-compose down
```

## Возможные проблемы и решения

### 1. Volume permissions

**Проблема**: PostgreSQL не может записать в volume.

**Решение**:
```bash
sudo chown -R 999:999 postgres_*
# или
docker-compose down -v && docker-compose up -d
```

### 2. Port conflicts

**Проблема**: Порты 80/443/5432 уже заняты.

**Решение**: Изменить порты в `docker-compose.yml`:
```yaml
ports:
  - "8081:8080"  # вместо 80:8080
  - "8444:8443"  # вместо 443:8443
```

### 3. Memory limits

**Проблема**: `memory: 256G` - явная ошибка (слишком много).

**Решение**: Исправить на `256M` или `512M`:
```yaml
deploy:
  resources:
    limits:
      cpus: '0.2'
      memory: 512M  # вместо 256G
```

### 4. Healthcheck timeout

**Проблема**: Контейнеры не переходят в healthy.

**Решение**: Увеличить `start_period` или `timeout`:
```yaml
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U pgbench"]
  interval: 10s
  timeout: 10s  # вместо 5s
  retries: 10   # вместо 5
  start_period: 30s  # добавить
```

## Расширение архитектуры

### Добавление нового runner'а:

```yaml
pgbench-runner-custom:
  image: postgres:17
  container_name: pgbench_client_custom
  profiles: ["test"]
  environment:
    PGHOST: postgres-rc  # или postgres-baseline
    PGUSER: pgbench
    PGPASSWORD: pgbenchpass
    PGDATABASE: pgbench
  volumes:
    - ./pgbench-scripts:/scripts
  networks:
    - monitoring-net
  entrypoint: sleep
  command: infinity
  depends_on:
    postgres-rc:
      condition: service_healthy
```

### Добавление экспортера Prometheus:

```yaml
postgres-exporter:
  image: quay.io/prometheuscommunity/postgres-exporter:latest
  container_name: postgres_exporter
  restart: always
  environment:
    DATA_SOURCE_NAME: "postgresql://pgbench:pgbenchpass@postgres-baseline:5432/pgbench?sslmode=disable"
  ports:
    - "9187:9187"
  networks:
    - monitoring-net
  depends_on:
    postgres-baseline:
      condition: service_healthy
```

## Заключение

Данная архитектура обеспечивает:

- ✅ **Изоляцию** baseline и regression сред
- ✅ **Мониторинг** через PMM
- ✅ **Воспроизводимость** через фиксированные ресурсы
- ✅ **Гибкость** через profiles и volume binds
- ✅ **Безопасность** через изолированную сеть и read-only mounts
- ✅ **Масштабируемость** через простоту добавления сервисов

Архитектура готова к использованию в CI/CD пайплайнах для автоматического регрессионного тестирования PostgreSQL.