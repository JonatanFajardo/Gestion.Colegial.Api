/* =============================================================================
   126 · Salud del alumno: vacunas, visitas a enfermería y medicación
         (RosarioSIS: Students/includes/Medical.inc.php: inmunizaciones, visitas a
          enfermería y medicación; la ficha de emergencia ya existe en el script 070)

   - Vacunas: vacuna, dosis, fecha (y lote opcional).
   - Visitas a enfermería: fecha y hora, motivo, atención dada, si se avisó al encargado
     (y cómo) y quién atendió.
   - Medicación: medicamento, dosis, horario, desde/hasta (vacío = sin fecha de fin) y quién
     la autorizó (encargado o médico).
   - Quitar un registro es borrado lógico (queda guardado, no se muestra).
   - Permisos: se reutilizan "Fichas de salud" (ver) y "Editar ficha de salud" (agregar,
     cambiar y quitar), que ya existen desde el script 070.

   Solo agrega objetos nuevos; se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Tablas */
IF OBJECT_ID('app.tbSaludVacunas') IS NULL
BEGIN
    CREATE TABLE app.tbSaludVacunas
    (
        Svc_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbSaludVacunas PRIMARY KEY,
        Alu_Id              int           NOT NULL CONSTRAINT FK_tbSaludVacunas_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Svc_Vacuna          nvarchar(100) NOT NULL,
        Svc_Dosis           nvarchar(40)  NOT NULL,
        Svc_Fecha           date          NOT NULL,
        Svc_Lote            nvarchar(40)  NULL,
        Svc_Notas           nvarchar(300) NULL,
        Svc_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbSaludVacunas_Elim DEFAULT (0),
        Svc_UsuarioRegistra int           NULL,
        Svc_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbSaludVacunas_FechaRegistra DEFAULT (SYSDATETIME()),
        Svc_UsuarioModifica int           NULL,
        Svc_FechaModifica   datetime2(0)  NULL
    );
    CREATE INDEX IX_tbSaludVacunas_Alumno ON app.tbSaludVacunas (Alu_Id, Svc_Fecha DESC) WHERE Svc_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbSaludEnfermeria') IS NULL
BEGIN
    CREATE TABLE app.tbSaludEnfermeria
    (
        Sen_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbSaludEnfermeria PRIMARY KEY,
        Alu_Id              int            NOT NULL CONSTRAINT FK_tbSaludEnfermeria_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Sen_FechaHora       datetime2(0)   NOT NULL,
        Sen_Motivo          nvarchar(300)  NOT NULL,
        Sen_Atencion        nvarchar(1000) NULL,
        Sen_AvisoEncargado  bit            NOT NULL CONSTRAINT DF_tbSaludEnfermeria_Aviso DEFAULT (0),
        Sen_AvisoDetalle    nvarchar(200)  NULL,
        Sen_Atendio         nvarchar(100)  NULL,
        Sen_EsEliminado     bit            NOT NULL CONSTRAINT DF_tbSaludEnfermeria_Elim DEFAULT (0),
        Sen_UsuarioRegistra int            NULL,
        Sen_FechaRegistra   datetime2(0)   NOT NULL CONSTRAINT DF_tbSaludEnfermeria_FechaRegistra DEFAULT (SYSDATETIME()),
        Sen_UsuarioModifica int            NULL,
        Sen_FechaModifica   datetime2(0)   NULL
    );
    CREATE INDEX IX_tbSaludEnfermeria_Alumno ON app.tbSaludEnfermeria (Alu_Id, Sen_FechaHora DESC) WHERE Sen_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbSaludMedicacion') IS NULL
