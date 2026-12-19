/* ============================================================================
   129 · RRHH: datos laborales del empleado, calendario de ausencias, resumen de asistencia
   - app.tbEmpleadosLaboral (1 fila por empleado): fecha de ingreso real, tipo de contrato,
     salario base, contacto de emergencia y cuenta bancaria. No toca app.tbEmpleados.
   - El salario y la cuenta bancaria solo se devuelven con @VerSalario = 1 (la API lo pone en 1
     solo si el usuario tiene la pantalla "Ver datos salariales de empleados").
   Idempotente.
   ============================================================================ */
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID('app.tbEmpleadosLaboral') IS NULL
BEGIN
    CREATE TABLE app.tbEmpleadosLaboral
    (
        Emp_Id                     INT           NOT NULL CONSTRAINT PK_tbEmpleadosLaboral PRIMARY KEY,
        Lab_FechaIngreso           DATE          NULL,
        Lab_TipoContrato           VARCHAR(30)   NULL,
        Lab_SalarioBase            DECIMAL(12,2) NULL,
        Lab_ContactoNombre         NVARCHAR(100) NULL,
        Lab_ContactoParentesco     NVARCHAR(40)  NULL,
        Lab_ContactoTelefono       VARCHAR(20)   NULL,
        Lab_Banco                  NVARCHAR(60)  NULL,
        Lab_TipoCuenta             VARCHAR(20)   NULL,
        Lab_NumeroCuenta           VARCHAR(30)   NULL,
        Lab_UsuarioModifica        INT           NULL,
        Lab_FechaModifica          DATETIME      NOT NULL CONSTRAINT DF_tbEmpleadosLaboral_Fecha DEFAULT GETDATE(),
        CONSTRAINT FK_tbEmpleadosLaboral_Emp FOREIGN KEY (Emp_Id) REFERENCES app.tbEmpleados(Emp_Id)
    );
END
GO

/* ───────────── Leer ───────────── */
CREATE OR ALTER PROCEDURE app.PR_Empleados_Laboral_Find
    @Emp_Id     INT,
    @VerSalario BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        e.Emp_Id,
        e.Emp_Codigo,
        FechaIngreso       = ISNULL(l.Lab_FechaIngreso, CAST(p.Per_FechaRegistra AS DATE)),
        IngresoEsEstimado  = CAST(CASE WHEN l.Lab_FechaIngreso IS NULL THEN 1 ELSE 0 END AS BIT),
        TipoContrato       = l.Lab_TipoContrato,
        SalarioBase        = CASE WHEN @VerSalario = 1 THEN l.Lab_SalarioBase ELSE NULL END,
        ContactoNombre     = l.Lab_ContactoNombre,
        ContactoParentesco = l.Lab_ContactoParentesco,
        ContactoTelefono   = l.Lab_ContactoTelefono,
        Banco              = CASE WHEN @VerSalario = 1 THEN l.Lab_Banco ELSE NULL END,
        TipoCuenta         = CASE WHEN @VerSalario = 1 THEN l.Lab_TipoCuenta ELSE NULL END,
        NumeroCuenta       = CASE WHEN @VerSalario = 1 THEN l.Lab_NumeroCuenta ELSE NULL END,
        VerSalario         = @VerSalario,
        Antiguedad         = CASE
            WHEN ISNULL(l.Lab_FechaIngreso, CAST(p.Per_FechaRegistra AS DATE)) > CAST(GETDATE() AS DATE) THEN N'Aún no ingresa'
            ELSE CONCAT(
                 DATEDIFF(YEAR,  ISNULL(l.Lab_FechaIngreso, p.Per_FechaRegistra), GETDATE())
                   - CASE WHEN DATEADD(YEAR, DATEDIFF(YEAR, ISNULL(l.Lab_FechaIngreso, p.Per_FechaRegistra), GETDATE()), ISNULL(l.Lab_FechaIngreso, p.Per_FechaRegistra)) > GETDATE() THEN 1 ELSE 0 END,
                 N' año(s)') END
    FROM app.tbEmpleados e
    INNER JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
    LEFT  JOIN app.tbEmpleadosLaboral l ON l.Emp_Id = e.Emp_Id
    WHERE e.Emp_Id = @Emp_Id;
END
GO

