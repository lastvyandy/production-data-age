# Installation guide

## Requirements

- Git, Python 3.10 or newer, and Docker with the Compose v2 plugin.
- Linux/amd64 container support and sufficient free disk space for both images.
- Local TCP port 8089 available for the default installation or 8090 for the separate test installation.

The original local test used Docker Desktop on Windows, PostgreSQL 18.6, Apache AGE 1.8.0 and Superset 5.0.0. The commands below use PowerShell. Run each command separately and stop on error.

## 1. Get the repository

Choose one of the following blocks. Start in the parent directory of your projects.

### Default installation

```powershell
git clone --branch iteration-6-clean-install https://github.com/lastvyandy/production-data-age.git
Set-Location production-data-age
```

### Separate installation on the same computer

```powershell
git clone --branch iteration-6-clean-install https://github.com/lastvyandy/production-data-age.git production-data-age-clean
Set-Location production-data-age-clean
```

### Check existing projects

```powershell
docker compose version
docker compose ls --all
docker volume ls --filter "label=com.docker.compose.project=production-age-final"
```

Check the list for an existing `production-age-final` project or volumes. A new clone on the same Docker host can still reuse old volumes. For a clean test, use a new project with empty volumes. If you already have a working installation, keep its original checkout and configuration and use section 7 to restart it.

## 2. Prepare the installation

The default project is `production-age-final`. Use a fresh PowerShell session without overrides for `COMPOSE_PROJECT_NAME` or `SUPERSET_PORT`. Run the commands below in the folder you selected in section 1.

```powershell
py scripts/demo.py prepare
git check-ignore docker/.env
```

### Second installation only

In the new clone only, edit the generated `docker/.env`. Change `SUPERSET_PORT=8089` to `SUPERSET_PORT=8090` and add `COMPOSE_PROJECT_NAME=production-age-clean` on its own line. Use port 8090 throughout the guide. Check that the new project has no containers or volumes. Both lists should be empty.

```powershell
docker ps -a --filter "label=com.docker.compose.project=production-age-clean" --format "{{.Names}}"
docker volume ls --filter "label=com.docker.compose.project=production-age-clean" --format "{{.Name}}"
```

### Check the target and download the images

Confirm the project name before pulling or starting services. Expect `production-age-final` for the default installation or `production-age-clean` for the second one. Stop if the name differs.

```powershell
(docker compose --env-file docker/.env -f compose.final.yaml config --format json | ConvertFrom-Json).name
docker compose --env-file docker/.env -f compose.final.yaml pull
```

Use `python` or `python3` if the Windows Python launcher is unavailable. The prepare command checks the fixture and dashboard archive, generates credentials in `docker/.env` if absent and validates Compose. Look for `Configuration OK`. Git should print `docker/.env`. Docker can reuse cached layers when pulling the pinned images.

Keep `docker/.env` private. It must not be committed. Keep the same secret key and database passwords when restarting an existing installation. If the local port is occupied, change `SUPERSET_PORT` before starting the stack and use that port in the browser.

## 3. Initialize PostgreSQL and Apache AGE

```powershell
py scripts/setup_final_db.py
```

The script starts the database, checks the versions, creates the graph, loads the fixture, executes the graph checks, refreshes the BI snapshots, creates dashboard views, executes analytical checks, configures the BI reader and updates PostgreSQL statistics.

Expected results: 38 nodes, 46 relationships, 18 graph checks, 7 dashboard checks, two readable executions, and `FINAL_DB_OK`.

## 4. Initialize Superset

Run the following commands individually for the first installation. The admin creation command asks for a password and confirmation; keep the password private.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml run --rm superset superset db upgrade
docker compose --env-file docker/.env -f compose.final.yaml run --rm superset superset fab create-admin --username admin --firstname Demo --lastname Admin --email admin@example.invalid
docker compose --env-file docker/.env -f compose.final.yaml run --rm superset superset init
docker compose --env-file docker/.env -f compose.final.yaml up -d --wait superset
docker compose --env-file docker/.env -f compose.final.yaml ps
```

Once Superset is healthy, check its HTTP endpoint:

```powershell
$address = docker compose --env-file docker/.env -f compose.final.yaml port superset 8088
$baseUrl = "http://$address"
Write-Output $baseUrl
(Invoke-WebRequest -Uri "$baseUrl/health" -UseBasicParsing).Content
```

The expected response is `OK`. Open the printed URL and sign in as `admin` using the password just created. This account is independent of PostgreSQL and any existing Superset instance.

## 5. Restore the dashboards

Open **Dashboards**, choose **Import dashboards**, and select `superset/exports/iteration-5-dashboards.zip`. Import the archive without extracting it.

The exported database password is masked. If the import requests a password, copy the BI password locally with:

```powershell
((Get-Content .\docker\.env | Where-Object { $_ -match '^BI_PASSWORD=' }) -replace '^BI_PASSWORD=', '') | Set-Clipboard
```

Paste it into the database password field and complete the import. Clear the clipboard afterwards with `Set-Clipboard -Value ' '`.

The restored database connection uses the following settings:

| Setting | Value |
|---|---|
| Host | `age_postgres_test` (network alias inside the new stack) |
| Port | 5432 |
| Database | `production_db` |
| Username | `production_superset` |
| Password | Local `BI_PASSWORD` |

If no password prompt appears and charts cannot connect, edit the imported database connection and enter the BI password. Do not use the PostgreSQL superuser or Superset web password for the data connection.

Expected inventory: three dashboards, 19 charts and nine datasets. The exported dashboards may remain drafts; use the administrator account for the demonstration.

## 6. Verify the installation

Run this after importing the ZIP.

```powershell
py scripts/demo.py check
```

The check reads the published port, calls Superset's health endpoint and connects from the Superset container to PostgreSQL with the local BI password. It checks both execution IDs, counts the dashboards, charts and datasets in the local SQLite metadata, then runs the nine SQL queries. Expect `Superset health OK`, `BI login and executions OK`, `Superset inventory OK` and finally `DEMO_QUERIES_OK`.

The counts assume an empty Superset installation before import. This test uses the password in `docker/.env` directly. Open the charts to verify the password saved during import and test the filters.

Follow [the demonstration checklist](DEMONSTRATION.md). The three dashboards should load, their filters should return the expected values, and missing planned or specified values should remain unavailable.

## 7. Stop or restart

Run the first command to stop the stack. To resume, run the second command and repeat section 6.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml stop
docker compose --env-file docker/.env -f compose.final.yaml up -d --wait
```

These commands preserve the database and Superset metadata volumes. Do not use `down -v` unless deliberately deleting the isolated installation and all of its data. The earlier installation on port 8088 is not required by this stack.

## Troubleshooting

- If a container fails, inspect its logs with `docker compose --env-file docker/.env -f compose.final.yaml logs --tail 80 age superset`.
- If the web login fails, reset only the new Superset administrator using the command below and try an incognito window. Cookies on localhost may interfere with another Superset instance.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml exec superset superset fab reset-password --username admin
```

- If an image cannot be downloaded by digest, record the error rather than silently using a newer tag. Version checks in the setup script must pass.
- If data loading fails, inspect the first failing check before proceeding. Do not restore dashboards against a partially initialized database.

## Scope

This is a local academic prototype. Superset uses SQLite metadata, a single Gunicorn worker, and a development image. CSP and rate-limit storage warnings are known limitations; the service is bound to loopback. Production hardening, automated graph refresh, real industrial data and large-scale performance tests are outside the verified scope.
