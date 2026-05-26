# Plane — Project Management

[Plane](https://plane.so/) es un project manager open-source (alternativa a Jira/Linear) con:

- **Issues** con estados, prioridades, labels, asignaciones
- **Cycles** (sprints) con burndown charts
- **Modules** (épicas) para agrupar features
- **Pages** (wiki integrado tipo Notion)
- **Timeline/Gantt** para roadmaps
- **GitLab integration** — sync issues + MR automation
- **GitHub integration** — sync issues + PR automation

## Setup rápido

### Opción 1: Script automático (recomendado)

```bash
# En Linux/Mac
./scripts/setup-plane.sh
```

```powershell
# En Windows PowerShell
.\scripts\setup-plane.ps1
```

### Opción 2: Manual

```bash
# 1. Descargar setup
curl -fsSL -o setup.sh https://github.com/makeplane/plane/releases/latest/download/setup.sh
chmod +x setup.sh

# 2. Ejecutar instalación
./setup.sh
# → Seleccionar opción 1 (Install)
# → Genera plane-app/docker-compose.yml y plane-app/plane.env

# 3. Configurar environment
# Editar plane-app/plane.env:
#   LISTEN_HTTP_PORT=8080
#   WEB_URL=http://localhost:8080
#   CORS_ALLOWED_ORIGINS=http://localhost:8080

# 4. Iniciar servicios
./setup.sh
# → Seleccionar opción 2 (Start)

# 5. Acceder
# → http://localhost:8080
```

## Post-instalación

1. Crear workspace: `FEL-Bolivia` (Facturación Electrónica Bolivia)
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
