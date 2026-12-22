-- 131: los alumnos retirados (Est_Id 4) dejan de recibir avisos y encuestas de su grado, igual que los graduados (Est_Id 3).
-- Ajusta en sitio las definiciones vigentes que solo excluían a los graduados. Se puede ejecutar varias veces.
SET NOCOUNT ON;

DECLARE @obj SYSNAME, @def NVARCHAR(MAX), @pos INT;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT QUOTENAME(OBJECT_SCHEMA_NAME(object_id)) + '.' + QUOTENAME(OBJECT_NAME(object_id)), definition
    FROM sys.sql_modules
    WHERE OBJECT_NAME(object_id) IN ('FN_Encuesta_Cobertura', 'PR_Portal_Anuncios')
      AND definition LIKE '%Est_Id <> 3%';
OPEN c;
FETCH NEXT FROM c INTO @obj, @def;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @def = REPLACE(@def, 'Est_Id <> 3 -- los graduados ya no reciben avisos de su grado',
                             'Est_Id NOT IN (3, 4) -- graduados y retirados ya no reciben avisos de su grado');
    SET @def = REPLACE(@def, 'Est_Id <> 3', 'Est_Id NOT IN (3, 4)');
    -- CREATE ... -> CREATE OR ALTER ... (solo la primera vez que aparece)
    SET @pos = CHARINDEX('CREATE', @def);
    IF @pos > 0 AND SUBSTRING(@def, @pos, 15) <> 'CREATE OR ALTER'
        SET @def = STUFF(@def, @pos, 6, 'CREATE OR ALTER');
    EXEC sys.sp_executesql @def;
    PRINT 'Actualizado: ' + @obj;
    FETCH NEXT FROM c INTO @obj, @def;
END
CLOSE c; DEALLOCATE c;
GO