BEGIN
    CREATE TABLE app.tbSaludMedicacion
    (
        Smd_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbSaludMedicacion PRIMARY KEY,
        Alu_Id              int           NOT NULL CONSTRAINT FK_tbSaludMedicacion_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Smd_Medicamento     nvarchar(100) NOT NULL,
        Smd_Dosis           nvarchar(60)  NOT NULL,
        Smd_Horario         nvarchar(100) NOT NULL,
        Smd_Desde           date          NOT NULL,
        Smd_Hasta           date          NULL,
        Smd_AutorizadoPor   nvarchar(100) NOT NULL,
        Smd_Notas           nvarchar(300) NULL,
        Smd_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbSaludMedicacion_Elim DEFAULT (0),
        Smd_UsuarioRegistra int           NULL,
        Smd_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbSaludMedicacion_FechaRegistra DEFAULT (SYSDATETIME()),
        Smd_UsuarioModifica int           NULL,
        Smd_FechaModifica   datetime2(0)  NULL,
        CONSTRAINT CK_tbSaludMedicacion_Fechas CHECK (Smd_Hasta IS NULL OR Smd_Hasta >= Smd_Desde)
    );
    CREATE INDEX IX_tbSaludMedicacion_Alumno ON app.tbSaludMedicacion (Alu_Id, Smd_Desde DESC) WHERE Smd_EsEliminado = 0;
END
GO

/* ---------------------------------------------------------------- Vacunas */
CREATE OR ALTER PROCEDURE app.PR_Salud_Vacunas_List
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT v.Svc_Id, v.Alu_Id, v.Svc_Vacuna, v.Svc_Dosis, v.Svc_Fecha, v.Svc_Lote, v.Svc_Notas
    FROM app.tbSaludVacunas v
    WHERE v.Alu_Id = @Alu_Id AND v.Svc_EsEliminado = 0
    ORDER BY v.Svc_Fecha DESC, v.Svc_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Salud_Vacunas_Guardar
    @Svc_Id     int = NULL,
    @Alu_Id     int,
    @Svc_Vacuna nvarchar(100),
    @Svc_Dosis  nvarchar(40),
    @Svc_Fecha  date,
    @Svc_Lote   nvarchar(40)  = NULL,
    @Svc_Notas  nvarchar(300) = NULL,
    @Usuario    int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Svc_Id = NULLIF(@Svc_Id, 0);
    SET @Svc_Vacuna = LTRIM(RTRIM(ISNULL(@Svc_Vacuna, N'')));
    SET @Svc_Dosis  = LTRIM(RTRIM(ISNULL(@Svc_Dosis, N'')));
    SET @Svc_Lote   = NULLIF(LTRIM(RTRIM(@Svc_Lote)), N'');
    SET @Svc_Notas  = NULLIF(LTRIM(RTRIM(@Svc_Notas)), N'');

    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        THROW 50221, N'El alumno ya no existe.', 1;
    IF @Svc_Vacuna = N'' THROW 50222, N'Escriba el nombre de la vacuna.', 1;
    IF @Svc_Dosis = N''  THROW 50223, N'Escriba la dosis (por ejemplo: 1.ª dosis, refuerzo).', 1;
    IF @Svc_Fecha IS NULL OR @Svc_Fecha > CAST(app.FN_AhoraHonduras() AS date) OR @Svc_Fecha < '1990-01-01'
        THROW 50224, N'Revise la fecha de la vacuna: no puede ser futura.', 1;

    IF @Svc_Id IS NULL
    BEGIN
        INSERT INTO app.tbSaludVacunas (Alu_Id, Svc_Vacuna, Svc_Dosis, Svc_Fecha, Svc_Lote, Svc_Notas, Svc_UsuarioRegistra)
        VALUES (@Alu_Id, @Svc_Vacuna, @Svc_Dosis, @Svc_Fecha, @Svc_Lote, @Svc_Notas, @Usuario);
        SET @Svc_Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        UPDATE app.tbSaludVacunas
        SET Svc_Vacuna = @Svc_Vacuna, Svc_Dosis = @Svc_Dosis, Svc_Fecha = @Svc_Fecha, Svc_Lote = @Svc_Lote, Svc_Notas = @Svc_Notas,
            Svc_UsuarioModifica = @Usuario, Svc_FechaModifica = SYSDATETIME()
        WHERE Svc_Id = @Svc_Id AND Alu_Id = @Alu_Id AND Svc_EsEliminado = 0;
        IF @@ROWCOUNT = 0 THROW 50225, N'La vacuna ya no existe.', 1;
    END
    SELECT CAST(1 AS bit) AS Ok, @Svc_Id AS Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Salud_Vacunas_Quitar
    @Svc_Id  int,
    @Alu_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbSaludVacunas SET Svc_EsEliminado = 1, Svc_UsuarioModifica = @Usuario, Svc_FechaModifica = SYSDATETIME()
    WHERE Svc_Id = @Svc_Id AND Alu_Id = @Alu_Id AND Svc_EsEliminado = 0;
    IF @@ROWCOUNT = 0 THROW 50225, N'La vacuna ya no existe.', 1;
    SELECT CAST(1 AS bit) AS Ok, @Svc_Id AS Id;
