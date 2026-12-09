# SQL Data Warehouse Project

Building a modern data warehouse with SQL Server, including ETL processes, data modeling, and analytics using the **Medallion Architecture** (Bronze, Silver, and Gold layers).

---

## 🏗️ Data Architecture

The data architecture follows the Medallion Architecture pattern:
- **Bronze Layer:** Stores raw data as-is from source systems (CRM and ERP CSV files).
- **Silver Layer:** Performs data cleansing, standardization, normalization, and enrichment.
- **Gold Layer:** Houses business-ready Star Schema views (Dimensions & Facts) optimized for reporting and analytics.

![Data Architecture](docs/Data%20Architecture.drawio.png)

---

## 🔄 Data Flow & Integration

- **Data Flow Diagram:** Illustrates the end-to-end movement of data from raw CSV sources through staging/cleansing into analytical models.
  ![Data Flow Diagram](docs/Data%20Flow%20Diagram.drawio.png)

- **Integration Model:** Shows how CRM and ERP entities relate and integrate across keys.
  ![Integration Model](docs/Integration%20Model.drawio.png)

---

## ⭐ Sales Data Mart (Star Schema)

The Gold layer exposes a Star Schema centered around `gold.fact_sales` linked to `gold.dim_customers` and `gold.dim_products`:

![Sales Data Mart](docs/Sales%20Data%20Mart.drawio.png)

---

## 📂 Repository Structure

```text
sql-data-warehouse-project/
├── datasets/                   # Raw CSV source files (CRM & ERP)
│   ├── source_crm/
│   └── source_erp/
├── docs/                       # Architecture diagrams and data models (.drawio.png)
├── scripts/
│   ├── init_database.sql       # Creates the DataWarehouse DB and schemas
│   ├── bronze/                 # DDL and stored procedures for raw data ingestion
│   ├── silver/                 # DDL and stored procedures for data cleansing & transformation
│   └── gold/                   # DDL views for dimensions and fact tables
└── tests/                      # Data quality and integrity validation scripts
    ├── quality_checks_silver.sql
    └── quality_checks_gold.sql

🚀 How to Run
1. Initialize Database & Schemas: Run scripts/init_database.sql in SQL Server.

2. Create & Load Bronze Layer: Execute the DDL script in scripts/bronze/ and run the Bronze load stored procedure (update the CSV file paths to match your local datasets/ directory).

3. Create & Load Silver Layer: Execute the DDL script in scripts/silver/ and run the Silver load stored procedure.

4. Create Gold Views: Run scripts/gold/ddl_gold.sql to build the analytical Star Schema views.

5. Run Quality Checks: Execute the validation queries in tests/ to verify data integrity across Silver and Gold layers.
