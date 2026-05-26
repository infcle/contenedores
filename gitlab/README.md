# GitLab CE — Repositorios + CI/CD

Próximamente: instancia GitLab Community Edition para:

- **Repositorios** — kbi_billing_ui, kb_billing_api, kbi_billing_doc
- **CI/CD pipelines** — Tests automáticos por PR y rama
- **Container Registry** — Imágenes Docker privadas
- **Plane Integration** — Sync issues + MR automation

## Stack planeado

| Componente | Imagen | Puerto |
| ---------- | ------ | ------ |
| GitLab CE | `gitlab/gitlab-ce:latest` | 8929 (HTTP) |
| PostgreSQL | (built-in) | — |
| Redis | (built-in) | — |
| Runner | `gitlab/gitlab-runner:latest` | — |

## Requisitos

- CPU: 4 cores
- RAM: 6-8 GB
- Disco: 50 GB+ SSD

## Instalación (pendiente)

```bash
docker compose -f gitlab/docker-compose.yml up -d
```
