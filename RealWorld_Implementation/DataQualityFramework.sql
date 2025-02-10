-- =============================================
-- Customer Data Integration Platform
-- Data Quality Framework
-- =============================================

USE [CustomerData];
GO

-- Create data quality tables
CREATE TABLE dbo.DataQualityLog (
    LogID int IDENTITY(1,1) PRIMARY KEY,
    BatchID int NOT NULL,
    TableName nvarchar(128) NOT NULL,
    ValidationType nvarchar(50) NOT NULL,
    RecordCount int NOT NULL,
    ErrorCount int NOT NULL,
    ValidationDate datetime2(7) NOT NULL DEFAULT GETDATE(),
    ErrorDetails nvarchar(max) NULL
);
GO

CREATE TABLE dbo.CustomerValidationRules (
    RuleID int IDENTITY(1,1) PRIMARY KEY,
    RuleName nvarchar(100) NOT NULL,
    RuleDescription nvarchar(500) NULL,
    RuleType nvarchar(50) NOT NULL, -- Email, Format, Business, etc.
    RuleExpression nvarchar(1000) NOT NULL,
    IsActive bit NOT NULL DEFAULT 1,
    CreatedDate datetime2(7) NOT NULL DEFAULT GETDATE()
);
GO

-- Insert default validation rules
INSERT INTO dbo.CustomerValidationRules (RuleName, RuleDescription, RuleType, RuleExpression) VALUES
('Email Format', 'Validates email address format', 'Email', '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'),
('First Name Required', 'First name cannot be null or empty', 'Business', 'LEN(TRIM(FirstName)) > 0'),
('Last Name Required', 'Last name cannot be null or empty', 'Business', 'LEN(TRIM(LastName)) > 0'),
('Email Required', 'Email address cannot be null or empty', 'Business', 'LEN(TRIM(EmailAddress)) > 0'),
('No Special Characters in Names', 'Names should not contain special characters', 'Format', 'FirstName NOT LIKE ''%[^a-zA-Z\s]%'' AND LastName NOT LIKE ''%[^a-zA-Z\s]%''');
GO

-- =============================================
-- Data Quality Validation Stored Procedures
-- =============================================

CREATE PROCEDURE dbo.ValidateCustomerData
    @BatchID int,
    @TableName nvarchar(128) = 'dbo.Customers'
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @ErrorMessage nvarchar(max) = '';
    DECLARE @RecordCount int = 0;
    DECLARE @ErrorCount int = 0;
    
    BEGIN TRY
        -- Count total records
        SET @RecordCount = (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID);
        
        -- Validate email format
        SET @ErrorCount = (SELECT COUNT(*) 
                          FROM dbo.Customers 
                          WHERE BatchID = @BatchID 
                          AND EmailAddress NOT LIKE '%_@__%.__%');
        
        IF @ErrorCount > 0
        BEGIN
            SET @ErrorMessage = @ErrorMessage + 'Invalid email format: ' + CAST(@ErrorCount AS nvarchar(10)) + ' records; ';
        END
        
        -- Validate required fields
        SET @ErrorCount = (SELECT COUNT(*) 
                          FROM dbo.Customers 
                          WHERE BatchID = @BatchID 
                          AND (FirstName IS NULL OR LEN(TRIM(FirstName)) = 0 
                               OR LastName IS NULL OR LEN(TRIM(LastName)) = 0
                               OR EmailAddress IS NULL OR LEN(TRIM(EmailAddress)) = 0));
        
        IF @ErrorCount > 0
        BEGIN
            SET @ErrorMessage = @ErrorMessage + 'Missing required fields: ' + CAST(@ErrorCount AS nvarchar(10)) + ' records; ';
        END
        
        -- Check for duplicates
        SET @ErrorCount = (SELECT COUNT(*) 
                          FROM (SELECT EmailAddress, COUNT(*) as cnt 
                                FROM dbo.Customers 
                                WHERE BatchID = @BatchID 
                                GROUP BY EmailAddress 
                                HAVING COUNT(*) > 1) AS duplicates);
        
        IF @ErrorCount > 0
        BEGIN
            SET @ErrorMessage = @ErrorMessage + 'Duplicate email addresses: ' + CAST(@ErrorCount AS nvarchar(10)) + ' records; ';
        END
        
        -- Log validation results
        INSERT INTO dbo.DataQualityLog (BatchID, TableName, ValidationType, RecordCount, ErrorCount, ErrorDetails)
        VALUES (@BatchID, @TableName, 'Comprehensive', @RecordCount, 
                (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID AND IsValid = 0), 
                @ErrorMessage);
        
        -- Return validation summary
        SELECT 
            @RecordCount as TotalRecords,
            (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID AND IsValid = 1) as ValidRecords,
            (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID AND IsValid = 0) as InvalidRecords,
            @ErrorMessage as ValidationErrors;
            
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.DataQualityLog (BatchID, TableName, ValidationType, RecordCount, ErrorCount, ErrorDetails)
        VALUES (@BatchID, @TableName, 'Error', 0, 0, ERROR_MESSAGE());
        
        THROW;
    END CATCH
