# Safe Banking Transfer (Java JDBC + MySQL)

A small banking-transfer application demonstrating a MySQL stored procedure, JDBC transaction management, `SERIALIZABLE` isolation, rollback on failure, and transfer auditing.

## Requirements

- Java 17+
- Maven 3.8+
- MySQL 8.0+ (InnoDB tables)

## 1. Create the database objects

Open MySQL Workbench or the MySQL command line and execute:

```sql
SOURCE /absolute/path/to/safe-banking-transfer/sql/schema.sql;
```

The script creates the `banking_transfer` database, `accounts` table, `transfer_audit` table, sample accounts (`1001`, `1002`), and the `transfer_funds` stored procedure.

If you execute the SQL manually in Workbench, open `sql/schema.sql` and run the complete script. The `DELIMITER` statements are understood by MySQL Workbench and the MySQL command-line client.

## 2. Configure database credentials

Set these environment variables in the terminal used to run the application:

**Windows PowerShell**
```powershell
$env:DB_URL="jdbc:mysql://localhost:3306/banking_transfer?useSSL=false&serverTimezone=UTC"
$env:DB_USER="root"
$env:DB_PASSWORD="your_mysql_password"
```

**macOS / Linux**
```bash
export DB_URL="jdbc:mysql://localhost:3306/banking_transfer?useSSL=false&serverTimezone=UTC"
export DB_USER="root"
export DB_PASSWORD="your_mysql_password"
```

Do not commit your actual password. `.env.example` is only a template; Java reads the environment variables directly.

## 3. Build and run

From the project root:

```bash
mvn clean package
mvn exec:java -Dexec.mainClass="com.skillpilot.banking.TransferApplication"
```

If you prefer not to use the Maven exec plugin, run the main class from IntelliJ IDEA after importing the project as a Maven project. The MySQL driver is then supplied by Maven.

Example:
- From account: `1001`
- To account: `1002`
- Amount: `250.00`

## 4. Verify the result

Run these queries in MySQL:

```sql
USE banking_transfer;

SELECT * FROM accounts ORDER BY account_id;

SELECT * FROM transfer_audit
ORDER BY audit_id DESC;
```

A successful transfer reduces the source balance, increases the destination balance, and inserts a `SUCCESS` row into `transfer_audit`.

## Implementation mapped to the task

1. **Accounts table:** `sql/schema.sql` creates `accounts` with a non-negative `DECIMAL(15,2)` balance.
2. **Stored procedure:** `transfer_funds` validates the transfer, locks both account rows, checks funds, updates balances, and inserts an audit record. SQL errors are re-raised to the caller.
3. **Java transaction:** `TransferService` sets `Connection.TRANSACTION_SERIALIZABLE`, disables auto-commit, and calls the procedure with a `CallableStatement`.
4. **Commit / rollback:** Java commits only after the procedure succeeds; SQL or runtime failures trigger rollback.
5. **Audit log:** the procedure writes each successful transfer to `transfer_audit` in the same transaction. Therefore, an unsuccessful transfer is rolled back and does not leave a success audit row.

## Important design notes

- The stored procedure deliberately does **not** start, commit, or roll back its own transaction. The Java service owns the transaction boundary.
- The procedure locks account rows in ascending account-ID order to reduce the chance of deadlocks when opposite-direction transfers run concurrently.
- `SERIALIZABLE` is explicitly requested by the Java connection, as required by the task.
- The database uses `DECIMAL`, not floating-point types, for money.
- Credentials are supplied through environment variables and are not stored in source code.

## Suggested manual checks

1. Transfer `250.00` from account `1001` to `1002`; confirm both balances and one audit row change.
2. Attempt a transfer larger than the source balance; confirm the operation fails and neither balance changes.
3. Try the same source and destination account; confirm validation rejects it.
4. Try zero or a negative amount; confirm validation rejects it.
5. Check that the JDBC service sets the transaction isolation to `SERIALIZABLE` before beginning the transaction.

## Repository contents

```text
safe-banking-transfer/
├── .env.example
├── .gitignore
├── pom.xml
├── README.md
├── sql/
│   └── schema.sql
└── src/
    └── main/
        └── java/
            └── com/skillpilot/banking/
                ├── DatabaseConnection.java
                ├── TransferApplication.java
                └── TransferService.java
```
