/*
==================================================================
Script Purpose:
    This script initializes the 'DataWarehouse' database
    by creating the database and its Medallion Architecture
    schemas (Bronze, Silver, and Gold).

Warning:
    This script drops the existing DataWarehouse database
    and recreates it from scratch.

    All existing data will be permanently deleted.
    Make sure to back up any important data before execution.
==================================================================
*/

USE master;
GO

-- Drop the 'DataWarehouse' database if it exists
IF EXISTS (
    SELECT 1
    FROM sys.databases
    WHERE name = 'DataWarehouse'
)
BEGIN
    ALTER DATABASE DataWarehouse
    SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

    DROP DATABASE DataWarehouse;
END;
GO

-- Create the 'DataWarehouse' database
CREATE DATABASE DataWarehouse;
GO

USE DataWarehouse;
GO

-- Create Schemas
CREATE SCHEMA bronze;
GO

CREATE SCHEMA silver;
GO

CREATE SCHEMA gold;
GO