END;
GO

-- =============================================
-- Customer Data Processing Stored Procedures
-- =============================================

CREATE PROCEDURE dbo.ProcessCustomerData
    @SourceTable nvarchar(128) = 'dbo.UnknownPeople',
    @BatchID int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRANSACTION;
    
    BEGIN TRY
        -- Generate new batch ID
        SET @BatchID = NEXT VALUE FOR dbo.BatchIDSequence;
        
        -- Insert new customers with validation
        INSERT INTO dbo.Customers (FirstName, LastName, EmailAddress, BatchID, IsValid, CreatedDate)
        SELECT 
            FirstName,
            LastName,
            EmailAddress,
            @BatchID,
            CASE 
                WHEN EmailAddress LIKE '%_@__%.__%' 
                     AND LEN(TRIM(FirstName)) > 0 
                     AND LEN(TRIM(LastName)) > 0 
                     AND LEN(TRIM(EmailAddress)) > 0
                THEN 1 
                ELSE 0 
            END,
            GETDATE()
        FROM dbo.UnknownPeople;
        
        -- Validate the data
        EXEC dbo.ValidateCustomerData @BatchID = @BatchID;
        
        -- Update batch log
        UPDATE dbo.BatchLog 
        SET ProcessedRecords = (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID),
            ErrorRecords = (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID AND IsValid = 0),
            Status = 'Completed',
            EndTime = GETDATE()
        WHERE BatchID = @BatchID;
        
        COMMIT TRANSACTION;
        
        -- Return processing summary
        SELECT 
            @BatchID as BatchID,
            (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID) as TotalRecords,
            (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID AND IsValid = 1) as ValidRecords,
            (SELECT COUNT(*) FROM dbo.Customers WHERE BatchID = @BatchID AND IsValid = 0) as InvalidRecords;
            
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        
        UPDATE dbo.BatchLog 
        SET Status = 'Failed',
            ErrorMessage = ERROR_MESSAGE(),
            EndTime = GETDATE()
        WHERE BatchID = @BatchID;
        
        THROW;
    END CATCH
END;
GO

-- =============================================
-- Monitoring and Reporting Stored Procedures
-- =============================================

CREATE PROCEDURE dbo.GetDataQualityReport
    @StartDate datetime2(7) = NULL,
    @EndDate datetime2(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    IF @StartDate IS NULL SET @StartDate = DATEADD(day, -30, GETDATE());
    IF @EndDate IS NULL SET @EndDate = GETDATE();
    
    -- Data quality summary
    SELECT 
        CAST(ValidationDate AS DATE) as ValidationDate,
        COUNT(*) as ValidationRuns,
        SUM(RecordCount) as TotalRecords,
        SUM(ErrorCount) as TotalErrors,
        AVG(CAST(ErrorCount AS FLOAT) / NULLIF(RecordCount, 0)) * 100 as ErrorRate
    FROM dbo.DataQualityLog
    WHERE ValidationDate BETWEEN @StartDate AND @EndDate
    GROUP BY CAST(ValidationDate AS DATE)
    ORDER BY ValidationDate DESC;
    
    -- Recent validation errors
    SELECT TOP 20
        LogID,
        BatchID,
        TableName,
        ValidationType,
        RecordCount,
        ErrorCount,
        ValidationDate,
        ErrorDetails
    FROM dbo.DataQualityLog
    WHERE ValidationDate BETWEEN @StartDate AND @EndDate
        AND ErrorCount > 0
    ORDER BY ValidationDate DESC;
END;
GO

-- =============================================
-- Utility Functions
-- =============================================

CREATE FUNCTION dbo.IsValidEmail(@Email nvarchar(256))
RETURNS bit
AS
BEGIN
    DECLARE @IsValid bit = 0;
    
    IF @Email LIKE '%_@__%.__%' 
       AND LEN(TRIM(@Email)) > 0
       AND @Email NOT LIKE '%[^a-zA-Z0-9._%+-@]%'
    BEGIN
        SET @IsValid = 1;
    END
    
    RETURN @IsValid;
END;
GO

-- =============================================
-- Indexes for Performance
-- =============================================

CREATE INDEX IX_Customers_BatchID ON dbo.Customers(BatchID);
CREATE INDEX IX_Customers_EmailAddress ON dbo.Customers(EmailAddress);
CREATE INDEX IX_Customers_IsValid ON dbo.Customers(IsValid);
CREATE INDEX IX_DataQualityLog_ValidationDate ON dbo.DataQualityLog(ValidationDate);
CREATE INDEX IX_DataQualityLog_BatchID ON dbo.DataQualityLog(BatchID);

-- =============================================
-- End of Data Quality Framework
-- ============================================= 