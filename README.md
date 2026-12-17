# Apache 2.4 + 1C:Enterprise (`wsap24.so`)

Минимальный multi-stage Docker-образ на базе `httpd:2.4` (Debian slim) для публикации нескольких информационных баз 1С за reverse-proxy.

## Особенности
- **Только веб-расширение (`ws`)**: в финальный образ попадают только файлы модуля `wsap24.so` и его runtime-зависимости (без сервера 1С, клиента, JRE и исходного дистрибутива).
- **Современные и старые платформы**: поддерживаются дистрибутивы **8.3.20+** (`.run`) и **<= 8.3.19** (`.deb`), а также сборка из локального файла или по URL.
- **Без Alpine**: используется `debian:bookworm-slim` (`httpd:2.4`), так как бинарники 1С собраны под `glibc`.
- **Публикация без пересборки**: достаточно разложить `default.vrd` по папкам `./publications/<имя_базы>/default.vrd`.
- **Готовность к reverse-proxy**: настроен `mod_remoteip` (`X-Forwarded-For`) и `/healthz`.

## Сборка образа

### Вариант 1: из локального дистрибутива
Положите архив или установщик 1С в каталог `dist/` и соберите образ:

```bash
docker build \
  --build-arg ONEC_DIST_FILE=dist/server64_8_3_25_1394.tar.gz \
  -t apache-1c:8.3.25.1394 .
```

### Вариант 2: скачивание по URL
```bash
docker build \
  --build-arg ONEC_DIST_URL=https://repo.example.local/1c/server64_8_3_25_1394.tar.gz \
  -t apache-1c:8.3.25.1394 .
```

Для старых версий (`<= 8.3.19`, `.deb`) команда сборки точно такая же — скрипт [install-1c.sh](scripts/install-1c.sh) сам определит тип дистрибутива.

## Публикация нескольких баз

1. Скопируйте `.env.example` в `.env` и укажите нужные параметры.
2. Создайте для каждой базы каталог внутри `publications/`:
   - `publications/buh/default.vrd`
   - `publications/zup/default.vrd`
3. Запустите контейнер:

```bash
docker compose up -d --build
```

При старте [entrypoint.sh](scripts/entrypoint.sh) автоматически:
- найдёт все `*/default.vrd` в `/publications`;
- извлечёт атрибут `base="..."` из `.vrd` (если не задан — использует имя папки);
- сгенерирует конфиги Apache и проверит их через `httpd -t`.

Если для конкретной базы нужны нестандартные директивы Apache, положите рядом с `default.vrd` файл `apache.conf` — он будет использован вместо автогенерации.

## Несколько версий 1С за reverse-proxy

Вы можете поднять отдельный контейнер для каждой версии платформы (например, на портах `8080` и `8081`) и маршрутизировать запросы в Nginx:

```nginx
location /buh/ {
    proxy_pass http://127.0.0.1:8080/buh/;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```
