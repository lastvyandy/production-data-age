# Install the prototype on Windows

Use PowerShell with Git, Python 3.10+ and Docker Desktop running Linux containers (amd64). The tested setup used Python 3.10.11 and Docker Compose v2.35.1. If Windows uses `python` instead of `py`, substitute it throughout. Docker provides PostgreSQL, Apache AGE and Superset. The Python scripts use the standard library.

For a first installation, use the four steps below. If you already installed the demo, [restart it](#restart-an-existing-installation). To keep a working copy and test a fresh installation alongside it, see [second installation](#second-installation).

## 1. Get the files and prepare the database

Open PowerShell in the folder where you keep projects. If you already have a current `main` checkout, open PowerShell in its root and skip the first block. Run the commands one at a time and stop if any fails.

```powershell
git clone https://github.com/lastvyandy/production-data-age.git
Set-Location production-data-age
```

Keep this window open in the repository root. The default project is `production-age-final` and uses port 8089. If you have run this project before, use the original checkout and credentials or follow the second installation instructions. Start with a free port and a PowerShell session without overrides for `COMPOSE_PROJECT_NAME` or `SUPERSET_PORT`.

```powershell
py scripts/demo.py prepare
```

Wait for `Configuration OK`. The script checks the sample data and dashboard archive and creates `docker/.env` if missing. Keep this file private and retain it for restarts. If port 8089 is busy, change `SUPERSET_PORT` in this file before continuing.

### Start the database

```powershell
py scripts/setup_final_db.py
```

Compose downloads missing images automatically. The first run may take several minutes. The script creates the graph, loads 38 nodes and 46 relationships, runs 18 graph checks and 7 dashboard checks, and sets up the BI account. Continue when you see `FINAL_DB_OK`.

## 2. Start Superset

Run the first command and wait for the migrations to finish.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml run --rm superset superset db upgrade
```

Create the web account once. Choose a password and enter it twice when prompted. The terminal hides what you type.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml run --rm superset superset fab create-admin --username admin --firstname Demo --lastname Admin --email admin@example.invalid
```

After `Admin User admin created`, initialize permissions and start the web service.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml run --rm superset superset init
docker compose --env-file docker/.env -f compose.final.yaml up -d --wait superset
```

Once the service is healthy, open [Superset](http://localhost:8089) and sign in as `admin` with the password you chose. If you changed the port, use that port instead.

## 3. Import the dashboards

1. Open **Dashboards** and choose **Import dashboards**.
2. Select `superset/exports/iteration-5-dashboards.zip` from this checkout. Leave the ZIP intact.
3. When Superset asks for the **database password**, run the following command in the same PowerShell window. It copies the generated BI password to the clipboard.

```powershell
((Get-Content .\docker\.env | Where-Object { $_ -match '^BI_PASSWORD=' }) -replace '^BI_PASSWORD=', '') | Set-Clipboard
```

Paste it into **Password** with Ctrl+V and click **Import**. Clear the clipboard with `Set-Clipboard -Value ' '`. The admin account can open all three dashboards even if they appear as drafts.

## 4. Verify the result

```powershell
py scripts/demo.py check
```

Look for `Superset health OK`, `BI login and executions OK`, `Superset inventory OK` and finally `DEMO_QUERIES_OK`. The inventory check expects 3 dashboards, 19 charts and 9 datasets in a fresh Superset instance.

The script uses the password from `docker/.env` and runs nine SQL queries. To check the connection saved during import, open **AS-02** and select **EX-001**. Expect 1000 kg in, 1000 kg out and 90 minutes. Use the [demonstration checklist](DEMONSTRATION.md) for the other filters and expected results.

## Restart an existing installation

From the original checkout with its original `docker/.env`, run this whenever you want to resume.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml up -d --wait
```

When finished, stop both services and keep their data.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml stop
```

## Second installation

A new clone alone can reuse existing Docker volumes. For an independent test, start in the parent folder and use a fresh PowerShell session. Check that port 8090 is free and that both Docker commands below return empty lists. If either lists resources, stop and identify the existing installation first.

```powershell
docker ps -a --filter "label=com.docker.compose.project=production-age-clean" --format "{{.Names}}"
docker volume ls --filter "label=com.docker.compose.project=production-age-clean" --format "{{.Name}}"
```

```powershell
git clone https://github.com/lastvyandy/production-data-age.git production-data-age-clean
Set-Location production-data-age-clean
py scripts/demo.py prepare
notepad .\docker\.env
```

In the new file, change `SUPERSET_PORT=8089` to `SUPERSET_PORT=8090` and add `COMPOSE_PROJECT_NAME=production-age-clean` on a new line. Save and close the file. Check the resolved project before starting any containers.

```powershell
(docker compose --env-file docker/.env -f compose.final.yaml config --format json | ConvertFrom-Json).name
```

Continue only if the output is `production-age-clean`. Go to [Start the database](#start-the-database) in this new checkout and use http://localhost:8090 in step 2. Use a private window if another Superset session is open.

## Troubleshooting

- **Docker connection error** — Start Docker Desktop and wait for the Linux engine. Run `docker info` to check it is ready.
- **Image download failed** — Run `docker compose --env-file docker/.env -f compose.final.yaml pull` to identify the failing image. Keep the pinned digests. Setup checks for PostgreSQL 18.6 and AGE 1.8.0.
- **Service failed to start** — Run `docker compose --env-file docker/.env -f compose.final.yaml logs --tail 80 age superset`.
- **Forgot the web password** — Run `docker compose --env-file docker/.env -f compose.final.yaml exec superset superset fab reset-password --username admin` from the matching checkout.
- **Charts cannot connect** — Check the imported database connection. Use host `age_postgres_test` (a Compose network alias), port `5432`, database `production_db`, user `production_superset` and the BI password from step 3.
- **Empty pressure chart for EX-002** — This is expected. The sample contains no pressure reading for that execution.

This local demo uses a Superset development image, SQLite metadata, one Gunicorn worker and loopback access. The tested setup reports warnings about CSP and in-memory rate limiting. Keep it local.