END
GO

/* ---------------------------------------------------------------- Enfermería */
CREATE OR ALTER PROCEDURE app.PR_Salud_Enfermeria_List
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.Sen_Id, e.Alu_Id, e.Sen_FechaHora, e.Sen_Motivo, e.Sen_Atencion, e.Sen_AvisoEncargado, e.Sen_AvisoDetalle, e.Sen_Atendio
    FROM app.tbSaludEnfermeria e
    WHERE e.Alu_Id = @Alu_Id AND e.Sen_EsEliminado = 0
    ORDER BY e.Sen_FechaHora DESC, e.Sen_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Salud_Enfermeria_Guardar
    @Sen_Id             int = NULL,
    @Alu_Id             int,
    @Sen_FechaHora      datetime2(0),
    @Sen_Motivo         nvarchar(300),
    @Sen_Atencion       nvarchar(1000) = NULL,
    @Sen_AvisoEncargado bit = 0,
    @Sen_AvisoDetalle   nvarchar(200)  = NULL,
    @Sen_Atendio        nvarchar(100)  = NULL,
    @Usuario            int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Sen_Id = NULLIF(@Sen_Id, 0);
    SET @Sen_Motivo = LTRIM(RTRIM(ISNULL(@Sen_Motivo, N'')));
    SET @Sen_Atencion = NULLIF(LTRIM(RTRIM(@Sen_Atencion)), N'');
    SET @Sen_AvisoDetalle = CASE WHEN ISNULL(@Sen_AvisoEncargado, 0) = 1 THEN NULLIF(LTRIM(RTRIM(@Sen_AvisoDetalle)), N'') END;
    SET @Sen_Atendio = NULLIF(LTRIM(RTRIM(@Sen_Atendio)), N'');

    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        THROW 50231, N'El alumno ya no existe.', 1;
    IF @Sen_Motivo = N'' THROW 50232, N'Escriba el motivo de la visita.', 1;
    IF @Sen_FechaHora IS NULL OR @Sen_FechaHora > DATEADD(MINUTE, 5, app.FN_AhoraHonduras()) OR @Sen_FechaHora < '1990-01-01'
        THROW 50233, N'Revise la fecha y hora de la visita: no puede ser futura.', 1;
    IF @Sen_Atendio IS NULL THROW 50234, N'Diga quién atendió.', 1;

    IF @Sen_Id IS NULL
    BEGIN
        INSERT INTO app.tbSaludEnfermeria (Alu_Id, Sen_FechaHora, Sen_Motivo, Sen_Atencion, Sen_AvisoEncargado, Sen_AvisoDetalle, Sen_Atendio, Sen_UsuarioRegistra)
        VALUES (@Alu_Id, @Sen_FechaHora, @Sen_Motivo, @Sen_Atencion, ISNULL(@Sen_AvisoEncargado, 0), @Sen_AvisoDetalle, @Sen_Atendio, @Usuario);
        SET @Sen_Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        UPDATE app.tbSaludEnfermeria
        SET Sen_FechaHora = @Sen_FechaHora, Sen_Motivo = @Sen_Motivo, Sen_Atencion = @Sen_Atencion,
            Sen_AvisoEncargado = ISNULL(@Sen_AvisoEncargado, 0), Sen_AvisoDetalle = @Sen_AvisoDetalle, Sen_Atendio = @Sen_Atendio,
            Sen_UsuarioModifica = @Usuario, Sen_FechaModifica = SYSDATETIME()
        WHERE Sen_Id = @Sen_Id AND Alu_Id = @Alu_Id AND Sen_EsEliminado = 0;
        IF @@ROWCOUNT = 0 THROW 50235, N'La visita ya no existe.', 1;
    END
    SELECT CAST(1 AS bit) AS Ok, @Sen_Id AS Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Salud_Enfermeria_Quitar
    @Sen_Id  int,
    @Alu_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbSaludEnfermeria SET Sen_EsEliminado = 1, Sen_UsuarioModifica = @Usuario, Sen_FechaModifica = SYSDATETIME()
    WHERE Sen_Id = @Sen_Id AND Alu_Id = @Alu_Id AND Sen_EsEliminado = 0;
    IF @@ROWCOUNT = 0 THROW 50235, N'La visita ya no existe.', 1;
    SELECT CAST(1 AS bit) AS Ok, @Sen_Id AS Id;
