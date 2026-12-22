/* ======================================================================
   124 · Contabilidad: datos para enviar por correo el recibo de pago y el estado de cuenta
   Ejecutar con: sqlcmd -S localhost,1433 -U sa -P ... -d DB_GestionColegial -I -f 65001 -i este_archivo.sql
   Idempotente (CREATE OR ALTER).
   PR_Alumno_DatosCorreoCobro: todo lo que necesita el ADM para armar el correo al encargado de un alumno:
     { alumno: { AlumnoId, Nombre, Identidad }, correos: [ { Enc_Id, Nombre, Correo } ],
       resumen: { Pendiente, Vencido, Mora, SaldoFavor },
       cargos: [ { Concepto, Mes, Anio, Vence, Pendiente, DiasAtraso } ]  (solo los que deben, del más viejo al más nuevo),
       pagos:  [ { Pag_Id, Fecha, Monto, FormaPago, Referencia } ]        (los últimos 5 válidos) }
   Se pide con el alumno o con el pago (@Pag_Id: el recibo no trae el alumno).
   Solo lee; el correo lo manda el ADM (ahí vive el servicio de correo y la bandeja).
   Sin permisos nuevos: lo usan las pantallas que ya tienen el recibo y el estado de cuenta.
   ====================================================================== */
USE DB_GestionColegial;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE finanza.PR_Alumno_DatosCorreoCobro
    @Alu_Id int = NULL,
    @Pag_Id int = NULL     -- el recibo no trae el alumno: con el pago se saca de ahí
AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL(@Alu_Id, 0) = 0 AND ISNULL(@Pag_Id, 0) > 0
        SELECT @Alu_Id = Alu_Id FROM finanza.tbPagos WHERE Pag_Id = @Pag_Id;
    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id) THROW 50090, N'El alumno no existe.', 1;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);

    DECLARE @Alumno nvarchar(max) = (
        SELECT a.Alu_Id AS AlumnoId, LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, N' ', p.Per_SegundoNombre, N' ', p.Per_ApellidoPaterno, N' ', p.Per_ApellidoMaterno))) AS Nombre,
               p.Per_Identidad AS Identidad
        FROM app.tbAlumnos a JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
        WHERE a.Alu_Id = @Alu_Id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    DECLARE @Correos nvarchar(max) = ISNULL((
        SELECT e.Enc_Id, LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, N' ', p.Per_ApellidoPaterno))) AS Nombre, LTRIM(RTRIM(p.Per_CorreoElectronico)) AS Correo
        FROM app.tbEncargados_tbAlumnos ea
        JOIN app.tbEncargados e ON e.Enc_Id = ea.Enc_Id
        JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
        WHERE ea.Alu_Id = @Alu_Id AND ISNULL(p.Per_EsEliminado, 0) = 0
          AND NULLIF(LTRIM(RTRIM(p.Per_CorreoElectronico)), N'') IS NOT NULL
        ORDER BY e.Enc_Id
        FOR JSON PATH), N'[]');

    DECLARE @Resumen nvarchar(max) = (
        SELECT CAST(ISNULL(SUM(c.Cco_MontoPendiente), 0) AS decimal(18,2)) AS Pendiente,
               CAST(ISNULL(SUM(CASE WHEN c.Cco_FechaVencimiento < @Hoy THEN c.Cco_MontoPendiente END), 0) AS decimal(18,2)) AS Vencido,
               CAST(ISNULL(SUM(c.Cco_MontoMora), 0) AS decimal(18,2)) AS Mora
        FROM finanza.tbCuentasCobrar c
        WHERE c.Alu_Id = @Alu_Id AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    DECLARE @Cargos nvarchar(max) = ISNULL((
        SELECT cp.Cpa_Descripcion AS Concepto, c.Cco_Mes AS Mes, c.Cco_Anio AS Anio, c.Cco_FechaVencimiento AS Vence,
               c.Cco_MontoPendiente AS Pendiente,
               CASE WHEN c.Cco_FechaVencimiento < @Hoy THEN DATEDIFF(DAY, c.Cco_FechaVencimiento, @Hoy) ELSE 0 END AS DiasAtraso
        FROM finanza.tbCuentasCobrar c JOIN finanza.tbConceptosPago cp ON cp.Cpa_Id = c.Cpa_Id
        WHERE c.Alu_Id = @Alu_Id AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0
        ORDER BY c.Cco_FechaVencimiento, c.Cco_Id
        FOR JSON PATH), N'[]');

    DECLARE @Pagos nvarchar(max) = ISNULL((
        SELECT TOP (5) p.Pag_Id, CAST(p.Pag_FechaPago AS date) AS Fecha, p.Pag_MontoTotal AS Monto, f.Fpa_Descripcion AS FormaPago, p.Pag_NumeroReferencia AS Referencia
        FROM finanza.tbPagos p JOIN finanza.tbFormasPago f ON f.Fpa_Id = p.Fpa_Id
        WHERE p.Alu_Id = @Alu_Id AND p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0
        ORDER BY p.Pag_FechaPago DESC, p.Pag_Id DESC
        FOR JSON PATH), N'[]');

    SELECT N'{"alumno":' + ISNULL(@Alumno, N'{}') + N',"correos":' + @Correos + N',"resumen":' + ISNULL(@Resumen, N'{}')
         + N',"cargos":' + @Cargos + N',"pagos":' + @Pagos + N'}' AS Json;
END
GO

PRINT 'Script 124 completado.';
GO
