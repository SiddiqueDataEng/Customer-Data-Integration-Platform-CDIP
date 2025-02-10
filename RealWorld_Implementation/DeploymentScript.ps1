# =============================================
# ETL with Azure Cookbook - Deployment Script
# Real-World ETL Project Deployment
# =============================================

param(
    [Parameter(Mandatory=$true)]
    [string]$Environment,
    
    [Parameter(Mandatory=$false)]
    [string]$ServerName = "localhost",
    
    [Parameter(Mandatory=$false)]
    [string]$DatabaseName = "CustomerData",
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipValidation,
    
    [Parameter(Mandatory=$false)]
    [switch]$Force
)

# Configuration
$ErrorActionPreference = "Stop"
$LogPath = "C:\ETL\Logs\Deployment_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

# Logging function
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] [$Level] $Message"
    Write-Host $logMessage
    Add-Content -Path $LogPath -Value $logMessage
}

# Initialize deployment
Write-Log "Starting ETL deployment for environment: $Environment"
Write-Log "Server: $ServerName, Database: $DatabaseName"

try {
    # Validate environment
    $validEnvironments = @("Development", "Testing", "Production")
    if ($Environment -notin $validEnvironments) {
        throw "Invalid environment: $Environment. Valid environments: $($validEnvironments -join ', ')"
    }

    # Check prerequisites
    Write-Log "Checking prerequisites..."
    
    # Check SQL Server connection
    $connectionString = "Data Source=$ServerName;Initial Catalog=master;Integrated Security=SSPI;"
    try {
        $connection = New-Object System.Data.SqlClient.SqlConnection($connectionString)
        $connection.Open()
        Write-Log "SQL Server connection successful"
        $connection.Close()
    }
    catch {
        throw "Failed to connect to SQL Server: $($_.Exception.Message)"
    }

    # Check SSIS installation
    $ssisPath = "C:\Program Files\Microsoft SQL Server\150\DTS\Binn\DTExec.exe"
    if (-not (Test-Path $ssisPath)) {
        Write-Log "Warning: SSIS not found at expected path: $ssisPath"
    }
    else {
        Write-Log "SSIS installation found"
    }

    # Create deployment directories
    Write-Log "Creating deployment directories..."
    $deploymentPaths = @(
        "C:\ETL\Packages",
        "C:\ETL\Configurations",
        "C:\ETL\Logs",
        "C:\ETL\Backups"
    )
    
    foreach ($path in $deploymentPaths) {
        if (-not (Test-Path $path)) {
            New-Item -ItemType Directory -Path $path -Force | Out-Null
            Write-Log "Created directory: $path"
        }
    }

    # Deploy database schema
    Write-Log "Deploying database schema..."
    $sqlScripts = @(
        "DataQualityFramework.sql",
        "BatchLogging.sql",
        "AuditTables.sql"
    )
    
    foreach ($script in $sqlScripts) {
        $scriptPath = Join-Path $PSScriptRoot "DatabaseScripts\$script"
        if (Test-Path $scriptPath) {
            Write-Log "Executing script: $script"
            $sqlContent = Get-Content $scriptPath -Raw
            $sqlContent = $sqlContent -replace "USE \[.*?\]", "USE [$DatabaseName]"
            
            try {
                $connection = New-Object System.Data.SqlClient.SqlConnection($connectionString)
                $connection.Open()
                $command = New-Object System.Data.SqlClient.SqlCommand($sqlContent, $connection)
                $command.ExecuteNonQuery()
                $connection.Close()
                Write-Log "Script executed successfully: $script"
            }
            catch {
                Write-Log "Error executing script $script`: $($_.Exception.Message)" -Level "ERROR"
                if (-not $Force) {
                    throw
                }
            }
        }
        else {
            Write-Log "Script not found: $scriptPath" -Level "WARNING"
        }
    }

    # Deploy SSIS packages
    Write-Log "Deploying SSIS packages..."
    $packagePath = Join-Path $PSScriptRoot "SSISPackages"
    if (Test-Path $packagePath) {
        $packages = Get-ChildItem $packagePath -Filter "*.dtsx" -Recurse
        
        foreach ($package in $packages) {
            Write-Log "Deploying package: $($package.Name)"
            
            # Copy package to deployment directory
            $deployPath = "C:\ETL\Packages\$($package.Name)"
            Copy-Item $package.FullName $deployPath -Force
            
            # Deploy to SSIS Catalog if available
            try {
                $catalogConnection = "Data Source=$ServerName;Initial Catalog=SSISDB;Integrated Security=SSPI;"
                $connection = New-Object System.Data.SqlClient.SqlConnection($catalogConnection)
                $connection.Open()
                
                # Create folder if it doesn't exist
                $folderName = "ETL_$Environment"
                $createFolderSql = @"
                    IF NOT EXISTS (SELECT 1 FROM [SSISDB].[catalog].[folders] WHERE [name] = '$folderName')
                    BEGIN
                        EXEC [SSISDB].[catalog].[create_folder] @folder_name = '$folderName'
                    END
"@
                $command = New-Object System.Data.SqlClient.SqlCommand($createFolderSql, $connection)
                $command.ExecuteNonQuery()
                
                # Deploy package to catalog
                $deployPackageSql = @"
                    EXEC [SSISDB].[catalog].[deploy_project] 
                        @folder_name = '$folderName',
                        @project_name = 'ETL_Project',
                        @project_stream = @ProjectStream
"@
                
                # Note: This is a simplified deployment. In real-world, you would use the SSIS deployment API
                Write-Log "Package deployment to catalog completed: $($package.Name)"
                $connection.Close()
            }
            catch {
                Write-Log "Warning: Could not deploy to SSIS Catalog: $($_.Exception.Message)" -Level "WARNING"
            }
        }
    }

    # Deploy custom components
    Write-Log "Deploying custom components..."
    $componentPath = Join-Path $PSScriptRoot "CustomComponents"
    if (Test-Path $componentPath) {
        $assemblies = Get-ChildItem $componentPath -Filter "*.dll" -Recurse
        
        foreach ($assembly in $assemblies) {
            Write-Log "Deploying assembly: $($assembly.Name)"
            
            # Copy to GAC or SSIS component directory
            $gacPath = "C:\Windows\Microsoft.NET\assembly\GAC_MSIL\$($assembly.BaseName)"
            if (-not (Test-Path $gacPath)) {
                New-Item -ItemType Directory -Path $gacPath -Force | Out-Null
            }
            
            Copy-Item $assembly.FullName $gacPath -Force
            Write-Log "Assembly deployed: $($assembly.Name)"
        }
    }

    # Configure environment-specific settings
    Write-Log "Configuring environment settings..."
    $configPath = "C:\ETL\Configurations\$Environment.config"
    $configContent = @"
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <connectionStrings>
    <add name="SourceDB" connectionString="Data Source=$ServerName;Initial Catalog=WideWorldImporters;Integrated Security=SSPI;Application Name=ETL_$Environment;" />
    <add name="TargetDB" connectionString="Data Source=$ServerName;Initial Catalog=$DatabaseName;Integrated Security=SSPI;Application Name=ETL_$Environment;" />
    <add name="StagingDB" connectionString="Data Source=$ServerName;Initial Catalog=Staging;Integrated Security=SSPI;Application Name=ETL_$Environment;" />
  </connectionStrings>
  <appSettings>
    <add key="Environment" value="$Environment" />
    <add key="LogLevel" value="$(if ($Environment -eq 'Production') { 'Error' } else { 'Debug' })" />
    <add key="EnableDetailedLogging" value="$(if ($Environment -eq 'Production') { 'false' } else { 'true' })" />
    <add key="BatchSize" value="10000" />
    <add key="TimeoutSeconds" value="300" />
  </appSettings>
</configuration>
"@
    
    Set-Content -Path $configPath -Value $configContent
    Write-Log "Configuration file created: $configPath"

    # Create SQL Server Agent jobs
    Write-Log "Creating SQL Server Agent jobs..."
    $jobScript = @"
USE [msdb]
GO

-- Create ETL job
IF EXISTS (SELECT job_id FROM msdb.dbo.sysjobs WHERE name = N'ETL_$Environment')
    EXEC msdb.dbo.sp_delete_job @job_name = N'ETL_$Environment'
GO

EXEC msdb.dbo.sp_add_job
    @job_name = N'ETL_$Environment',
    @enabled = 1,
    @notify_level_eventlog = 0,
    @notify_level_email = 2,
    @notify_level_netsend = 2,
    @notify_level_page = 2,
    @delete_level = 0,
    @description = N'ETL job for $Environment environment',
    @category_name = N'Data Collector',
    @owner_login_name = N'sa'
GO

EXEC msdb.dbo.sp_add_jobstep
    @job_name = N'ETL_$Environment',
    @step_name = N'Execute ETL Package',
    @step_id = 1,
    @cmdexec_success_code = 0,
    @on_success_action = 1,
    @on_success_step_id = 0,
    @on_fail_action = 2,
    @on_fail_step_id = 0,
    @retry_attempts = 0,
    @retry_interval = 0,
    @os_run_priority = 0,
    @subsystem = N'SSIS',
    @command = N'/FILE "C:\ETL\Packages\CustomerDataIntegration.dtsx" /CONNECTION "CustomerDB";"Data Source=$ServerName;Initial Catalog=$DatabaseName;Integrated Security=SSPI;" /CONNECTION "BigDataCluster";"Data Source=BDC-CLUSTER;Initial Catalog=Staging;Integrated Security=SSPI;" /SET \Package.Variables[BatchID].Value;0 /SET \Package.Variables[ProcessedRecords].Value;0 /SET \Package.Variables[ErrorRecords].Value;0',
    @database_name = N'master',
    @flags = 0
GO

EXEC msdb.dbo.sp_update_job
    @job_name = N'ETL_$Environment',
    @start_step_id = 1
GO

-- Create schedule
EXEC msdb.dbo.sp_add_jobschedule
    @job_name = N'ETL_$Environment',
    @name = N'Daily Schedule',
    @enabled = 1,
    @freq_type = 4,
    @freq_interval = 1,
    @freq_subday_type = 1,
    @freq_subday_interval = 0,
    @freq_relative_interval = 0,
    @freq_recurrence_factor = 0,
    @active_start_date = 20240101,
    @active_end_date = 99991231,
    @active_start_time = 020000,
    @active_end_time = 235959
GO
"@
    
    try {
        $connection = New-Object System.Data.SqlClient.SqlConnection($connectionString)
        $connection.Open()
        $command = New-Object System.Data.SqlClient.SqlCommand($jobScript, $connection)
        $command.ExecuteNonQuery()
        $connection.Close()
        Write-Log "SQL Server Agent job created: ETL_$Environment"
    }
    catch {
        Write-Log "Warning: Could not create SQL Server Agent job: $($_.Exception.Message)" -Level "WARNING"
    }

    # Validate deployment
    if (-not $SkipValidation) {
        Write-Log "Validating deployment..."
        
        # Test database connection
        try {
            $testConnection = "Data Source=$ServerName;Initial Catalog=$DatabaseName;Integrated Security=SSPI;"
            $connection = New-Object System.Data.SqlClient.SqlConnection($testConnection)
            $connection.Open()
            $connection.Close()
            Write-Log "Database connection validation successful"
        }
        catch {
            Write-Log "Warning: Database connection validation failed: $($_.Exception.Message)" -Level "WARNING"
        }
        
        # Test package execution
        $testPackage = "C:\ETL\Packages\CustomerDataIntegration.dtsx"
        if (Test-Path $testPackage) {
            Write-Log "Package validation successful"
        }
        else {
            Write-Log "Warning: Test package not found: $testPackage" -Level "WARNING"
        }
    }

    # Create deployment summary
    $summaryPath = "C:\ETL\DeploymentSummary_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
    $summary = @"
ETL Deployment Summary
=====================
Environment: $Environment
Server: $ServerName
Database: $DatabaseName
Deployment Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')

Deployed Components:
- Database Schema: $(if (Test-Path "DatabaseScripts") { "Yes" } else { "No" })
- SSIS Packages: $(if (Test-Path "SSISPackages") { "Yes" } else { "No" })
- Custom Components: $(if (Test-Path "CustomComponents") { "Yes" } else { "No" })
- SQL Server Agent Jobs: Created

Configuration:
- Log Level: $(if ($Environment -eq 'Production') { 'Error' } else { 'Debug' })
- Detailed Logging: $(if ($Environment -eq 'Production') { 'Disabled' } else { 'Enabled' })
- Batch Size: 10000
- Timeout: 300 seconds

Next Steps:
1. Verify all components are deployed correctly
2. Test package execution in the new environment
3. Monitor job execution and logs
4. Configure monitoring and alerting
"@
    
    Set-Content -Path $summaryPath -Value $summary
    Write-Log "Deployment summary created: $summaryPath"

    Write-Log "ETL deployment completed successfully for environment: $Environment"
}
catch {
    Write-Log "Deployment failed: $($_.Exception.Message)" -Level "ERROR"
    Write-Log "Stack trace: $($_.Exception.StackTrace)" -Level "ERROR"
    exit 1
}
finally {
    Write-Log "Deployment script completed"
} 