/* ───────────── Guardar (por Emp_Id, o por código si es un alta recién hecha) ───────────── */
CREATE OR ALTER PROCEDURE app.PR_Empleados_Laboral_Save
    @Emp_Id             INT = 0,
    @Emp_Codigo         VARCHAR(50) = NULL,
    @FechaIngreso       DATE = NULL,
    @TipoContrato       VARCHAR(30) = NULL,
    @SalarioBase        DECIMAL(12,2) = NULL,
    @ContactoNombre     NVARCHAR(100) = NULL,
    @ContactoParentesco NVARCHAR(40) = NULL,
    @ContactoTelefono   VARCHAR(20) = NULL,
    @Banco              NVARCHAR(60) = NULL,
    @TipoCuenta         VARCHAR(20) = NULL,
    @NumeroCuenta       VARCHAR(30) = NULL,
    @EditaSalario       BIT = 0,
    @Usuario            INT
AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL(@Emp_Id, 0) = 0 AND @Emp_Codigo IS NOT NULL
        SELECT TOP 1 @Emp_Id = e.Emp_Id FROM app.tbEmpleados e
        INNER JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id AND p.Per_EsEliminado = 0
        WHERE e.Emp_Codigo = @Emp_Codigo ORDER BY e.Emp_Id DESC;

    IF ISNULL(@Emp_Id, 0) = 0 OR NOT EXISTS (SELECT 1 FROM app.tbEmpleados WHERE Emp_Id = @Emp_Id)
    BEGIN
        SELECT CAST(0 AS BIT) AS Ok, CAST(0 AS INT) AS Emp_Id, N'No se encontró el empleado.' AS Mensaje;
        RETURN;
    END
    IF @FechaIngreso IS NOT NULL AND @FechaIngreso > DATEADD(YEAR, 1, GETDATE())
    BEGIN
        SELECT CAST(0 AS BIT) AS Ok, @Emp_Id AS Emp_Id, N'La fecha de ingreso no es válida.' AS Mensaje;
        RETURN;
    END
    IF @SalarioBase IS NOT NULL AND (@SalarioBase < 0 OR @SalarioBase > 9999999)
    BEGIN
        SELECT CAST(0 AS BIT) AS Ok, @Emp_Id AS Emp_Id, N'El salario no es válido.' AS Mensaje;
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM app.tbEmpleadosLaboral WHERE Emp_Id = @Emp_Id)
        INSERT INTO app.tbEmpleadosLaboral (Emp_Id, Lab_UsuarioModifica) VALUES (@Emp_Id, @Usuario);

    -- Sin permiso salarial, salario y cuenta bancaria quedan como estaban.
    UPDATE app.tbEmpleadosLaboral SET
        Lab_FechaIngreso       = @FechaIngreso,
        Lab_TipoContrato       = NULLIF(LTRIM(RTRIM(@TipoContrato)), ''),
        Lab_ContactoNombre     = NULLIF(LTRIM(RTRIM(@ContactoNombre)), ''),
        Lab_ContactoParentesco = NULLIF(LTRIM(RTRIM(@ContactoParentesco)), ''),
        Lab_ContactoTelefono   = NULLIF(LTRIM(RTRIM(@ContactoTelefono)), ''),
        Lab_SalarioBase        = CASE WHEN @EditaSalario = 1 THEN @SalarioBase ELSE Lab_SalarioBase END,
        Lab_Banco              = CASE WHEN @EditaSalario = 1 THEN NULLIF(LTRIM(RTRIM(@Banco)), '') ELSE Lab_Banco END,
        Lab_TipoCuenta         = CASE WHEN @EditaSalario = 1 THEN NULLIF(LTRIM(RTRIM(@TipoCuenta)), '') ELSE Lab_TipoCuenta END,
        Lab_NumeroCuenta       = CASE WHEN @EditaSalario = 1 THEN NULLIF(LTRIM(RTRIM(@NumeroCuenta)), '') ELSE Lab_NumeroCuenta END,
        Lab_UsuarioModifica    = @Usuario,
        Lab_FechaModifica      = GETDATE()
    WHERE Emp_Id = @Emp_Id;

    SELECT CAST(1 AS BIT) AS Ok, @Emp_Id AS Emp_Id, CAST(NULL AS NVARCHAR(200)) AS Mensaje;
END
GO