END
GO

/* ---------------------------------------------------------------- Medicación */
CREATE OR ALTER PROCEDURE app.PR_Salud_Medicacion_List
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    SELECT m.Smd_Id, m.Alu_Id, m.Smd_Medicamento, m.Smd_Dosis, m.Smd_Horario, m.Smd_Desde, m.Smd_Hasta, m.Smd_AutorizadoPor, m.Smd_Notas,
           CAST(CASE WHEN m.Smd_Desde <= @Hoy AND (m.Smd_Hasta IS NULL OR m.Smd_Hasta >= @Hoy) THEN 1 ELSE 0 END AS bit) AS Vigente
    FROM app.tbSaludMedicacion m
    WHERE m.Alu_Id = @Alu_Id AND m.Smd_EsEliminado = 0
    ORDER BY CASE WHEN m.Smd_Desde <= @Hoy AND (m.Smd_Hasta IS NULL OR m.Smd_Hasta >= @Hoy) THEN 0 ELSE 1 END, m.Smd_Desde DESC, m.Smd_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Salud_Medicacion_Guardar
    @Smd_Id            int = NULL,
    @Alu_Id            int,
    @Smd_Medicamento   nvarchar(100),
    @Smd_Dosis         nvarchar(60),
    @Smd_Horario       nvarchar(100),
    @Smd_Desde         date,
    @Smd_Hasta         date = NULL,
    @Smd_AutorizadoPor nvarchar(100),
    @Smd_Notas         nvarchar(300) = NULL,
    @Usuario           int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Smd_Id = NULLIF(@Smd_Id, 0);
    SET @Smd_Medicamento = LTRIM(RTRIM(ISNULL(@Smd_Medicamento, N'')));
    SET @Smd_Dosis = LTRIM(RTRIM(ISNULL(@Smd_Dosis, N'')));
    SET @Smd_Horario = LTRIM(RTRIM(ISNULL(@Smd_Horario, N'')));
    SET @Smd_AutorizadoPor = LTRIM(RTRIM(ISNULL(@Smd_AutorizadoPor, N'')));
    SET @Smd_Notas = NULLIF(LTRIM(RTRIM(@Smd_Notas)), N'');

    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        THROW 50241, N'El alumno ya no existe.', 1;
    IF @Smd_Medicamento = N'' THROW 50242, N'Escriba el nombre del medicamento.', 1;
    IF @Smd_Dosis = N''       THROW 50243, N'Escriba la dosis.', 1;
    IF @Smd_Horario = N''     THROW 50244, N'Escriba el horario (por ejemplo: 12:00 después del almuerzo).', 1;
    IF @Smd_AutorizadoPor = N'' THROW 50245, N'Diga quién autorizó la medicación (encargado o médico).', 1;
    IF @Smd_Desde IS NULL OR @Smd_Desde < '1990-01-01' THROW 50246, N'Indique desde cuándo.', 1;
    IF @Smd_Hasta IS NOT NULL AND @Smd_Hasta < @Smd_Desde THROW 50247, N'La fecha final no puede ser anterior a la inicial.', 1;

    IF @Smd_Id IS NULL
    BEGIN
        INSERT INTO app.tbSaludMedicacion (Alu_Id, Smd_Medicamento, Smd_Dosis, Smd_Horario, Smd_Desde, Smd_Hasta, Smd_AutorizadoPor, Smd_Notas, Smd_UsuarioRegistra)
        VALUES (@Alu_Id, @Smd_Medicamento, @Smd_Dosis, @Smd_Horario, @Smd_Desde, @Smd_Hasta, @Smd_AutorizadoPor, @Smd_Notas, @Usuario);
        SET @Smd_Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        UPDATE app.tbSaludMedicacion
        SET Smd_Medicamento = @Smd_Medicamento, Smd_Dosis = @Smd_Dosis, Smd_Horario = @Smd_Horario, Smd_Desde = @Smd_Desde,
            Smd_Hasta = @Smd_Hasta, Smd_AutorizadoPor = @Smd_AutorizadoPor, Smd_Notas = @Smd_Notas,
            Smd_UsuarioModifica = @Usuario, Smd_FechaModifica = SYSDATETIME()
        WHERE Smd_Id = @Smd_Id AND Alu_Id = @Alu_Id AND Smd_EsEliminado = 0;
        IF @@ROWCOUNT = 0 THROW 50248, N'La medicación ya no existe.', 1;
    END
    SELECT CAST(1 AS bit) AS Ok, @Smd_Id AS Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Salud_Medicacion_Quitar
    @Smd_Id  int,
    @Alu_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbSaludMedicacion SET Smd_EsEliminado = 1, Smd_UsuarioModifica = @Usuario, Smd_FechaModifica = SYSDATETIME()
    WHERE Smd_Id = @Smd_Id AND Alu_Id = @Alu_Id AND Smd_EsEliminado = 0;
    IF @@ROWCOUNT = 0 THROW 50248, N'La medicación ya no existe.', 1;
    SELECT CAST(1 AS bit) AS Ok, @Smd_Id AS Id;
END
GO

-- Resumen para la pestaña Salud de la ficha 360 y el encabezado de la ficha de salud.
CREATE OR ALTER PROCEDURE app.PR_Salud_Resumen
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    SELECT
        (SELECT COUNT(*) FROM app.tbSaludVacunas WHERE Alu_Id = @Alu_Id AND Svc_EsEliminado = 0) AS Vacunas,
        (SELECT COUNT(*) FROM app.tbSaludEnfermeria WHERE Alu_Id = @Alu_Id AND Sen_EsEliminado = 0) AS Visitas,
        (SELECT COUNT(*) FROM app.tbSaludEnfermeria WHERE Alu_Id = @Alu_Id AND Sen_EsEliminado = 0
                AND Sen_FechaHora >= DATEADD(DAY, -30, @Hoy)) AS VisitasUltimos30,
        (SELECT COUNT(*) FROM app.tbSaludMedicacion WHERE Alu_Id = @Alu_Id AND Smd_EsEliminado = 0
                AND Smd_Desde <= @Hoy AND (Smd_Hasta IS NULL OR Smd_Hasta >= @Hoy)) AS MedicacionVigente;
END
GO
