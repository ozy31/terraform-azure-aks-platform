-- Make the app's managed identity a contained user of its database, with
-- only the roles it needs. Run as a member of the server's Entra admin group
-- (hack/sql-grant.sh). Idempotent: safe to run on every deployment.
--
-- $(APP_IDENTITY) is the user-assigned identity's name (module output
-- identity.name). FROM EXTERNAL PROVIDER resolves it in Entra ID; no
-- password exists for this user.

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'$(APP_IDENTITY)')
BEGIN
    CREATE USER [$(APP_IDENTITY)] FROM EXTERNAL PROVIDER;
END;

-- Read and write data. No db_owner, no DDL: schema changes run from the
-- migration pipeline with its own identity.
ALTER ROLE db_datareader ADD MEMBER [$(APP_IDENTITY)];
ALTER ROLE db_datawriter ADD MEMBER [$(APP_IDENTITY)];

SELECT dp.name, dp.type_desc, r.name AS role_name
FROM sys.database_principals AS dp
JOIN sys.database_role_members AS m ON m.member_principal_id = dp.principal_id
JOIN sys.database_principals AS r ON r.principal_id = m.role_principal_id
WHERE dp.name = N'$(APP_IDENTITY)';
