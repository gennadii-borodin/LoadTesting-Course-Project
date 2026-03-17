# Система регрессионного нагрузочного тестирования PostgreSQL

Полноценная система для автоматического регрессионного тестирования производительности PostgreSQL с использованием pgbench и мониторингом через Percona Monitoring and Management (PMM).

## Содержание

- [Обзор](#обзор)
- [Архитектура](#архитектура)
- [Структура проекта](#структура-проекта)
- [Типы нагрузочных тестов](#типы-нагрузочных-тестов)
- [Установка и настройка](#установка-и-настройка)
- [Запуск тестов](#запуск-тестов)
- [Workflow регрессионного тестирования](#workflow-регрессионного-тестирования)
- [Мониторинг](#мониторинг)
- [Анализ результатов](#анализ-результатов)
- [Конфигурации](#конфигурации)
- [Расширение системы](#расширение-системы)
- [Устранение неполадок](#устранение-неполадок)

## Обзор

Система предназначена для сравнения производительности двух экземпляров PostgreSQL:
- **Baseline** - базовая версия (эталонная производительность)
- **RC (Release Candidate)** - тестируемая версия

После выполнения тестов система генерирует отчеты с отклонениями в производительности (TPS, latency), что позволяет выявлять регрессии на ранних этапах.

### Ключевые особенности

- ✅ **Полная изоляция** baseline и regression сред
- ✅ **Интеграция с PMM** для детального мониторинга
- ✅ **Гибкая система тестов** с собственными SQL-скриптами
- ✅ **Автоматическая инициализация** тестовых данных
- ✅ **Воспроизводимость** через фиксированные ресурсы
- ✅ **Простота расширения** - добавление новых тестов
- ✅ **Готовые скрипты** для CI/CD пайплайнов

## Архитектура

### Компоненты системы

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Docker Compose                                 │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                      Сервисы                                       │   │
│  ├─────────────────────────────────────────────────────────────────────┤   │
│  │                                                                     │   │
│  │  📊 Базы данных PostgreSQL                                         │   │
│  │  ├─ postgres-baseline  (эталон)                                   │   │
│  │  └─ postgres-rc       (регрессия)                                 │   │
│  │                                                                     │   │
│  │  📈 Мониторинг                                                     │   │
│  │  └─ pmm-server (Percona Monitoring)                               │   │
│  │                                                                     │   │
│  │  🏃 Клиенты тестирования                                           │   │
│  │  ├─ pgbench-runner-baseline                                       │   │
│  │  └─ pgbench-runner-rc                                             │   │
│  │                                                                     │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                      Сеть & Хранилища                              │   │
│  ├─────────────────────────────────────────────────────────────────────┤   │
│  │                                                                     │   │
│  │  🌐 monitoring-net (bridge)                                        │   │
│  │  💾 Volumes:                                                       │   │
│  │     - postgres_baseline_data                                       │   │
│  │     - postgres_rc_data                                             │   │
│  │     - pmm-data                                                     │   │
│  │                                                                     │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Локальные файлы (host)

```
.
├── docker-compose.yml           # Основная конфигурация
├── docker-compose copy.yml      # Копия с отличиями
├── o__docker-compose.yml        # Упрощенная версия
├── fail_docker-compose.yml      # Конфиг для тестирования отказоустойчивости
│
├── init-pgbench.sh              # Инициализация pgbench в PostgreSQL
├── pmm-agent.yaml               # Конфиг PMM Agent
├── pmm-setup.sh                 # Скрипт настройки PMM
│
├── pgbench-scripts/             # Скрипты для runner'ов
│   ├── run-pgbench.sh
│   └── analyze-results.sh
│
├── scripts/                     # Внешние скрипты управления
│   ├── run.sh                   # Универсальный запуск тестов
│   ├── run_baseline.sh         # Запуск baseline тестов
│   ├── run_regression.sh       # Запуск regression тестов
│   ├── generate_report.sh      # Генерация отчетов
│   ├── setup_pmm.sh            # Настройка PMM
│   │
│   ├── read-heavy.sql           # SQL-скрипты тестов
│   ├── write-heavy.sql
│   ├── planner-test.sql
│   └── api-sim.sql
│
├── pmm-external-exporters/      # Конфиги внешних экспортеров PMM
├── init-scripts/                # Дополнительные init-скрипты
├── init.sql/                    # SQL инициализация
│
├── baseline/                    # Результаты baseline тестов
├── regression/                  # Результаты regression тестов
├── reports/                     # Сводные отчеты
└── logs/                        # Логи pgbench
```

## Структура проекта

### Ключевые директории

| Директория | Назначение |
|------------|------------|
| `scripts/` | Основные скрипты управления, SQL-тесты |
| `pgbench-scripts/` | Скрипты для выполнения внутри контейнеров runner'ов |
| `pmm-external-exporters/` | Конфигурации экспортеров PMM |
| `baseline/` | Результаты базовых тестов (создается автоматически) |
| `regression/` | Результаты регрессионных тестов (создается автоматически) |
| `reports/` | Итоговые отчеты и сравнения (создается автоматически) |
| `logs/` | ЛогиExecution pgbench (создается автоматически) |

### Ключевые файлы

| Файл | Назначение |
|------|------------|
| `docker-compose.yml` | Основная конфигурация orch |
| `init-pgbench.sh` | Автоматическая инициализация БД через entrypoint |
| `pmm-agent.yaml` | Конфигурация PMM Agent |
| `pmm-setup.sh` | Скрипт настройки мониторинга |

## Типы нагрузочных тестов

Проект включает 5 различных типов тестов, каждый со своей спецификой:

### 1. Read-Heavy (`read-heavy.sql`)

**Цель**: Тестирование чтения (OLTP read-heavy)

**Характеристики**:
- Конcurrentность: 20 клиентов, 4 потока
- Длительность: 180 секунд
- Выполнение: `pgbench -f read-heavy.sql -c 20 -j 4 -T 180`

**Транзакция**:
```sql
BEGIN;
SELECT abalance FROM pgbench_accounts WHERE aid = :aid;
SELECT bid FROM pgbench_branches WHERE bid = :bid;
UPDATE pgbench_accounts SET abalance = abalance + 1 WHERE aid = :aid;
COMMIT;
```

**Распределение операций**: 2 SELECT + 1 UPDATE (66% чтение, 33% запись)

### 2. Write-Heavy (`write-heavy.sql`)

**Цель**: Тестирование записи (OLTP write-heavy)

**Характеристики**:
- Конcurrentность: 8 клиентов, 2 потока
- Длительность: 300 секунд

**Транзакция**:
```sql
BEGIN;
UPDATE pgbench_accounts SET abalance = abalance + :delta WHERE aid = :aid;
UPDATE pgbench_tellers SET tbalance = tbalance + :delta WHERE tid = :tid;
INSERT INTO pgbench_history (tid, bid, aid, delta, mtime) VALUES (:tid, :bid, :aid, :delta, now());
COMMIT;
```

**Распределение операций**: 2 UPDATE + 1 INSERT (100% запись)

### 3. TPC-C (`run.sh`)

**Цель**: Стандартизированный тест TPC-B-like

**Характеристики**:
- Подготовленные операторы (`-M prepared`)
- Ограниченная частота: `--rate=2000` (транзакций/сек)
- КонCurrentность: 16 клиентов, 4 потока
- Длительность: 240 секунд

**Особенности**: Использует стандартные pgbench транзакции (no custom SQL)

### 4. Planner Test (`planner-test.sql`)

**Цель**: Тестирование планировщика запросов (query planner)

**Характеристики**:
- Конcurrentность: 12 клиентов, 3 потока
- Длительность: 180 секунд

**Транзакция**:
```sql
BEGIN;
SELECT avg(abalance) FROM pgbench_accounts a1 
JOIN pgbench_accounts a2 ON a1.bid = a2.bid 
WHERE a1.aid = :aid1 AND a2.aid = :aid2;
SELECT count(*) FROM pgbench_accounts WHERE bid = :bid GROUP BY bid;
COMMIT;
```

**Особенности**: Сложные JOIN-запросы, агрегации, GROUP BY

### 5. API-Simulation (`api-sim.sql`)

**Цель**: Имитация REST API нагрузка (CRUD операции)

**Характеристики**:
- Конcurrentность: 24 клиента, 6 потоков
- Длительность: 360 секунд
- Прогресс: обновление каждые 30 секунд

**Транзакция** (имитация 3 REST-эндпоинтов):
```sql
BEGIN;
-- GET /users/:id/profile
SELECT * FROM pgbench_accounts WHERE aid = :account_id LIMIT 1;
-- POST /users/:id/transactions
INSERT INTO pgbench_history (tid, bid, aid, delta, mtime) VALUES (1, 1, :account_id, :amount, now());
-- PATCH /accounts/:id
UPDATE pgbench_accounts SET abalance = abalance + :amount WHERE aid = :account_id;
COMMIT;
```

**Особенности**: Комбинированные READ-WRITE транзакции, имитация реального API

## Установка и настройка

### Предварительные требования

- Docker 20.10+
- Docker Compose 2.0+
- Bash (Linux/macOS) или WSL2 (Windows)
- Минимум 2GB свободной RAM
- 10GB свободного дискового пространства

### Быстрый старт

#### 1. Клонирование и навигация

```bash
git clone <repository-url>
cd LoadTesting-Course-Project
```

#### 2. Запуск инфраструктуры

```bash
# Запуск только PostgreSQL и PMM (без тестов)
docker-compose up -d postgres-baseline postgres-rc pmm-server

# Или сразу все (инфраструктура + тесты)
docker-compose --profile test up -d
```

#### 3. Проверка статуса

```bash
docker-compose ps

# Ожидаемый вывод:
# Name                     State               Ports
# pgbench_baseline_postgres   running
# pgbench_rc_postgres         running
# pmm-server                  running
# pgbench_client_baseline    created (profile test)
# pgbench_client_rc          created (profile test)
```

#### 4. Настройка PMM (опционально, если pmm-client не используется)

```bash
./scripts/setup_pmm.sh
# или
docker-compose exec pmm-server pmm-agent setup ...
```

## Запуск тестов

### Baseline тесты

#### Способ 1: Через внешний скрипт

```bash
./scripts/run_baseline.sh
```

Скрипт выполняет:
1. Инициализацию базы (pgbench -i)
2. Запуск 5 тестов с разными параметрами:
   - `oltp_read_write`: 10 клиентов, 2 потока, 300 сек
   - `select_only`: 5 клиентов, 1 поток, 600 сек
   - `oltp_insert`: 20 клиентов, 4 потока, 300 сек
   - `read_intensive`: 50 клиентов, 8 потоков, 300 сек
   - `mixed`: 15 клиентов, 3 потока, 600 сек
3. Сохранение результатов в `baseline/` и `reports/`

#### Способ 2: Через docker-compose exec

```bash
# Запуск runner'а baseline
docker-compose exec pgbench-runner-baseline \
  bash -c "cd /scripts && ./run-pgbench.sh"
```

### Regression тесты

#### Способ 1: Через внешний скрипт

```bash
./scripts/run_regression.sh
```

Скрипт:
1. Запускает тесты (аналогично baseline)
2. Сравнивает результаты с baseline
3. Вычисляет отклонение в % по TPS
4. Сохраняет в `regression/` и `reports/differences.csv`

#### Способ 2: Через docker-compose exec

```bash
docker-compose exec pgbench-runner-rc \
  bash -c "cd /scripts && ./run-pgbench.sh"
```

### Кастомные тесты

#### Запуск произвольного SQL-файла

```bash
# Через pgbench внутри runner'а
docker-compose exec pgbench-runner-baseline \
  pgbench -f /scripts/custom-test.sql -c 10 -j 2 -T 300 pgbench

# Сохранение результатов
docker-compose exec pgbench-runner-baseline \
  pgbench -f /scripts/custom-test.sql -c 10 -j 2 -T 300 \
    --log=/tmp/custom.log \
    --output=/tmp/custom.json \
    pgbench

# Копирование результатов на хост
docker-compose cp pgbench-runner-baseline:/tmp/custom.json ./reports/
```

#### Использование универсального скрипта

```bash
cd scripts
./run.sh
```

Этот скрипт последовательно выполняет:
1. Read-Heavy (20c, 4j, 180s)
2. Write-Heavy (8c, 2j, 300s)
3. TPC-B (16c, 4j, 240s, --rate=2000)
4. Planner Test (12c, 3j, 180s)
5. API-Simulation (24c, 6j, 360s)

## Workflow регрессионного тестирования

### Полный цикл тестирования

```bash
# 1. Развертывание инфраструктуры
docker-compose up -d postgres-baseline postgres-rc pmm-server

# 2. Ожидание готовности (автоматически через healthcheck)
# Healthcare проверяет ~30 секунд

# 3. Запуск baseline тестов
./scripts/run_baseline.sh
# или
docker-compose exec pgbench-runner-baseline /scripts/run-pgbench.sh

# 4. Проверка результатов
ls -la baseline/
cat reports/oltp_read_write.json

# 5. Запуск regression тестов
./scripts/run_regression.sh

# 6. Анализ отклонений
cat reports/differences.csv

# 7. Генерация итогового отчета
./scripts/generate_report.sh

# 8. Просмотр метрик в PMM
# Открыть http://localhost в браузере

# 9. Остановка (если нужно)
docker-compose down
# Или с удалением volumes
# docker-compose down -v  # ОПАСНО: потеря всех данных!
```

### Автоматизация в CI/CD

```yaml
# .github/workflows/regression-test.yml (пример)
- name: Run baseline tests
  run: |
    docker-compose up -d postgres-baseline postgres-rc pmm-server
    sleep 30  # Wait for healthcheck
    ./scripts/run_baseline.sh

- name: Run regression tests
  run: |
    ./scripts/run_regression.sh
    cat reports/differences.csv

- name: Fail on regression
  run: |
    # Проверка, что отклонение TPS не больше 5%
    if [ $(awk -F, '{print $2}' reports/differences.csv | head -1 | tr -d '%') -gt 5 ]; then
      echo "Performance regression detected!"
      exit 1
    fi
```

## Мониторинг

### Доступ к PMM

- **HTTP**: http://localhost:80 или http://localhost (порт 80 → 8080)
- **HTTPS**: https://localhost:443 (порт 443 → 8443)
- **Логин**: `admin`
- **Пароль**: генерируется при первом запуске (обычно `admin`)

### Что мониторится

| Метрика | Источник | Описание |
|---------|----------|----------|
| **QAN** | pg_stat_statements | Query Analytics - анализ медленных запросов |
| **Metrics** | PostgreSQL | TPS, latency, connections, cache hit ratio |
| **System** | Node Exporter | CPU, Memory, Disk I/O, Network |
| **Dashboard** | PMM | Готовые дашборды PostgreSQL |

### Настройка PMM Agent

В `pmm-agent.yaml`:

```yaml
global:
  server_address: pmm:8080
  server_username: admin
  server_password: admin

services:
  postgresql_exporter:
    service_name: postgres
    host: postgres
    port: 5432
    username: postgres
    password: postgres
    query_source: pgstatements  # Использовать pg_stat_statements
```

Запуск:

```bash
./pmm-setup.sh
```

### Просмотр метрик через CLI

```bash
# Запуск pmm-agent контейнера
docker-compose up pmm-client

# Проверка статуса
docker-compose logs -f pmm-client

# Список добавленных сервисов
docker-compose exec pmm-client pmm-agent list-services

# Проверка метрик PostgreSQL
docker-compose exec pmm-client pmm-agent status
```

## Анализ результатов

### Структура отчетов

```
reports/
├── oltp_read_write.json      # Результаты теста read-write
├── select_only.json          # Результаты select-only
├── oltp_insert.json          # Результаты insert-теста
├── read_intensive.json       # Результаты read-intensive
├── mixed.json                # Результаты mixed-теста
├── differences.csv           # Сравнение baseline vs regression
└── summary.html              # Итоговый HTML-отчет (если генерируется)

baseline/                     # Копия результатов baseline
├── oltp_read_write.json
└── ...

regression/                   # Копия результатов regression
├── oltp_read_write.json
└── ...

logs/                         # Подробные логи pgbench
├── oltp_read_write.log       # Полный вывод pgbench
├── select_only.log
└── ...
```

### Формат JSON-отчетов

```json
{
  "latency": {
    "average": 0.524,
    "min": 0.102,
    "max": 2.341,
    "stddev": 0.187,
    "percentiles": {
      "50": 0.456,
      "75": 0.623,
      "90": 0.891,
      "99": 1.234
    }
  },
  "tps": 1245.67,
  "clients": 10,
  "duration": 300,
  "transactions": 373701,
  "queries": 747402,
  "start": "2024-01-15 10:30:00",
  "end": "2024-01-15 10:35:00"
}
```

### Ключевые метрики

| Метрика | Описание | Норма для baseline (scale=1) |
|---------|----------|-----------------------------|
| **TPS** | Transactions Per Second | ~1000-5000 (зависит от hardware) |
| **Latency avg** | Средняя задержка (ms) | < 1ms |
| **Latency 99p** | 99-й перцентиль (ms) | < 5ms |
| **Cache hit ratio** | Hit ratio buffers | > 99% |

### CSV сравнения (`differences.csv`)

```csv
oltp_read_write,2.3%
select_only,-1.1%
oltp_insert,5.2%
read_intensive,-0.8%
mixed,3.1%
```

**Интерпретация**:
- `+2.3%` - ухудшение (регрессия) на 2.3%
- `-1.1%` - улучшение на 1.1%

### Генерация сводного отчета

```bash
./scripts/generate_report.sh
```

Создает:
- `reports/summary.html` - HTML-отчет с графиками
- `reports/summary.csv` - агрегированные данные
- `reports/comparison.txt` - текстовое сравнение

## Конфигурации

### Основной: `docker-compose.yml`

**Версия**: 3.8

**Сервисы**:
- `postgres-baseline` (PostgreSQL 17)
- `postgres-rc` (PostgreSQL 17)
- `pmm-server` (Percona PMM 3)
- `pgbench-runner-baseline` (профиль "test")
- `pgbench-runner-rc` (профиль "test")

**Особенности**:
- Изоляция через отдельные volumes
- Ограничение ресурсов (0.2 CPU, 256MB RAM)
- Autostart: только PostgreSQL + PMM
- Runners: требуют `--profile test`

### Упрощенная: `o__docker-compose.yml`

**Отличия**:
- PostgreSQL 15 (вместо 17)
- Единый `postgres` вместо baseline/rc
- `test-runner` автозапускает все тесты
- Порт 5432 открыт наружу

**Использование**: Быстрое тестирование без сравнения baseline/rc

### Failover-тесты: `fail_docker-compose.yml`

**Особенности**:
- PostgreSQL 16 с `pg_stat_statements`
- SCRAM-SHA-256 аутентификация
- PMM client с привилегиями
- Настройки для симуляции отказов

**Использование**: Тестирование отказоустойчивости, HA scenarios

### Копия: `docker-compose copy.yml`

Практически идентична основному, возможные отличия:
- Открыт порт 5432 для baseline
- Изменены limits в `deploy.resources`

## Расширение системы

### Добавление нового теста

#### 1. Создайте SQL-файл

```sql
-- scripts/my-new-test.sql
\set var1 random(1, 100)
\set var2 random(1, 1000)
BEGIN;
SELECT * FROM pgbench_accounts WHERE aid = :var1;
UPDATE pgbench_accounts SET abalance = abalance + 1 WHERE aid = :var2;
COMMIT;
```

#### 2. Добавьте в скрипт запуска

Быстрый запуск:

```bash
docker-compose exec pgbench-runner-baseline \
  pgbench -f /scripts/my-new-test.sql -c 10 -j 2 -T 120 pgbench
```

Интеграция в `run_baseline.sh`:

```bash
run_test "my_new_test" 10 2 120 1 "my-new-test"
```

#### 3. При необходимости добавьте профиль в `profiles.json`

### Добавление нового runner'а

```yaml
pgbench-runner-custom:
  image: postgres:17
  container_name: pgbench_client_custom
  profiles: ["custom"]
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

Запуск:

```bash
docker-compose --profile custom up pgbench-runner-custom
```

### Интеграция с внешним мониторингом

Добавьте Prometheus exporter:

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

### Масштабирование

#### Увеличение PGBENCH_SCALE

```bash
# В docker-compose.yml измените:
environment:
  PGBENCH_SCALE: 10  # вместо 1 (10x больше данных)
```

Или через override:

```bash
export PGBENCH_SCALE=10
docker-compose up -d postgres-baseline postgres-rc
```

**Примечание**: При изменении scale необходимо пересоздать volumes:

```bash
docker-compose down -v
docker-compose up -d
```

#### Изменение ресурсов

```yaml
deploy:
  resources:
    limits:
      cpus: '0.5'      # вместо 0.2
      memory: 1G       # вместо 256MB
    reservations:
      cpus: '0.25'
      memory: 512M
```

## Устранение неполадок

### 1. Контейнеры не запускаются (healthcheck fails)

**Симптомы**: `docker-compose logs` показывает `unhealthy`.

**Решение**:
```bash
# Проверьте логи
docker-compose logs postgres-baseline

# Увеличьте лимиты healthcheck
# В docker-compose.yml:
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U pgbench"]
  interval: 15s
  timeout: 10s
  retries: 10
  start_period: 60s  # Добавить
```

### 2. Ошибка "permission denied" для volume

**Симптомы**: PostgreSQL не может записать в `/var/lib/postgresql/data`.

**Решение**:
```bash
# Linux/macOS
sudo chown -R 999:999 postgres_*

# Или пересоздайте volumes
docker-compose down -v
docker-compose up -d
```

### 3. Порт уже занят

**Симптомы**: `Error starting userland proxy: listen tcp 0.0.0.0:80: bind: address already in use`

**Решение**:
```bash
# Проверьте, что использует порт
netstat -tulpn | grep :80

# Измените порты в docker-compose.yml:
ports:
  - "8081:8080"   # вместо 80:8080
  - "8444:8443"   # вместо 443:8443
```

### 4. PMM не доступен

**Симптомы**: curl к http://localhost возвращает ошибку.

**Решение**:
```bash
# Проверьте логи PMM
docker-compose logs pmm-server

# Ожидание готовности (может занимать 2-3 минуты)
docker-compose logs -f pmm-server

# Проверьте healthcheck
docker-compose ps pmm-server

# Перезапустите PMM
docker-compose restart pmm-server
```

### 5. pgbench runner не запускается

**Симптомы**: `docker-compose up` не запускает pgbench-runner.

**Решение**:
```bash
# Runners используют profiles, нужно явно указать:
docker-compose --profile test up -d

# Или запустить отдельно:
docker-compose up pgbench-runner-baseline

# Проверьте depends_on:
docker-compose logs pgbench-runner-baseline
```

### 6. Memory limits слишком низкие

**Симптомы**: Out of memory, OOM killer.

**Решение**:
```bash
# Увеличьте memory limit в docker-compose.yml:
deploy:
  resources:
    limits:
      memory: 512M  # или 1G
```

### 7. Сравнение показывает большие отклонения

**Возможные причины**:
- Разная версия PostgreSQL (15 vs 17)
- Different `PGBENCH_SCALE`
- Разное время суток/нагрузка на хост
- Недостаточно времени warm-up

**Решение**:
```bash
# Убедитесь в идентичности конфигураций
docker-compose config postgres-baseline
docker-compose config postgres-rc

# Увеличьте warm-up время (до первых тестов)
docker-compose exec postgres-baseline pgbench -i -s 1 -warm-up 60

# Убедитесь, что baseline и regression запускаются в одинаковое время
```

## Метрики и KPI

### Основные показатели

| Метрика | Baseline Target | Regression Threshold | Критическое значение |
|---------|-----------------|----------------------|----------------------|
| **TPS** | > 1000 | > -5% deviation | < -10% |
| **Latency avg** | < 1ms | < 1.2x baseline | > 2x baseline |
| **Latency 99p** | < 5ms | < 1.5x baseline | > 3x baseline |
| **Cache hit ratio** | > 99% | > 98% | < 95% |

### Интеграция с Grafana

PMM имеет встроенные дашборды, но можно добавить внешний Grafana:

```yaml
# В docker-compose.yml
grafana:
  image: grafana/grafana:latest
  ports:
    - "3000:3000"
  volumes:
    - grafana-data:/var/lib/grafana
  networks:
    - monitoring-net
  depends_on:
    - pmm-server
```

Настройте Prometheus datasource на `pmm-server:9090`.

## Безопасность

### В production используйте:

1. **Secrets вместо environment**:

```yaml
secrets:
  postgres_password:
    file: ./secrets/postgres_password.txt

services:
  postgres-baseline:
    secrets:
      - postgres_password
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password
```

2. **Сетевые политики**:

```yaml
networks:
  monitoring-net:
    internal: true  # Блокировать внешний доступ
```

3. **SSH туннели** для PMM вместо открытия портов

4. **Регулярное обновление** образов:
```bash
docker-compose pull
docker-compose up -d
```

## Лицензия

[Укажите лицензию проекта]

## Поддержка

- Issues: https://github.com/...
- Документация: [ссылка на wiki]
- Контакты: [email/telegram]

---

**Автоматизируйте тестирование, следите за регрессиями, будьте уверены в качестве!** 🚀