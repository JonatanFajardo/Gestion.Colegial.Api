/* ============================================================================
   130 · Importador: empleados y encargados (con vínculo encargado-alumno)
   Cada procedimiento recibe las filas en JSON (el ADM ya leyó el CSV o el Excel) y devuelve:
     1) errores: Fila, Campo, Mensaje   (una línea por problema; Fila = número de fila en el archivo)
     2) resumen: Total, ConError, Validas, Importadas, Nuevas, Vinculos, SoloValidar
   Con @SoloValidar = 1 no escribe nada (vista previa). Con 0 importa solo las filas sin error.
   Idempotente.
   ============================================================================ */
SET QUOTED_IDENTIFIER ON;
GO

/* ───────────────────────────── EMPLEADOS ───────────────────────────── */
CREATE OR ALTER PROCEDURE app.PR_Importar_Empleados
    @Json        NVARCHAR(MAX),
    @SoloValidar BIT = 1,
    @Usuario     INT,
    @EditaSalario BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #f (
        Fila INT NOT NULL PRIMARY KEY,
        Codigo NVARCHAR(100) COLLATE DATABASE_DEFAULT, Identidad NVARCHAR(60) COLLATE DATABASE_DEFAULT, PrimerNombre NVARCHAR(100) COLLATE DATABASE_DEFAULT, SegundoNombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        ApellidoPaterno NVARCHAR(100) COLLATE DATABASE_DEFAULT, ApellidoMaterno NVARCHAR(100) COLLATE DATABASE_DEFAULT, FechaNacTxt NVARCHAR(40) COLLATE DATABASE_DEFAULT, Sexo NVARCHAR(30) COLLATE DATABASE_DEFAULT,
        Correo NVARCHAR(200) COLLATE DATABASE_DEFAULT, Telefono NVARCHAR(40) COLLATE DATABASE_DEFAULT, Direccion NVARCHAR(300) COLLATE DATABASE_DEFAULT, Cargo NVARCHAR(100) COLLATE DATABASE_DEFAULT, Titulo NVARCHAR(150) COLLATE DATABASE_DEFAULT,
        FechaIngTxt NVARCHAR(40) COLLATE DATABASE_DEFAULT, TipoContrato NVARCHAR(60) COLLATE DATABASE_DEFAULT, SalarioTxt NVARCHAR(40) COLLATE DATABASE_DEFAULT,
        ContactoNombre NVARCHAR(150) COLLATE DATABASE_DEFAULT, ContactoParentesco NVARCHAR(60) COLLATE DATABASE_DEFAULT, ContactoTelefono NVARCHAR(40) COLLATE DATABASE_DEFAULT,
        FechaNac DATE NULL, FechaIng DATE NULL, Salario DECIMAL(12,2) NULL, CarId INT NULL, TitId INT NULL, ContratoNorm VARCHAR(30) COLLATE DATABASE_DEFAULT NULL
    );
    CREATE TABLE #e (Id INT IDENTITY(1,1), Fila INT, Campo NVARCHAR(40) COLLATE DATABASE_DEFAULT, Mensaje NVARCHAR(1000) COLLATE DATABASE_DEFAULT);

    INSERT INTO #f (Fila, Codigo, Identidad, PrimerNombre, SegundoNombre, ApellidoPaterno, ApellidoMaterno, FechaNacTxt, Sexo,
                    Correo, Telefono, Direccion, Cargo, Titulo, FechaIngTxt, TipoContrato, SalarioTxt,
                    ContactoNombre, ContactoParentesco, ContactoTelefono)
    SELECT Fila, Codigo, Identidad, PrimerNombre, SegundoNombre, ApellidoPaterno, ApellidoMaterno, FechaNacimiento, Sexo,
           Correo, Telefono, Direccion, Cargo, Titulo, FechaIngreso, TipoContrato, SalarioBase,
           ContactoNombre, ContactoParentesco, ContactoTelefono
    FROM OPENJSON(@Json) WITH (
        Fila INT '$.Fila', Codigo NVARCHAR(100) '$.Codigo', Identidad NVARCHAR(60) '$.Identidad',
        PrimerNombre NVARCHAR(100) '$.PrimerNombre', SegundoNombre NVARCHAR(100) '$.SegundoNombre',
        ApellidoPaterno NVARCHAR(100) '$.ApellidoPaterno', ApellidoMaterno NVARCHAR(100) '$.ApellidoMaterno',
        FechaNacimiento NVARCHAR(40) '$.FechaNacimiento', Sexo NVARCHAR(30) '$.Sexo', Correo NVARCHAR(200) '$.Correo',
        Telefono NVARCHAR(40) '$.Telefono', Direccion NVARCHAR(300) '$.Direccion', Cargo NVARCHAR(100) '$.Cargo',
        Titulo NVARCHAR(150) '$.Titulo', FechaIngreso NVARCHAR(40) '$.FechaIngreso', TipoContrato NVARCHAR(60) '$.TipoContrato',
        SalarioBase NVARCHAR(40) '$.SalarioBase', ContactoNombre NVARCHAR(150) '$.ContactoNombre',
        ContactoParentesco NVARCHAR(60) '$.ContactoParentesco', ContactoTelefono NVARCHAR(40) '$.ContactoTelefono');

    -- Limpieza básica
    UPDATE #f SET
        Codigo = LTRIM(RTRIM(ISNULL(Codigo, ''))),
        Identidad = REPLACE(REPLACE(LTRIM(RTRIM(ISNULL(Identidad, ''))), '-', ''), ' ', ''),
        PrimerNombre = LTRIM(RTRIM(ISNULL(PrimerNombre, ''))), SegundoNombre = NULLIF(LTRIM(RTRIM(ISNULL(SegundoNombre, ''))), ''),
        ApellidoPaterno = LTRIM(RTRIM(ISNULL(ApellidoPaterno, ''))), ApellidoMaterno = NULLIF(LTRIM(RTRIM(ISNULL(ApellidoMaterno, ''))), ''),
        Correo = NULLIF(LTRIM(RTRIM(ISNULL(Correo, ''))), ''), Telefono = LTRIM(RTRIM(ISNULL(Telefono, ''))),
        Direccion = LTRIM(RTRIM(ISNULL(Direccion, ''))), Cargo = LTRIM(RTRIM(ISNULL(Cargo, ''))), Titulo = LTRIM(RTRIM(ISNULL(Titulo, ''))),
        Sexo = UPPER(LTRIM(RTRIM(ISNULL(Sexo, '')))),
        FechaNac = TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(FechaNacTxt)), ''), 23),
        FechaIng = TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(FechaIngTxt)), ''), 23),
        Salario  = TRY_CONVERT(DECIMAL(12,2), NULLIF(REPLACE(LTRIM(RTRIM(ISNULL(SalarioTxt, ''))), ',', '.'), ''));
    UPDATE #f SET Sexo = CASE WHEN Sexo IN ('M', 'MASCULINO', 'HOMBRE') THEN 'M' WHEN Sexo IN ('F', 'FEMENINO', 'MUJER') THEN 'F' ELSE Sexo END;
    UPDATE #f SET Telefono = LEFT(Telefono, 4) + '-' + SUBSTRING(Telefono, 5, 4) WHERE Telefono NOT LIKE '%[^0-9]%' AND LEN(Telefono) = 8;
    UPDATE f SET CarId = c.Car_Id FROM #f f INNER JOIN app.tbCargos c ON c.Car_EsEliminado = 0
        AND c.Car_Descripcion COLLATE Modern_Spanish_CI_AI = f.Cargo COLLATE Modern_Spanish_CI_AI;
    UPDATE f SET TitId = t.Tit_Id FROM #f f INNER JOIN app.tbTitulos t ON t.Tit_EsEliminado = 0
        AND t.Tit_Descripcion COLLATE Modern_Spanish_CI_AI = f.Titulo COLLATE Modern_Spanish_CI_AI;
    UPDATE #f SET ContratoNorm = CASE
        WHEN TipoContrato COLLATE Modern_Spanish_CI_AI = 'Indefinido' THEN 'Indefinido'
        WHEN TipoContrato COLLATE Modern_Spanish_CI_AI IN ('Plazo fijo', 'Temporal') THEN 'Plazo fijo'
        WHEN TipoContrato COLLATE Modern_Spanish_CI_AI = 'Por horas' THEN 'Por horas'
        WHEN TipoContrato COLLATE Modern_Spanish_CI_AI IN ('Servicios profesionales', 'Honorarios') THEN 'Servicios profesionales'
        ELSE NULL END;

    DECLARE @Cargos NVARCHAR(MAX) = (SELECT STRING_AGG(Car_Descripcion, ', ') FROM app.tbCargos WHERE Car_EsEliminado = 0);
    DECLARE @Titulos NVARCHAR(MAX) = (SELECT STRING_AGG(Tit_Descripcion, ', ') FROM app.tbTitulos WHERE Tit_EsEliminado = 0);

    -- Validaciones (una línea por problema)
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Codigo', N'Falta el código del empleado.' FROM #f WHERE Codigo = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Codigo', N'El código debe tener solo números (máximo 50).' FROM #f WHERE Codigo <> '' AND (Codigo LIKE '%[^0-9]%' OR LEN(Codigo) > 50);
    INSERT #e (Fila, Campo, Mensaje) SELECT f.Fila, 'Codigo', N'Ya existe un empleado con el código ' + f.Codigo + '.'
        FROM #f f WHERE f.Codigo <> '' AND EXISTS (SELECT 1 FROM app.tbEmpleados e INNER JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id AND p.Per_EsEliminado = 0 WHERE e.Emp_Codigo = f.Codigo);
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Codigo', N'El código está repetido en el archivo (primera vez en la fila ' + CAST(Primera AS NVARCHAR(10)) + N').'
        FROM (SELECT Fila, Codigo, MIN(Fila) OVER (PARTITION BY Codigo) AS Primera FROM #f WHERE Codigo <> '') x WHERE Fila <> Primera;

    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Identidad', N'Falta la identidad.' FROM #f WHERE Identidad = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Identidad', N'La identidad debe tener 13 dígitos (se escribió "' + Identidad + N'").' FROM #f WHERE Identidad <> '' AND (Identidad LIKE '%[^0-9]%' OR LEN(Identidad) <> 13);
    INSERT #e (Fila, Campo, Mensaje) SELECT f.Fila, 'Identidad', N'Ya existe una persona registrada con esa identidad.'
        FROM #f f WHERE f.Identidad <> '' AND EXISTS (SELECT 1 FROM app.tbPersonas p WHERE p.Per_Identidad = f.Identidad AND p.Per_EsEliminado = 0);
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Identidad', N'La identidad está repetida en el archivo (primera vez en la fila ' + CAST(Primera AS NVARCHAR(10)) + N').'
        FROM (SELECT Fila, MIN(Fila) OVER (PARTITION BY Identidad) AS Primera FROM #f WHERE Identidad <> '') x WHERE Fila <> Primera;

    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'PrimerNombre', N'Falta el primer nombre.' FROM #f WHERE PrimerNombre = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'PrimerNombre', N'El nombre es demasiado largo (máximo 50).' FROM #f WHERE LEN(PrimerNombre) > 50 OR LEN(ISNULL(SegundoNombre, '')) > 50;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'ApellidoPaterno', N'Falta el apellido paterno.' FROM #f WHERE ApellidoPaterno = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'ApellidoPaterno', N'El apellido es demasiado largo (máximo 50).' FROM #f WHERE LEN(ApellidoPaterno) > 50 OR LEN(ISNULL(ApellidoMaterno, '')) > 50;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'FechaNacimiento', N'Falta la fecha de nacimiento.' FROM #f WHERE ISNULL(FechaNacTxt, '') = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'FechaNacimiento', N'Fecha de nacimiento no válida ("' + FechaNacTxt + N'"). Use dd/mm/aaaa o aaaa-mm-dd.' FROM #f WHERE ISNULL(FechaNacTxt, '') <> '' AND FechaNac IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'FechaNacimiento', N'La fecha de nacimiento debe ser anterior a hoy y de hace menos de 100 años.' FROM #f WHERE FechaNac IS NOT NULL AND (FechaNac >= CAST(GETDATE() AS DATE) OR FechaNac < DATEADD(YEAR, -100, GETDATE()));
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Sexo', N'El sexo debe ser M o F (se escribió "' + Sexo + N'").' FROM #f WHERE Sexo NOT IN ('M', 'F');
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Correo', N'El correo no tiene un formato válido.' FROM #f WHERE Correo IS NOT NULL AND (Correo NOT LIKE '_%@_%._%' OR Correo LIKE '% %' OR LEN(Correo) > 150);
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Telefono', N'Falta el teléfono.' FROM #f WHERE Telefono = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Telefono', N'El teléfono debe tener 8 dígitos (formato 0000-0000).' FROM #f WHERE Telefono <> '' AND (LEN(Telefono) > 9 OR LEN(REPLACE(Telefono, '-', '')) < 8 OR REPLACE(Telefono, '-', '') LIKE '%[^0-9]%');
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Direccion', N'La dirección es demasiado larga (máximo 150).' FROM #f WHERE LEN(Direccion) > 150;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Cargo', N'Falta el cargo.' FROM #f WHERE Cargo = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Cargo', N'El cargo "' + Cargo + N'" no existe. Cargos válidos: ' + ISNULL(@Cargos, N'(ninguno)') + N'.' FROM #f WHERE Cargo <> '' AND CarId IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Titulo', N'Falta el título.' FROM #f WHERE Titulo = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Titulo', N'El título "' + Titulo + N'" no existe. Títulos válidos: ' + ISNULL(@Titulos, N'(ninguno)') + N'.' FROM #f WHERE Titulo <> '' AND TitId IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'FechaIngreso', N'Fecha de ingreso no válida ("' + FechaIngTxt + N'"). Use dd/mm/aaaa o aaaa-mm-dd.' FROM #f WHERE ISNULL(FechaIngTxt, '') <> '' AND FechaIng IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'TipoContrato', N'Tipo de contrato no válido. Use: Indefinido, Plazo fijo, Por horas o Servicios profesionales.' FROM #f WHERE ISNULL(TipoContrato, '') <> '' AND ContratoNorm IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'SalarioBase', N'El salario no es un número válido ("' + SalarioTxt + N'").' FROM #f WHERE ISNULL(SalarioTxt, '') <> '' AND (Salario IS NULL OR Salario < 0 OR Salario > 9999999);

    DECLARE @Importadas INT = 0;
    IF @SoloValidar = 0
    BEGIN
        DECLARE @Fila INT, @PerId INT, @EmpId INT;
        DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT Fila FROM #f WHERE Fila NOT IN (SELECT Fila FROM #e) ORDER BY Fila;
        OPEN cur; FETCH NEXT FROM cur INTO @Fila;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION;
                INSERT INTO app.tbPersonas (Per_Imagen, Per_Identidad, Per_PrimerNombre, Per_SegundoNombre, Per_ApellidoPaterno, Per_ApellidoMaterno,
                                            Per_FechaNacimiento, Per_CorreoElectronico, Per_Telefono, Per_Direccion, Per_Sexo, Per_UsuarioRegistra, Per_FechaRegistra)
                SELECT '/Content/img/profile/profile-13.jpeg', Identidad, PrimerNombre, SegundoNombre, ApellidoPaterno, ApellidoMaterno,
                       FechaNac, Correo, Telefono, ISNULL(NULLIF(Direccion, ''), N'No indicada'), Sexo, @Usuario, GETDATE()
                FROM #f WHERE Fila = @Fila;
                SET @PerId = SCOPE_IDENTITY();
                INSERT INTO app.tbEmpleados (Emp_Codigo, Per_Id, Tit_Id, Car_Id) SELECT Codigo, @PerId, TitId, CarId FROM #f WHERE Fila = @Fila;
                SET @EmpId = SCOPE_IDENTITY();
                INSERT INTO app.tbEmpleadosLaboral (Emp_Id, Lab_FechaIngreso, Lab_TipoContrato, Lab_SalarioBase, Lab_ContactoNombre, Lab_ContactoParentesco,
                                                    Lab_ContactoTelefono, Lab_UsuarioModifica)
                SELECT @EmpId, FechaIng, ContratoNorm, CASE WHEN @EditaSalario = 1 THEN Salario END,
                       NULLIF(ContactoNombre, ''), NULLIF(ContactoParentesco, ''), NULLIF(ContactoTelefono, ''), @Usuario
                FROM #f WHERE Fila = @Fila;
                COMMIT TRANSACTION;
                SET @Importadas += 1;
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
                INSERT #e (Fila, Campo, Mensaje) VALUES (@Fila, 'General', N'No se pudo guardar: ' + ERROR_MESSAGE());
            END CATCH
            FETCH NEXT FROM cur INTO @Fila;
        END
        CLOSE cur; DEALLOCATE cur;
    END

    SELECT Fila, Campo, Mensaje FROM #e ORDER BY Fila, Id;
    SELECT Total = (SELECT COUNT(*) FROM #f),
           ConError = (SELECT COUNT(DISTINCT Fila) FROM #e),
           Validas = (SELECT COUNT(*) FROM #f) - (SELECT COUNT(DISTINCT Fila) FROM #e),
           Importadas = @Importadas, Nuevas = @Importadas, Vinculos = 0, SoloValidar = @SoloValidar;
END
GO

/* ───────────────────────────── ENCARGADOS ───────────────────────────── */
CREATE OR ALTER PROCEDURE app.PR_Importar_Encargados
    @Json        NVARCHAR(MAX),
    @SoloValidar BIT = 1,
    @Usuario     INT
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #f (
        Fila INT NOT NULL PRIMARY KEY,
        Identidad NVARCHAR(60) COLLATE DATABASE_DEFAULT, PrimerNombre NVARCHAR(100) COLLATE DATABASE_DEFAULT, SegundoNombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        ApellidoPaterno NVARCHAR(100) COLLATE DATABASE_DEFAULT, ApellidoMaterno NVARCHAR(100) COLLATE DATABASE_DEFAULT, FechaNacTxt NVARCHAR(40) COLLATE DATABASE_DEFAULT, Sexo NVARCHAR(30) COLLATE DATABASE_DEFAULT,
        Correo NVARCHAR(200) COLLATE DATABASE_DEFAULT, Telefono NVARCHAR(40) COLLATE DATABASE_DEFAULT, Direccion NVARCHAR(300) COLLATE DATABASE_DEFAULT, Ocupacion NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        DniAlumno NVARCHAR(60) COLLATE DATABASE_DEFAULT, Parentesco NVARCHAR(60) COLLATE DATABASE_DEFAULT,
        FechaNac DATE NULL, AluId INT NULL, ParId INT NULL
    );
    CREATE TABLE #e (Id INT IDENTITY(1,1), Fila INT, Campo NVARCHAR(40) COLLATE DATABASE_DEFAULT, Mensaje NVARCHAR(1000) COLLATE DATABASE_DEFAULT);

    INSERT INTO #f (Fila, Identidad, PrimerNombre, SegundoNombre, ApellidoPaterno, ApellidoMaterno, FechaNacTxt, Sexo,
                    Correo, Telefono, Direccion, Ocupacion, DniAlumno, Parentesco)
    SELECT Fila, Identidad, PrimerNombre, SegundoNombre, ApellidoPaterno, ApellidoMaterno, FechaNacimiento, Sexo,
           Correo, Telefono, Direccion, Ocupacion, DniAlumno, Parentesco
    FROM OPENJSON(@Json) WITH (
        Fila INT '$.Fila', Identidad NVARCHAR(60) '$.Identidad',
        PrimerNombre NVARCHAR(100) '$.PrimerNombre', SegundoNombre NVARCHAR(100) '$.SegundoNombre',
        ApellidoPaterno NVARCHAR(100) '$.ApellidoPaterno', ApellidoMaterno NVARCHAR(100) '$.ApellidoMaterno',
        FechaNacimiento NVARCHAR(40) '$.FechaNacimiento', Sexo NVARCHAR(30) '$.Sexo', Correo NVARCHAR(200) '$.Correo',
        Telefono NVARCHAR(40) '$.Telefono', Direccion NVARCHAR(300) '$.Direccion', Ocupacion NVARCHAR(100) '$.Ocupacion',
        DniAlumno NVARCHAR(60) '$.DniAlumno', Parentesco NVARCHAR(60) '$.Parentesco');

    UPDATE #f SET
        Identidad = REPLACE(REPLACE(LTRIM(RTRIM(ISNULL(Identidad, ''))), '-', ''), ' ', ''),
        PrimerNombre = LTRIM(RTRIM(ISNULL(PrimerNombre, ''))), SegundoNombre = NULLIF(LTRIM(RTRIM(ISNULL(SegundoNombre, ''))), ''),
        ApellidoPaterno = LTRIM(RTRIM(ISNULL(ApellidoPaterno, ''))), ApellidoMaterno = NULLIF(LTRIM(RTRIM(ISNULL(ApellidoMaterno, ''))), ''),
        Correo = NULLIF(LTRIM(RTRIM(ISNULL(Correo, ''))), ''), Telefono = LTRIM(RTRIM(ISNULL(Telefono, ''))),
        Direccion = LTRIM(RTRIM(ISNULL(Direccion, ''))), Ocupacion = NULLIF(LTRIM(RTRIM(ISNULL(Ocupacion, ''))), ''),
        DniAlumno = REPLACE(REPLACE(LTRIM(RTRIM(ISNULL(DniAlumno, ''))), '-', ''), ' ', ''),
        Parentesco = LTRIM(RTRIM(ISNULL(Parentesco, ''))),
        Sexo = UPPER(LTRIM(RTRIM(ISNULL(Sexo, '')))),
        FechaNac = TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(FechaNacTxt)), ''), 23);
    UPDATE #f SET Sexo = CASE WHEN Sexo IN ('M', 'MASCULINO', 'HOMBRE') THEN 'M' WHEN Sexo IN ('F', 'FEMENINO', 'MUJER') THEN 'F' ELSE Sexo END;
    UPDATE #f SET Telefono = LEFT(Telefono, 4) + '-' + SUBSTRING(Telefono, 5, 4) WHERE Telefono NOT LIKE '%[^0-9]%' AND LEN(Telefono) = 8;
    UPDATE f SET AluId = a.Alu_Id FROM #f f
        INNER JOIN app.tbPersonas p ON p.Per_Identidad = f.DniAlumno AND p.Per_EsEliminado = 0
        INNER JOIN app.tbAlumnos a ON a.Per_Id = p.Per_Id WHERE f.DniAlumno <> '';
    UPDATE f SET ParId = x.Par_Id FROM #f f INNER JOIN app.tbParentescos x ON x.Par_EsEliminado = 0
        AND x.Par_Descripcion COLLATE Modern_Spanish_CI_AI = f.Parentesco COLLATE Modern_Spanish_CI_AI;

    DECLARE @Parentescos NVARCHAR(MAX) = (SELECT STRING_AGG(Par_Descripcion, ', ') FROM app.tbParentescos WHERE Par_EsEliminado = 0);

    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Identidad', N'Falta la identidad.' FROM #f WHERE Identidad = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Identidad', N'La identidad debe tener 13 dígitos (se escribió "' + Identidad + N'").' FROM #f WHERE Identidad <> '' AND (Identidad LIKE '%[^0-9]%' OR LEN(Identidad) <> 13);
    -- Un mismo encargado puede repetirse (un hijo por fila), pero no con el mismo alumno.
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'DniAlumno', N'Este encargado ya está vinculado a ese alumno en la fila ' + CAST(Primera AS NVARCHAR(10)) + N'.'
        FROM (SELECT Fila, MIN(Fila) OVER (PARTITION BY Identidad, DniAlumno) AS Primera FROM #f WHERE Identidad <> '' AND DniAlumno <> '') x WHERE Fila <> Primera;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'PrimerNombre', N'Falta el primer nombre.' FROM #f WHERE PrimerNombre = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'PrimerNombre', N'El nombre es demasiado largo (máximo 50).' FROM #f WHERE LEN(PrimerNombre) > 50 OR LEN(ISNULL(SegundoNombre, '')) > 50;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'ApellidoPaterno', N'Falta el apellido paterno.' FROM #f WHERE ApellidoPaterno = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'ApellidoPaterno', N'El apellido es demasiado largo (máximo 50).' FROM #f WHERE LEN(ApellidoPaterno) > 50 OR LEN(ISNULL(ApellidoMaterno, '')) > 50;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'FechaNacimiento', N'Fecha de nacimiento no válida ("' + FechaNacTxt + N'"). Use dd/mm/aaaa o aaaa-mm-dd.' FROM #f WHERE ISNULL(FechaNacTxt, '') <> '' AND FechaNac IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'FechaNacimiento', N'La fecha de nacimiento debe ser anterior a hoy.' FROM #f WHERE FechaNac IS NOT NULL AND FechaNac >= CAST(GETDATE() AS DATE);
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Sexo', N'El sexo debe ser M o F (se escribió "' + Sexo + N'").' FROM #f WHERE Sexo NOT IN ('M', 'F');
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Correo', N'El correo no tiene un formato válido.' FROM #f WHERE Correo IS NOT NULL AND (Correo NOT LIKE '_%@_%._%' OR Correo LIKE '% %' OR LEN(Correo) > 150);
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Telefono', N'Falta el teléfono.' FROM #f WHERE Telefono = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Telefono', N'El teléfono debe tener 8 dígitos (formato 0000-0000).' FROM #f WHERE Telefono <> '' AND (LEN(Telefono) > 9 OR LEN(REPLACE(Telefono, '-', '')) < 8 OR REPLACE(Telefono, '-', '') LIKE '%[^0-9]%');
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Direccion', N'La dirección es demasiado larga (máximo 150).' FROM #f WHERE LEN(Direccion) > 150;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Ocupacion', N'La ocupación es demasiado larga (máximo 50).' FROM #f WHERE LEN(ISNULL(Ocupacion, '')) > 50;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'DniAlumno', N'No hay ningún alumno con la identidad ' + DniAlumno + N'.' FROM #f WHERE DniAlumno <> '' AND AluId IS NULL;
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Parentesco', N'Falta el parentesco (obligatorio si se indica el alumno).' FROM #f WHERE DniAlumno <> '' AND Parentesco = '';
    INSERT #e (Fila, Campo, Mensaje) SELECT Fila, 'Parentesco', N'El parentesco "' + Parentesco + N'" no existe. Válidos: ' + ISNULL(@Parentescos, N'(ninguno)') + N'.' FROM #f WHERE Parentesco <> '' AND ParId IS NULL;

    DECLARE @Importadas INT = 0, @Nuevas INT = 0, @Vinculos INT = 0;
    IF @SoloValidar = 0
    BEGIN
        DECLARE @Fila INT, @PerId INT, @EncId INT, @AluId INT, @ParId INT, @Ident NVARCHAR(60), @EraNuevo BIT;
        DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT Fila FROM #f WHERE Fila NOT IN (SELECT Fila FROM #e) ORDER BY Fila;
        OPEN cur; FETCH NEXT FROM cur INTO @Fila;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION;
                SELECT @Ident = Identidad, @AluId = AluId, @ParId = ParId FROM #f WHERE Fila = @Fila;
                SET @PerId = NULL; SET @EncId = NULL; SET @EraNuevo = 0;
                SELECT TOP 1 @PerId = Per_Id FROM app.tbPersonas WHERE Per_Identidad = @Ident AND Per_EsEliminado = 0 ORDER BY Per_Id;
                IF @PerId IS NULL
                BEGIN
                    INSERT INTO app.tbPersonas (Per_Imagen, Per_Identidad, Per_PrimerNombre, Per_SegundoNombre, Per_ApellidoPaterno, Per_ApellidoMaterno,
                                                Per_FechaNacimiento, Per_CorreoElectronico, Per_Telefono, Per_Direccion, Per_Sexo, Per_UsuarioRegistra, Per_FechaRegistra)
                    SELECT '/Content/img/profile/profile-13.jpeg', Identidad, PrimerNombre, SegundoNombre, ApellidoPaterno, ApellidoMaterno,
                           ISNULL(FechaNac, '1900-01-01'), Correo, Telefono, ISNULL(NULLIF(Direccion, ''), N'No indicada'), Sexo, @Usuario, GETDATE()
                    FROM #f WHERE Fila = @Fila;
                    SET @PerId = SCOPE_IDENTITY();
                    SET @EraNuevo = 1;
                END
                SELECT TOP 1 @EncId = Enc_Id FROM app.tbEncargados WHERE Per_Id = @PerId;
                IF @EncId IS NULL
                BEGIN
                    INSERT INTO app.tbEncargados (Per_Id, Enc_Ocupacion) SELECT @PerId, Ocupacion FROM #f WHERE Fila = @Fila;
                    SET @EncId = SCOPE_IDENTITY();
                    SET @Nuevas += 1;
                END
                IF @AluId IS NOT NULL
                BEGIN
                    IF EXISTS (SELECT 1 FROM app.tbEncargados_tbAlumnos WHERE Enc_Id = @EncId AND Alu_Id = @AluId)
                        UPDATE app.tbEncargados_tbAlumnos SET Par_Id = @ParId WHERE Enc_Id = @EncId AND Alu_Id = @AluId;
                    ELSE
                    BEGIN
                        INSERT INTO app.tbEncargados_tbAlumnos (Enc_Id, Alu_Id, Par_Id) VALUES (@EncId, @AluId, @ParId);
                        SET @Vinculos += 1;
                    END
                END
                COMMIT TRANSACTION;
                SET @Importadas += 1;
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
                INSERT #e (Fila, Campo, Mensaje) VALUES (@Fila, 'General', N'No se pudo guardar: ' + ERROR_MESSAGE());
            END CATCH
            FETCH NEXT FROM cur INTO @Fila;
        END
        CLOSE cur; DEALLOCATE cur;
    END

    SELECT Fila, Campo, Mensaje FROM #e ORDER BY Fila, Id;
    SELECT Total = (SELECT COUNT(*) FROM #f),
           ConError = (SELECT COUNT(DISTINCT Fila) FROM #e),
           Validas = (SELECT COUNT(*) FROM #f) - (SELECT COUNT(DISTINCT Fila) FROM #e),
           Importadas = @Importadas, Nuevas = @Nuevas, Vinculos = @Vinculos, SoloValidar = @SoloValidar;
END
GO

/* ───────────── Pantalla: el importador lo usan también RRHH y secretaría (cada tipo exige su permiso en el ADM) ───────────── */
IF NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Importador / Exportador')
    INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
    VALUES (N'Importador / Exportador', 1, 0, N'Seguridad');
GO
INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
CROSS JOIN (VALUES (1), (1003), (1004)) r(Rol_Id)
WHERE p.Pan_Descripcion = N'Importador / Exportador'
  AND NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = r.Rol_Id AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 130 completado.';
GO
