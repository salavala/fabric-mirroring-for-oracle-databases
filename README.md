# Fabric Mirroring for Oracle Databases

Mirror an Oracle database running in Docker on your laptop into Microsoft Fabric, showing an **initial load** and **incremental (CDC) changes**.

```
Oracle 23ai Free (Docker, localhost:1521/FREEPDB1)
   └─ LogMiner CDC ─► On-premises data gateway (same laptop) ─► Fabric Mirrored Oracle DB ─► OneLake / SQL analytics endpoint
```

> Presenting to a customer? Build the environment below, then follow [DEMO-SCRIPT.md](DEMO-SCRIPT.md) (checklist, talk track, live steps, fallback fixes).

## Prerequisites
- Windows with PowerShell and **Docker Desktop installed and running**. The demo Oracle database runs in a Docker container (`gvenzl/oracle-free:23-slim`, Oracle Database 23ai Free), so no local Oracle installation is needed. Check with `docker version` and `docker ps`.
- The Oracle container image (~2 GB download on first start), about 4 GB free RAM for Docker, and port `1521` free on the machine. The same machine runs the data gateway and reaches Oracle at `localhost:1521`.
- A Fabric workspace on Trial/Premium/Fabric capacity that you can sign in to with your own Microsoft Entra (work or school) account
- Admin rights to install the on-premises data gateway (version 3000.282.5 or later)

### Prerequisite: Oracle database in a Docker container
Skip any step you've already done.

1. **Install Docker Desktop** (WSL 2 backend). Download from https://www.docker.com/products/docker-desktop/ or run in an admin PowerShell:
   ```powershell
   winget install -e --id Docker.DockerDesktop
   ```
   Restart if prompted, start Docker Desktop, and wait until it reports *Engine running*. Verify:
   ```powershell
   docker version
   docker run --rm hello-world
   ```
2. **Get this repo** and open a PowerShell window in it:
   ```powershell
   git clone https://github.com/salavala/fabric-mirroring-for-oracle-databases.git
   cd fabric-mirroring-for-oracle-databases
   ```
   (Or download the ZIP from GitHub and extract it.) If the repo is private, you need access to it first.
3. **Pull the Oracle image** (optional, it also downloads on first start):
   ```powershell
   docker pull gvenzl/oracle-free:23-slim
   ```
