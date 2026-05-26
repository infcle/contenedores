# Plane — Project Management

[Plane](https://plane.so/) es un project manager open-source (alternativa a Jira/Linear) con:

- **Issues** con estados, prioridades, labels, asignaciones
- **Cycles** (sprints) con burndown charts
- **Modules** (épicas) para agrupar features
- **Pages** (wiki integrado tipo Notion)
- **Timeline/Gantt** para roadmaps
- **GitLab integration** — sync issues + MR automation
- **GitHub integration** — sync issues + PR automation

## Cómo usarlo

```bash
# 1. Parado en esta carpeta
cd contenedores/plane

# 2. Iniciar todos los servicios
docker compose up -d

# 3. Abrir
# http://localhost:8080

# 4. Para frenar
docker compose down

# 5. Ver logs
docker compose logs -f
```

## Servicios

| Servicio | Imagen | Rol |
|----------|--------|-----|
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

## Post-instalación

1. Crear workspace: `FEL-Bolivia`
2. Crear proyectos:
   - `kbi_billing_ui` — Frontend Angular
   - `kb_billing_api` — Backend Spring Boot
   - `kbi_billing_doc` — Documentación
3. Configurar Cycles (sprints) desde el ROADMAP
4. Conectar GitLab (cuando esté activo) → Integrations

## Próximos pasos

- [ ] Agregar GitLab CE self-hosted
- [ ] Configurar GitLab MR automation con Plane
- [ ] Integrar pipelines CI/CD
