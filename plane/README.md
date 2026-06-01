# Plane

Stack Docker Compose para levantar [Plane](https://plane.so/) con sus servicios
necesarios: aplicación web, API, workers, base de datos, Redis, RabbitMQ,
MinIO y proxy.

## Uso

```bash
# 1. Parado en esta carpeta
cd contenedores/plane

# 2. Crear configuración local si todavía no existe
cp .env.example .env

# 3. Iniciar todos los servicios
docker compose up -d

# 4. Abrir
# http://localhost:8080
#
# Si lo configuraste con la IP LAN del host:
# http://<IP_DEL_HOST>:8080

# 5. Para frenar
docker compose down

# 6. Ver logs
docker compose logs -f
```

> Docker Compose carga `.env` automáticamente desde esta carpeta. No uses `plane.env`
> salvo que también agregues `--env-file`, porque si no terminás levantando otra configuración.

## Configuración

La configuración local vive en `.env`.

El archivo versionado es `.env.example`; usalo como plantilla:

```bash
cp .env.example .env
```

Variables principales:

| Variable | Uso |
| --------- | --- |
| `APP_RELEASE` | Versión de las imágenes de Plane |
| `APP_DOMAIN` | Dominio o IP por donde se accede a Plane |
| `WEB_URL` | URL pública de Plane |
| `CORS_ALLOWED_ORIGINS` | Origen permitido para requests del navegador |
| `LISTEN_HTTP_PORT` | Puerto HTTP publicado en el host |
| `LISTEN_HTTPS_PORT` | Puerto HTTPS publicado en el host |
| `SITE_ADDRESS` | Puerto interno donde escucha el proxy dentro del contenedor |

> Importante: `LISTEN_HTTP_PORT` y `SITE_ADDRESS` no representan lo mismo.
>
> En este compose:
>
> ```env
> LISTEN_HTTP_PORT=8080
> SITE_ADDRESS=:80
> ```
>
> `LISTEN_HTTP_PORT=8080` es el puerto publicado en tu máquina o server.
> `SITE_ADDRESS=:80` es el puerto interno donde Caddy escucha dentro del
> contenedor `proxy`.

## Exponer en red local

Si querés abrir Plane desde otra máquina de tu misma red, usá la IPv4 LAN de tu
equipo host.

En Windows:

```powershell
ipconfig
```

Buscá la IPv4 del adaptador real de red, no las de WSL/Hyper-V. Ejemplo:

```txt
Dirección IPv4: 172.21.11.56
```

Después ajustá `.env`:

```env
APP_DOMAIN=172.21.11.56
WEB_URL=http://172.21.11.56:8080
CORS_ALLOWED_ORIGINS=http://172.21.11.56:8080
LISTEN_HTTP_PORT=8080
SITE_ADDRESS=:80
```

Y entrá desde otro equipo con:

```txt
http://172.21.11.56:8080
```

Si no responde desde otro equipo, revisá el firewall de Windows y permití el
puerto `8080/TCP` para la red privada/local. El compose ya publica el puerto en
el host; el bloqueo típico en Windows es el firewall, no Docker.

## Levantar en un server

Para usar este stack en un server, ajustá `.env` con el dominio o IP del server:

```env
APP_DOMAIN=plane.midominio.local
WEB_URL=http://plane.midominio.local:8080
CORS_ALLOWED_ORIGINS=http://plane.midominio.local:8080
LISTEN_HTTP_PORT=8080
SITE_ADDRESS=:80
```

Si vas a poner un reverse proxy externo delante, dejá que ese proxy maneje
HTTPS y publicá Plane solo por el puerto interno que definas.

## Proxy

El servicio `proxy` es la entrada HTTP/HTTPS del stack. No lo comentes salvo que
tengas otro reverse proxy externo configurado para enrutar hacia:

- `web`
- `api`
- `space`
- `admin`
- `live`

Si comentás `proxy` sin reemplazarlo por otro, los servicios quedan vivos dentro
de la red Docker, pero no vas a tener un puerto publicado para abrir Plane desde
el navegador.

## Bridge Plane → GitHub

Este stack puede levantar un bridge interno para sincronizar issues de Plane
hacia GitHub Issues usando webhooks.

Flujo:

```txt
Plane webhook -> bridge -> GitHub Issues API
```

El bridge corre dentro de la red Docker y publica `127.0.0.1:3000` solo para
health/backfill desde el host. No queda abierto a toda la LAN.

Configurá el webhook de Plane usando la URL interna:

```txt
http://bridge:3000/webhooks/plane?token=<BRIDGE_SHARED_SECRET>
```

Variables requeridas en `.env`:

| Variable | Uso |
| -------- | --- |
| `BRIDGE_SHARED_SECRET` | Token compartido para aceptar webhooks/backfill |
| `GITHUB_TOKEN` | Token GitHub con permisos mínimos de Issues |
| `PLANE_EXTERNAL_URL` | URL pública de Plane para backlinks en GitHub |
| `PROJECT_MAP` | Mapeo JSON entre proyectos de Plane y repos GitHub |

Ejemplo de `PROJECT_MAP`:

```env
PROJECT_MAP=[{"planeProjectId":"plane-project-uuid","githubRepo":"owner/repo","planeProjectName":"project-name"}]
```

> No uses `WEBHOOK_ALLOWED_IPS=*` / `WEBHOOK_ALLOWED_HOSTS=*` salvo para una
> prueba local y controlada. Si el bridge queda accesible desde la red, cualquier
> origen podría intentar disparar sincronizaciones.

## Storage local

Este stack no usa AWS. Usa `plane-minio` como storage local compatible con S3.

Vas a ver variables como `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` y
`AWS_S3_ENDPOINT_URL` porque Plane usa esos nombres para configurar clientes S3.
En esta configuración apuntan a:

```env
AWS_S3_ENDPOINT_URL=http://plane-minio:9000
AWS_S3_BUCKET_NAME=uploads
```

O sea: **protocolo S3, backend local MinIO**. No hay dependencia con AWS.

## Servicios

| Servicio | Imagen | Rol |
| -------- | ------ | --- |
| `proxy` | makeplane/plane-proxy | Reverse proxy (nginx) |
| `web` | makeplane/plane-frontend | UI Next.js |
| `space` | makeplane/plane-space | Espacios públicos |
| `admin` | makeplane/plane-admin | Admin interface |
| `api` | makeplane/plane-backend | API Django |
| `worker` | makeplane/plane-backend | Background tasks |
| `beat-worker` | makeplane/plane-backend | Scheduler |
| `migrator` | makeplane/plane-backend | DB migrations (one-shot) |
| `live` | makeplane/plane-live | Tiempo real (SSE) |
| `plane-db` | postgres:15.7-alpine | Base de datos |
| `plane-redis` | valkey:7.2.11-alpine | Cache/queue |
| `plane-mq` | rabbitmq:3.13.6 | Message queue |
| `plane-minio` | minio/minio | S3 storage |