4. **Start the Oracle container.** [Step 1](#step-1--build-the-oracle-environment) does this and the rest of the database setup for you with `.\scripts\setup-oracle.ps1`. To start only the container:
   ```powershell
   docker compose up -d
   docker ps    # oracle-mirror-demo should show (healthy) after a few minutes
   ```
   It publishes port 1521 and keeps data in the `oracle-data` Docker volume.
5. **Check you can connect:**
   ```powershell
   'select banner from v$version;' | docker exec -i oracle-mirror-demo sqlplus -s '/ as sysdba'
   ```
   The banner should read `Oracle ... Database ... Free` (the 23-slim image currently reports Oracle AI Database 26ai Free, release 23.x).

## Contents
| Path | Purpose |
|---|---|
| `docker-compose.yml` | Oracle Free container (`gvenzl/oracle-free:23-slim`) |
| `sql/01_enable_archivelog.sql` | Archive log mode + supplemental logging (CDB root) |
| `sql/02_create_schema.sql` | `fabric_mirror` sync user, `demo` schema, tables, table-level supplemental logging |
| `sql/03_initial_load.sql` | 10 customers, 5 products, 50 orders |
| `sql/04_incremental_changes.sql` | 2 new customers, 5 new orders, updates, 1 delete |
| `scripts/setup-oracle.ps1` | Builds the whole Oracle side |
| `scripts/run-incremental.ps1` | Applies the incremental changes |
| `scripts/cleanup.ps1` | Removes container and data |

## Step 1 – Build the Oracle environment
```powershell
cd demos\oracle-mirroring
.\scripts\setup-oracle.ps1
```
First start takes a few minutes. The script starts the container, enables ARCHIVELOG, creates users/tables and loads the initial data.
Expected counts: customers 10, products 5, orders 50. Verify:
```powershell
'select log_mode from v$database;' | docker exec -i oracle-mirror-demo sqlplus -s '/ as sysdba'   # ARCHIVELOG
```

Credentials (demo only): `sys / DemoSys#2026`, `fabric_mirror / FabricMirror#2026`, `demo / Demo#2026`.

## Step 2 – Install the on-premises data gateway
1. Download from https://aka.ms/opdg and install (standard mode).
2. Sign in with the same Microsoft Entra account you use for your Fabric workspace, then register a new gateway (e.g. `oracle-demo-gw`).
3. Confirm the gateway shows **Online** in Fabric → ⚙ Settings → *Manage connections and gateways* → *On-premises data gateways* tab.

## Step 2b – Install the Oracle ODP.NET managed driver on the gateway machine (required)
Without it, the connection test fails with: `Cannot load managed ODP.NET driver ... Unable to find the requested .Net Framework Data Provider`.

1. Download **64-bit ODAC Xcopy** (e.g. `ODAC19.32Xcopy_x64.zip`) from https://www.oracle.com/database/technologies/net-downloads.html (free Oracle account needed) and unzip to a short path, e.g. `C:\oracle\odac-xcopy`.
2. In an **admin** Command Prompt, install the **managed** driver (`odpm`). Do not use `odp.net4`; that is the unmanaged driver and does not fix the error:
   ```cmd
   cd /d C:\oracle\odac-xcopy
   install.bat odpm C:\oracle\odac odac true true
   ```
   Arguments: component, Oracle home path, Oracle home name, install dependents, machine-wide configuration (registers the driver in `machine.config`/GAC).
3. Verify:
   ```powershell
   Get-ChildItem C:\oracle\odac -Recurse -Filter Oracle.ManagedDataAccess.dll
   Select-String C:\Windows\Microsoft.NET\Framework64\v4.0.30319\Config\machine.config -Pattern 'Oracle.ManagedDataAccess' | Select -First 2
   ```
   If the files exist but `machine.config` has no entry, run `cd /d C:\oracle\odac; configure.bat odpm odac true true`.
4. Restart the gateway: `Restart-Service PBIEgwService`.

## Step 3 – Create the connection and mirrored database
1. In Fabric, open your workspace → **New item → Mirrored Oracle** (or *Mirrored database → Oracle Database*).
   (Alternatively create the connection first: *Manage connections and gateways* → **Connections** tab → **+ New** → **On-premises**.)
2. New connection:
   - Server: `localhost:1521/FREEPDB1`
   - Gateway: `oracle-demo-gw`
   - Authentication: Basic – `fabric_mirror` / `FabricMirror#2026`
3. Select tables **manually**: `DEMO.CUSTOMERS`, `DEMO.PRODUCTS`, `DEMO.ORDERS`. Avoid **Auto**: `fabric_mirror` has `SELECT ANY TABLE`, so Auto also picks up Oracle internal tables such as `AUDSYS.AUD$UNIFIED`, which show as *Running with warnings*. If already added, remove them under **Configure replication**.
4. **Connect** → name it `oracle_mirror_demo` → **Create mirrored database**.

## Step 4 – Validate the initial load
Open the mirrored database → **Monitor replication**: tables should show *Running* with 10 / 5 / 50 rows. In the SQL analytics endpoint:
```sql
SELECT 'customers', COUNT(*) FROM DEMO.CUSTOMERS
UNION ALL SELECT 'products', COUNT(*) FROM DEMO.PRODUCTS
UNION ALL SELECT 'orders', COUNT(*) FROM DEMO.ORDERS;
```

## Step 5 – Incremental load
```powershell
.\scripts\run-incremental.ps1
```
Expected in Oracle and (after a short delay) Fabric: customers 12, orders 54 (+5 inserts, −1 delete), updated order statuses, one customer segment change. Re-run the SQL above to confirm.

Replication latency is typically seconds to a few minutes (allow up to ~10). Check **Monitor replication**; the SQL analytics endpoint can lag the mirror slightly. If you already ran the incremental script while testing, reset first with `cleanup.ps1` then `setup-oracle.ps1` to get a clean initial load.

## Troubleshooting
- **`Cannot load managed ODP.NET driver`:** install the `odpm` component as in Step 2b, then restart `PBIEgwService`.
- **`AUDSYS.AUD$UNIFIED` shows *Running with warnings*:** it is an Oracle internal audit table pulled in by Auto selection; remove it and keep only the three DEMO tables.
- **Check Oracle state:** `'select log_mode from v$database;' | docker exec -i oracle-mirror-demo sqlplus -s '/ as sysdba'` should return `ARCHIVELOG`.
- **Tables stuck / no changes:** confirm `log_mode = ARCHIVELOG` and table-level supplemental logging (script 02).
- **Connection fails from Fabric:** test with the gateway on the same machine using `localhost:1521/FREEPDB1`; check port 1521 is published (`docker ps`).
- **Disk fills with archive logs:** `docker exec oracle-mirror-demo rm -f /opt/oracle/oradata/archive/*` after the demo, or run `cleanup.ps1`.
- Oracle 23ai Free uses a CDB/PDB layout; archive log mode is set at the CDB root while the data lives in `FREEPDB1`.

## Cleanup
```powershell
.\scripts\cleanup.ps1
```
Delete the mirrored database and the gateway connection in Fabric when finished.
