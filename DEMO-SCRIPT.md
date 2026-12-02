# Customer Demo Script – Oracle Mirroring in Microsoft Fabric (~15 min)

Build the environment first by following [README.md](README.md) (Steps 1–3). Complete this checklist **before** the customer call.

## Pre-demo checklist (30 min before)
- [ ] Docker Desktop running; `docker ps` shows `oracle-mirror-demo` **healthy**
- [ ] Clean state: run `.\scripts\cleanup.ps1` then `.\scripts\setup-oracle.ps1` (Oracle has 10 customers / 5 products / 50 orders)
- [ ] Gateway **Online** (Fabric → Settings → Manage connections and gateways); `Get-Service PBIEgwService` is Running; laptop set to never sleep
- [ ] Mirrored database `oracle_mirror_demo` created with only `DEMO.CUSTOMERS`, `DEMO.PRODUCTS`, `DEMO.ORDERS` and all show **Running**
- [ ] Windows open: Fabric (Monitor replication + SQL analytics endpoint query tab), a PowerShell window in `demos\oracle-mirroring`, optional SQL client connected as `demo`
- [ ] Do a dry run of `run-incremental.ps1`, then reset again so the customer sees the full flow

## Talk track and steps

### 1. Set the scene (2 min)
"Many of your core systems run on Oracle. Mirroring continuously replicates that data into OneLake in Delta format, with no ETL pipelines to build or schedule. Here Oracle runs on my laptop and the on-premises data gateway bridges it to Fabric."

Show the architecture diagram from the README.

### 2. Source database (2 min)
```powershell
'select log_mode from v$database;' | docker exec -i oracle-mirror-demo sqlplus -s '/ as sysdba'
```
Point out: ARCHIVELOG mode and supplemental logging are how changes are captured (LogMiner). A least-privilege sync user, `fabric_mirror`, reads the data.

Show row counts in Oracle:
```powershell
@"
select 'customers' t, count(*) c from demo.customers union all
select 'products', count(*) from demo.products union all
select 'orders', count(*) from demo.orders;
"@ | docker exec -i oracle-mirror-demo sqlplus -s 'demo/"Demo#2026"@//localhost:1521/FREEPDB1'
```
Expect 10 / 5 / 50.

### 3. Mirrored database in Fabric (3 min)
Open `oracle_mirror_demo` → **Monitor replication**. Show the three tables **Running** and the rows replicated. Open the **SQL analytics endpoint** and run:
```sql
SELECT 'customers' t, COUNT(*) c FROM DEMO.CUSTOMERS
UNION ALL SELECT 'products', COUNT(*) FROM DEMO.PRODUCTS
UNION ALL SELECT 'orders', COUNT(*) FROM DEMO.ORDERS;
```
Expect 10 / 5 / 50. Talking point: the initial snapshot is done and the data is queryable in T-SQL, Spark and Power BI without moving it again.

### 4. Live incremental changes (4 min)
Run in the PowerShell window:
```powershell
.\scripts\run-incremental.ps1
```
Tell the customer what happened: 2 new customers, 5 new orders, order status updates, one customer segment change and one deleted order.

Wait 1–5 minutes (talk through value, see below), then refresh **Monitor replication** and re-run the count query. Expect customers **12**, orders **54**.

Show the changed rows:
```sql
SELECT * FROM DEMO.CUSTOMERS ORDER BY 1 DESC;
SELECT TOP 10 * FROM DEMO.ORDERS ORDER BY 1 DESC;
SELECT COUNT(*) FROM DEMO.ORDERS WHERE ORDER_ID = 1;  -- deleted, returns 0
```
Inserts, updates and deletes are all replicated, with no pipeline or schedule.

### 5. Value and close (3 min)
- Near real-time, continuous replication with no ETL to build or maintain
- Data lands in OneLake as Delta, shared across Spark, SQL, Power BI and Fabric IQ/AI
- Free mirroring storage up to a capacity-based limit, and no compute charge for replication (check current Microsoft pricing before quoting)
- Supports Oracle sources on-premises and in other clouds through the gateway

Next steps to offer: a proof of concept on a real Oracle source, sizing the gateway, security review (sync-user privileges, network).

## If something goes wrong
| Symptom | Quick fix |
|---|---|
| Changes not visible after 5 min | Check Monitor replication status, gateway Online, laptop awake, Docker container healthy. Keep talking through value while waiting. |
| Counts differ from the script | Oracle was not reset; run `cleanup.ps1` and `setup-oracle.ps1` before the demo, then recreate or re-sync the mirror |
| `AUDSYS` table shows warnings | Remove it under Configure replication; keep only the 3 DEMO tables |
| `Cannot load managed ODP.NET driver` | See README Step 2b |

## After the demo
Run `.\scripts\cleanup.ps1`, stop and delete the mirrored database, and remove the gateway connection if it was only for the demo.
