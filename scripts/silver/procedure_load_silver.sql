/*
===============================================================================
Stored Procedure: silver.load_silver
===============================================================================
Script Purpose:
    This stored procedure transforms and loads data from the Bronze Layer
    into the Silver Layer of the Data Warehouse.

    It performs the following operations:
    - Truncates existing data from Silver tables before loading.
    - Cleans and standardizes customer, product, sales, and ERP data.
    - Removes duplicate customer records and handles NULL values.
    - Validates and transforms dates, IDs, and numerical values.
    - Standardizes categorical values such as gender, marital status,
      product lines, and country names.
    - Tracks the loading duration for each table and the entire batch.
    - Handles loading errors using TRY...CATCH.

Parameters:
    None.

Usage Example:
    EXEC silver.load_silver;

Important Notes:
    - This procedure performs a full reload, not an incremental load.
    - Existing data in the Silver tables will be deleted before each load.
    - Source data is extracted from the Bronze Layer.
    - Data transformations are applied during the loading process.

===============================================================================
*/

USE DataWarehouse;
GO

CREATE OR ALTER PROCEDURE silver.load_silver AS
BEGIN
    DECLARE @batch_start_time DATETIME, @batch_end_time DATETIME;
	DECLARE @start_time DATETIME, @end_time DATETIME;
    BEGIN TRY
        SET @batch_start_time = GETDATE();
		    PRINT '==================================================';
		    PRINT 'Loading Silver Layer';
		    PRINT '==================================================';

		    PRINT '--------------------------------------------------';
		    PRINT 'Loading CRM Tables';
		    PRINT '--------------------------------------------------';

        -- Table crm_cust_info
        SET @start_time = GETDATE();
        PRINT 'Truncating Table: crm_cust_info';
        TRUNCATE TABLE silver.crm_cust_info;
        PRINT 'Inserting Data Into Table: crm_cust_info';
        INSERT INTO silver.crm_cust_info (
            cst_id,
            cst_key,
            cst_firstname,
            cst_lastname,
            cst_marital_status,
            cst_gndr,
            cst_create_date
        )
        SELECT
            cst_id,
            cst_key,
            TRIM(cst_firstname) AS cst_firstname, -- Remove unwanted spaces
            TRIM(cst_lastname) AS cst_lastname,   -- Remove unwanted spaces
            CASE
                WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
                WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
                ELSE 'n/a'
            END AS cst_marital_status, -- Standardize marital status values
            CASE
                WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
                WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
                ELSE 'n/a'
            END AS cst_gndr, -- Standardize gender values
            cst_create_date
        FROM (
            SELECT
                *,
                ROW_NUMBER() OVER (
                    PARTITION BY cst_id
                    ORDER BY cst_create_date DESC
                ) AS flag_last -- Rank records to identify the latest customer record
            FROM bronze.crm_cust_info
            WHERE cst_id IS NOT NULL -- Exclude NULL primary keys
        ) t
        WHERE flag_last = 1; -- Keep only the latest record
        SET @end_time = GETDATE();
	    PRINT 'Load Duration: ' + CAST(DATEDIFF(second, @start_time, @end_time) AS NVARCHAR) + ' seconds';
	    PRINT '-----------------------------------'


        -- Table crm_prd_info
        SET @start_time = GETDATE();
        PRINT 'Truncating Table: crm_prd_info';
        TRUNCATE TABLE silver.crm_prd_info;
        PRINT 'Inserting Data Into Table: crm_prd_info';
        INSERT INTO silver.crm_prd_info(
            prd_id,
            cat_id,     
            prd_key,		 
            prd_nm,
            prd_cost,	 
            prd_line,	 
            prd_start_dt,
            prd_end_dt	 
        )
        SELECT 
            prd_id,
            REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id, -- Extract and standardize the category ID.
            SUBSTRING(prd_key, 7, LEN(prd_key)) AS prd_key, -- Extract the product key without the category prefix.
            TRIM(prd_nm) AS prd_nm, -- Remove unwanted leading and trailing spaces.
            ISNULL(prd_cost, 0) AS prd_cost, -- Replace NULL product costs with 0.
            CASE UPPER(TRIM(prd_line))
                WHEN 'M' THEN 'Mountain'
                WHEN 'R' THEN 'Road'
                WHEN 'S' THEN 'Other Sales'
                WHEN 'T' THEN 'Touring'
                ELSE 'n/a' 
            END AS prd_line, -- Standardize product line values.
            CAST(prd_start_dt AS DATE) AS prd_start_dt, -- Remove the time portion from the start date.
            CAST(LEAD(prd_start_dt) OVER (PARTITION BY prd_key ORDER BY prd_start_dt) - 1 AS DATE) AS prd_end_dt -- Set end date to one day before the next product record.
        FROM bronze.crm_prd_info;
        SET @end_time = GETDATE();
	    PRINT 'Load Duration: ' + CAST(DATEDIFF(second, @start_time, @end_time) AS NVARCHAR) + ' seconds';
	    PRINT '-----------------------------------'


        -- Table crm_sales_details
        SET @start_time = GETDATE();
        PRINT 'Truncating Table: crm_sales_details';
        TRUNCATE TABLE silver.crm_sales_details;
        PRINT 'Inserting Data Into Table: crm_sales_details';
        INSERT INTO silver.crm_sales_details (
	        sls_ord_num,
	        sls_prd_key,
	        sls_cust_id,
	        sls_order_dt,
	        sls_ship_dt	,
	        sls_due_dt,
	        sls_sales,
	        sls_quantity,
	        sls_price
        )

        SELECT 
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            CASE 
                WHEN sls_order_dt = 0 OR LEN(sls_order_dt) != 8 THEN NULL 
                ELSE CAST(CAST(sls_order_dt AS VARCHAR) AS DATE)
            END AS sls_order_dt, -- Validate and convert order date into DATE format.

            CASE 
                WHEN sls_ship_dt = 0 OR LEN(sls_ship_dt) != 8 THEN NULL 
                ELSE CAST(CAST(sls_ship_dt AS VARCHAR) AS DATE)
            END AS sls_ship_dt, -- Validate and convert shipping date into DATE format.

            CASE 
                WHEN sls_due_dt = 0 OR LEN(sls_due_dt) != 8 THEN NULL 
                ELSE CAST(CAST(sls_due_dt AS VARCHAR) AS DATE)
            END AS sls_due_dt, -- Validate and convert due date into DATE format.

            CASE 
                WHEN sls_sales != sls_quantity * ABS(sls_price) 
                     OR sls_sales IS NULL OR sls_sales <= 0
                    THEN ABS(sls_quantity) * ABS(sls_price)
                ELSE sls_sales
            END AS sls_sales, -- Recalculate sales amount when values are NULL, invalid, or inconsistent.

            ABS(sls_quantity) AS sls_quantity, -- Ensure quantity is always positive.

            CASE
                WHEN sls_price IS NULL OR sls_price <= 0
                    THEN ABS(sls_sales) / NULLIF(ABS(sls_quantity), 0)
                ELSE sls_price
            END AS sls_price -- Recalculate price when missing or invalid, avoiding division by zero.

        FROM bronze.crm_sales_details;
        SET @end_time = GETDATE();
	    PRINT 'Load Duration: ' + CAST(DATEDIFF(second, @start_time, @end_time) AS NVARCHAR) + ' seconds';
	    PRINT '-----------------------------------'


            PRINT '--------------------------------------------------';
		    PRINT 'Loading ERP Tables';
		    PRINT '--------------------------------------------------';

        -- Table erp_cust_az12 
        SET @start_time = GETDATE();
        PRINT 'Truncating Table: erp_cust_az12';
        TRUNCATE TABLE silver.erp_cust_az12;
        PRINT 'Inserting Data Into Table: erp_cust_az12';
        INSERT INTO silver.erp_cust_az12
        (cid, bdate, gen)
        SELECT 
            CASE
                WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid, 4, LEN(cid)) 
                ELSE cid
            END AS cid, -- Remove the NAS prefix from customer IDs when present.

            CASE 
                WHEN bdate > GETDATE() OR bdate < '1900-01-01' THEN NULL
                ELSE bdate
            END AS bdate, -- Replace invalid birth dates with NULL.

            CASE
                WHEN UPPER(TRIM(gen)) IN ('F', 'Female') THEN 'Female'
                WHEN UPPER(TRIM(gen)) IN ('M', 'Male') THEN 'Male'
                ELSE 'n/a'
            END AS gen -- Standardize gender values and handle unknown values.

        FROM bronze.erp_cust_az12;
        SET @end_time = GETDATE();
	    PRINT 'Load Duration: ' + CAST(DATEDIFF(second, @start_time, @end_time) AS NVARCHAR) + ' seconds';
	    PRINT '-----------------------------------'

        -- Table erp_loc_a101
        SET @start_time = GETDATE();
        PRINT 'Truncating Table: erp_loc_a101';
        TRUNCATE TABLE silver.erp_loc_a101;
        PRINT 'Inserting Data Into Table: erp_loc_a101';
        INSERT INTO silver.erp_loc_a101 
        (cid, cntry)
        SELECT 
            REPLACE(cid, '-', '') AS cid, -- Remove hyphens from customer IDs.

            CASE
                WHEN UPPER(TRIM(cntry)) = 'DE' THEN 'Germany'
                WHEN UPPER(TRIM(cntry)) IN ('USA', 'US') THEN 'United States'
                WHEN cntry IS NULL OR TRIM(cntry) = '' THEN 'n/a'
                ELSE TRIM(cntry)
            END AS cntry -- Standardize country names and handle NULL or empty values.

        FROM bronze.erp_loc_a101;
        SET @end_time = GETDATE();
	    PRINT 'Load Duration: ' + CAST(DATEDIFF(second, @start_time, @end_time) AS NVARCHAR) + ' seconds';
	    PRINT '-----------------------------------'


        -- Table erp_px_cat_g1v2 
        SET @start_time = GETDATE();
        PRINT 'Truncating Table: erp_px_cat_g1v2';
        TRUNCATE TABLE silver.erp_px_cat_g1v2;
        PRINT 'Inserting Data Into Table: erp_px_cat_g1v2';
        INSERT INTO silver.erp_px_cat_g1v2
        (id, cat, subcat, maintenance)
        SELECT  
	        id,
	        cat,
	        subcat,
	        maintenance
        FROM bronze.erp_px_cat_g1v2;
        SET @end_time = GETDATE();
	    PRINT 'Load Duration: ' + CAST(DATEDIFF(second, @start_time, @end_time) AS NVARCHAR) + ' seconds';
	    PRINT '-----------------------------------'
    
        SET @batch_end_time = GETDATE()

        PRINT '==================================================';
	    PRINT 'Loading Silver Layer Is Completed';
	    PRINT 'Total Load Duration: ' + CAST(DATEDIFF(second, @batch_start_time, @batch_end_time) AS NVARCHAR) + ' seconds';
	    PRINT '==================================================';
    END TRY
    BEGIN CATCH
        PRINT '==================================================';
		PRINT 'ERROR OCCURED DURING LOADING SILVER LAYER';
		PRINT 'ERROR MESSAGE: ' + ERROR_MESSAGE();
		PRINT 'ERROR NUMBER: ' + CAST(ERROR_NUMBER() AS NVARCHAR);
		PRINT 'ERROR STATE: ' + CAST(ERROR_STATE() AS NVARCHAR);
		PRINT '==================================================';
    END CATCH
END 