/* ───────────── Calendario de ausencias (vacaciones y permisos aprobados del mes) ───────────── */
CREATE OR ALTER PROCEDURE app.PR_Rrhh_Ausencias
    @Anio   INT,
    @Mes    INT,
    @Car_Id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Ini DATE = DATEFROMPARTS(@Anio, @Mes, 1);
    DECLARE @Fin DATE = EOMONTH(@Ini);
    SELECT
        v.Vac_Id, v.Emp_Id, e.Emp_Codigo,
        Nombre = LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))),
        e.Car_Id, c.Car_Descripcion,
        v.Vac_Tipo, v.Vac_FechaInicio, v.Vac_FechaFin, v.Vac_DiasTotal, v.Vac_Motivo
    FROM app.tbVacaciones v
    INNER JOIN app.tbEmpleados e ON e.Emp_Id = v.Emp_Id
    INNER JOIN app.tbPersonas  p ON p.Per_Id = e.Per_Id AND p.Per_EsEliminado = 0
    INNER JOIN app.tbCargos    c ON c.Car_Id = e.Car_Id
    WHERE v.Vac_EsEliminado = 0 AND v.Vac_Estado = 'A'
      AND v.Vac_FechaInicio <= @Fin AND v.Vac_FechaFin >= @Ini
      AND (@Car_Id IS NULL OR e.Car_Id = @Car_Id)
    ORDER BY v.Vac_FechaInicio, p.Per_ApellidoPaterno;
END
GO

/* ───────────── Datos de una solicitud (para avisar por correo al decidirla) ───────────── */
CREATE OR ALTER PROCEDURE app.PR_Rrhh_VacacionDatos
    @Vac_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT v.Vac_Id, v.Emp_Id, v.Vac_Tipo, v.Vac_FechaInicio, v.Vac_FechaFin, v.Vac_Estado, v.Vac_Motivo,
           Nombre = LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))),
           Correo = NULLIF(LTRIM(RTRIM(p.Per_CorreoElectronico)), '')
    FROM app.tbVacaciones v
    INNER JOIN app.tbEmpleados e ON e.Emp_Id = v.Emp_Id
    INNER JOIN app.tbPersonas  p ON p.Per_Id = e.Per_Id
    WHERE v.Vac_Id = @Vac_Id AND v.Vac_EsEliminado = 0;
END
GO

/* ───────────── Resumen de asistencia por empleado y mes ─────────────
   % de asistencia = (Presente + Tardanza) / (Presente + Tardanza + Ausente). Los permisos no cuentan
   en contra (están justificados) y los feriados no cuentan. */
CREATE OR ALTER PROCEDURE app.PR_Rrhh_AsistenciaResumen
    @Anio   INT,
    @Car_Id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        a.Emp_Id, e.Emp_Codigo,
        Nombre = LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))),
        e.Car_Id, c.Car_Descripcion,
        Mes = MONTH(a.AsiEmp_Fecha),
        Presente = SUM(CASE WHEN a.AsiEmp_Tipo = 'Presente' THEN 1 ELSE 0 END),
        Tardanza = SUM(CASE WHEN a.AsiEmp_Tipo = 'Tardanza' THEN 1 ELSE 0 END),
        Ausente  = SUM(CASE WHEN a.AsiEmp_Tipo = 'Ausente'  THEN 1 ELSE 0 END),
        Permiso  = SUM(CASE WHEN a.AsiEmp_Tipo = 'Permiso'  THEN 1 ELSE 0 END)
    FROM app.tbAsistenciaEmpleados a
    INNER JOIN app.tbEmpleados e ON e.Emp_Id = a.Emp_Id
    INNER JOIN app.tbPersonas  p ON p.Per_Id = e.Per_Id AND p.Per_EsEliminado = 0
    INNER JOIN app.tbCargos    c ON c.Car_Id = e.Car_Id
    WHERE a.AsiEmp_EsEliminado = 0 AND YEAR(a.AsiEmp_Fecha) = @Anio
      AND (@Car_Id IS NULL OR e.Car_Id = @Car_Id)
    GROUP BY a.Emp_Id, e.Emp_Codigo, p.Per_PrimerNombre, p.Per_ApellidoPaterno, e.Car_Id, c.Car_Descripcion, MONTH(a.AsiEmp_Fecha)
    ORDER BY p.Per_ApellidoPaterno, p.Per_PrimerNombre, MONTH(a.AsiEmp_Fecha);
END
GO

/* ───────────── Pantallas y permisos ───────────── */
IF NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Ver datos salariales de empleados')
    INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
    VALUES (N'Ver datos salariales de empleados', 1, 0, N'Recursos Humanos');
GO
INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
CROSS JOIN (VALUES (1), (1004)) r(Rol_Id)
WHERE p.Pan_Descripcion = N'Ver datos salariales de empleados'
  AND NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = r.Rol_Id AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 129 completado.';
GO
