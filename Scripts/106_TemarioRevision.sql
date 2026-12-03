/* =============================================================================
   106 · Temario: revisión y publicación, notas de clase semanales y temario en el portal de padres
         (requiere los scripts 074, 082 y 091; espejo de Skuul: syllabi con estados y revisiones,
         lesson_notes y portal/enrollments/{alumno}/syllabi)

   ESTADOS DEL TEMARIO (Tem_Estado)
     1 Borrador      el docente lo arma; si Coordinación lo devolvió, guarda el comentario en
                     Tem_NotaRevision y se muestra como «Devuelto».
     2 En revisión   el docente lo envió; puede retirarlo para seguir editando.
     3 Publicado     lo aprobó Coordinación o Dirección: cuenta para el avance, el plan de clases,
                     las notas de clase y el portal de padres.
     4 Reemplazado   una revisión nueva se publicó en su lugar (queda de consulta en el historial).
     - Solo se cambian (datos, temas, traer temas, quitar) los temarios en borrador. Para cambiar uno
       publicado se abre una REVISIÓN: un borrador nuevo con los mismos temas (Tem_Revision + 1,
       Tem_RevisionDe). El publicado sigue vigente hasta que la revisión se publica; al publicarla, el
       anterior pasa a Reemplazado y su avance y sus notas de clase pasan a los temas copiados.
     - El revisor (permiso «Supervisar temarios») publica un borrador o uno en revisión y devuelve con
       comentarios uno en revisión. Cada paso queda en app.tbTemarioHistorial y avisa al autor
       (app.tbNotificaciones) cuando lo publican o lo devuelven.
     - Los temarios que ya existían quedan Publicados (migración de este script).

   NOTAS DE CLASE (app.tbTemarioNotasClase, prefijo Tnc_)
     Una por docente, temario publicado, sección (curso + sección + jornada) y semana: objetivos, qué se
     hizo en clase, tareas y observaciones, con el tema del temario (opcional). Estados: borrador →
     enviada → aprobada, o devuelta con comentario. La escribe quien puede marcar el avance de esa
     sección; la edita, envía o quita su autor mientras esté en borrador o devuelta; la aprueba o la
     devuelve el revisor (nadie revisa su propia nota).

   PORTAL DE PADRES
     app.PR_Temario_Portal: temarios PUBLICADOS del año activo de las materias que lleva la sección del
     hijo (app.tbHorarios), con la semana actual, el avance de su sección y el estado de cada tema.

   Cambia (misma firma y mismo resultado, más las reglas de estado): FN_Temario_PuedeMarcar,
   FN_Temarios_Detalle (columnas nuevas al final), PR_tbTemarios_List, _Resumen, _SinTemario,
   _TemasDeHorario, _Validar, _Crear, _Editar, _Eliminar, _Copiar, PR_tbTemarioTemas_Guardar, _Mover,
   _Quitar, PR_tbTemarioAvance_Marcar y _Quitar.
   Permisos: reutiliza «Temario y avance», «Editar temarios», «Supervisar temarios» (revisor: admin y
   director) y «Portal de padres». Se puede ejecutar varias veces. Crear SIEMPRE con QUOTED_IDENTIFIER ON.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- 1 · Estados en app.tbTemarios */
IF COL_LENGTH('app.tbTemarios', 'Tem_Estado') IS NULL
BEGIN
    ALTER TABLE app.tbTemarios ADD
        Tem_Estado       tinyint        NOT NULL CONSTRAINT DF_tbTemarios_Estado DEFAULT (1),
        Tem_Revision     int            NOT NULL CONSTRAINT DF_tbTemarios_Revision DEFAULT (1),
        Tem_RevisionDe   int            NULL CONSTRAINT FK_tbTemarios_RevisionDe REFERENCES app.tbTemarios (Tem_Id),
        Tem_NotaCambio   nvarchar(1000) NULL,
        Tem_EnviadoPor   int            NULL,
        Tem_FechaEnvio   datetime2(0)   NULL,
        Tem_NotaRevision nvarchar(2000) NULL,
        Tem_PublicadoPor int            NULL,
        Tem_FechaPublica datetime2(0)   NULL;

    -- Los temarios que ya existían quedan publicados.
    EXEC (N'UPDATE app.tbTemarios
            SET Tem_Estado = 3, Tem_PublicadoPor = Tem_UsuarioRegistra,
                Tem_FechaPublica = ISNULL(Tem_FechaModifica, Tem_FechaRegistra);');
END
GO

IF OBJECT_ID('app.CK_tbTemarios_Estado') IS NULL
    ALTER TABLE app.tbTemarios ADD CONSTRAINT CK_tbTemarios_Estado CHECK (Tem_Estado IN (1, 2, 3, 4));
GO

IF COL_LENGTH('app.tbTemarios', 'Tem_EsRevisionAbierta') IS NULL
    ALTER TABLE app.tbTemarios ADD Tem_EsRevisionAbierta AS
        (CAST(CASE WHEN Tem_RevisionDe IS NOT NULL AND Tem_Estado IN (1, 2) THEN 1 ELSE 0 END AS bit)) PERSISTED;
GO

-- Un solo temario vigente por materia + grado (+ curso) + semestre + año, más a lo sumo una revisión abierta.
IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('app.tbTemarios') AND name = 'UX_tbTemarios_Activo')
   AND NOT EXISTS (SELECT 1 FROM sys.index_columns ic JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                   JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
                   WHERE i.object_id = OBJECT_ID('app.tbTemarios') AND i.name = 'UX_tbTemarios_Activo' AND c.name = 'Tem_EsRevisionAbierta')
    DROP INDEX UX_tbTemarios_Activo ON app.tbTemarios;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('app.tbTemarios') AND name = 'UX_tbTemarios_Activo')
    CREATE UNIQUE INDEX UX_tbTemarios_Activo ON app.tbTemarios (Mat_Id, Cun_Id, Tem_CurClave, Sem_Id, Tem_Anio, Tem_EsRevisionAbierta)
        WHERE Tem_EsEliminado = 0 AND Tem_Estado <> 4;
GO

/* ---------------------------------------------------------------- 2 · Historial */
IF OBJECT_ID('app.tbTemarioHistorial') IS NULL
BEGIN
    CREATE TABLE app.tbTemarioHistorial
    (
        Teh_Id         int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbTemarioHistorial PRIMARY KEY,
        Tem_Id         int            NOT NULL CONSTRAINT FK_tbTemarioHistorial_tbTemarios REFERENCES app.tbTemarios (Tem_Id),
        Teh_Accion     varchar(12)    NOT NULL,
        Teh_Comentario nvarchar(2000) NULL,
        Teh_Usuario    int            NULL,
        Teh_Fecha      datetime2(0)   NOT NULL CONSTRAINT DF_tbTemarioHistorial_Fecha DEFAULT (SYSDATETIME()),
        CONSTRAINT CK_tbTemarioHistorial_Accion CHECK (Teh_Accion IN ('creado','enviado','retirado','devuelto','publicado','revision','reemplazado'))
    );
    CREATE INDEX IX_tbTemarioHistorial_Temario ON app.tbTemarioHistorial (Tem_Id, Teh_Fecha);
END
GO

-- Los publicados por la migración dejan su paso en el historial (una sola vez).
INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Comentario, Teh_Usuario, Teh_Fecha)
SELECT t.Tem_Id, 'publicado', N'Publicado al activar la revisión de temarios.', t.Tem_PublicadoPor, ISNULL(t.Tem_FechaPublica, t.Tem_FechaRegistra)
FROM app.tbTemarios t
WHERE t.Tem_Estado = 3
  AND NOT EXISTS (SELECT 1 FROM app.tbTemarioHistorial h WHERE h.Tem_Id = t.Tem_Id);
GO

/* ---------------------------------------------------------------- 3 · Notas de clase */
IF OBJECT_ID('app.tbTemarioNotasClase') IS NULL
BEGIN
    CREATE TABLE app.tbTemarioNotasClase
    (
        Tnc_Id                 int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbTemarioNotasClase PRIMARY KEY,
        Tem_Id                 int            NOT NULL CONSTRAINT FK_tbTemarioNotasClase_tbTemarios REFERENCES app.tbTemarios (Tem_Id),
        Tet_Id                 int            NULL     CONSTRAINT FK_tbTemarioNotasClase_tbTemarioTemas REFERENCES app.tbTemarioTemas (Tet_Id),
        Cur_Id                 int            NOT NULL CONSTRAINT FK_tbTemarioNotasClase_tbCursos REFERENCES app.tbCursos (Cur_Id),
        Sec_Id                 int            NOT NULL CONSTRAINT FK_tbTemarioNotasClase_tbSecciones REFERENCES app.tbSecciones (Sec_Id),
        Mda_Id                 int            NOT NULL CONSTRAINT FK_tbTemarioNotasClase_tbModalidades REFERENCES app.tbModalidades (Mda_Id),
        Tnc_Semana             int            NOT NULL,
        Usu_Id                 int            NOT NULL CONSTRAINT FK_tbTemarioNotasClase_Autor REFERENCES seguridad.tbUsuarios (Usu_Id),
        Tnc_Objetivos          nvarchar(2000) NOT NULL,
        Tnc_Actividades        nvarchar(4000) NOT NULL,
        Tnc_Tareas             nvarchar(2000) NULL,
        Tnc_Observaciones      nvarchar(2000) NULL,
        Tnc_Estado             varchar(10)    NOT NULL CONSTRAINT DF_tbTemarioNotasClase_Estado DEFAULT ('borrador'),
        Tnc_FechaEnvio         datetime2(0)   NULL,
        Tnc_RevisadoPor        int            NULL,
        Tnc_FechaRevision      datetime2(0)   NULL,
        Tnc_ComentarioRevision nvarchar(2000) NULL,
        Tnc_EsEliminado        bit            NOT NULL CONSTRAINT DF_tbTemarioNotasClase_EsEliminado DEFAULT (0),
        Tnc_FechaRegistra      datetime2(0)   NOT NULL CONSTRAINT DF_tbTemarioNotasClase_FechaRegistra DEFAULT (SYSDATETIME()),
        Tnc_FechaModifica      datetime2(0)   NULL,
        CONSTRAINT CK_tbTemarioNotasClase_Semana CHECK (Tnc_Semana BETWEEN 1 AND 30),
        CONSTRAINT CK_tbTemarioNotasClase_Estado CHECK (Tnc_Estado IN ('borrador','enviada','aprobada','devuelta'))
    );
    CREATE UNIQUE INDEX UX_tbTemarioNotasClase_Semana ON app.tbTemarioNotasClase (Tem_Id, Cur_Id, Sec_Id, Mda_Id, Usu_Id, Tnc_Semana) WHERE Tnc_EsEliminado = 0;
    CREATE INDEX IX_tbTemarioNotasClase_Estado ON app.tbTemarioNotasClase (Tnc_Estado) WHERE Tnc_EsEliminado = 0;
END
GO

/* ---------------------------------------------------------------- 4 · Funciones */

-- Texto del estado: un borrador con comentario del revisor se muestra como «Devuelto».
CREATE OR ALTER FUNCTION app.FN_Temario_EstadoTexto (@Estado tinyint, @NotaRevision nvarchar(2000))
RETURNS nvarchar(20)
AS
BEGIN
    RETURN CASE @Estado WHEN 1 THEN CASE WHEN @NotaRevision IS NULL THEN N'Borrador' ELSE N'Devuelto' END
                        WHEN 2 THEN N'En revisión' WHEN 3 THEN N'Publicado' WHEN 4 THEN N'Reemplazado' ELSE N'—' END;
END
GO

-- Estado de un temario vivo (NULL si no existe o está quitado).
CREATE OR ALTER FUNCTION app.FN_Temario_Estado (@Tem_Id int)
RETURNS tinyint
AS
BEGIN
    RETURN (SELECT Tem_Estado FROM app.tbTemarios WHERE Tem_Id = @Tem_Id AND Tem_EsEliminado = 0);
END
GO

-- ¿El usuario puede marcar el avance (y escribir notas de clase) de esta sección? Solo en temarios publicados.
CREATE OR ALTER FUNCTION app.FN_Temario_PuedeMarcar (@Usu_Id int, @Tem_Id int, @Cur_Id int, @Sec_Id int, @Mda_Id int)
RETURNS bit
AS
BEGIN
    RETURN CASE WHEN EXISTS (
        SELECT 1
        FROM app.FN_Temarios_Visibles(@Usu_Id) v
        JOIN app.tbTemarios t ON t.Tem_Id = v.Tem_Id
        CROSS JOIN app.FN_Temario_Permisos(@Usu_Id) p
        WHERE v.Tem_Id = @Tem_Id
          AND t.Tem_Estado = 3
          AND (p.Supervisar = 1
               OR EXISTS (SELECT 1 FROM app.tbHorarios h
                          WHERE h.Emp_Id = p.Emp_Id AND h.Mat_Id = t.Mat_Id AND h.Cun_Id = t.Cun_Id
                            AND h.Cur_Id = @Cur_Id AND h.Sec_Id = @Sec_Id AND h.Mda_Id = @Mda_Id
                            AND h.Hor_Año = t.Tem_Anio AND ISNULL(h.Hor_EsEliminado, 0) = 0))
    ) THEN 1 ELSE 0 END;
END
GO

-- Datos de cada temario legible (listado y ficha). Columnas de 091 + estado, revisión y pendientes.
CREATE OR ALTER FUNCTION app.FN_Temarios_Detalle (@Usu_Id int, @Hoy date)
RETURNS TABLE
AS
RETURN
    SELECT t.Tem_Id, t.Mat_Id, app.FN_Temario_Texto(m.Mat_Nombre) AS Materia,
           cn.Niv_Id, app.FN_Temario_Texto(n.Niv_Descripcion) AS Nivel,
           t.Cun_Id, app.FN_Temario_Texto(cn.Cun_Descripcion) AS Grado, ISNULL(cn.Cun_Orden, cn.Cun_Id) AS Cun_Orden,
           t.Cur_Id, app.FN_Temario_Texto(c.Cur_Nombre) AS Curso,
           t.Sem_Id, CONCAT(app.FN_Temario_Texto(s.Sem_Descripcion), N' semestre') AS Semestre,
           t.Tem_Anio, t.Tem_Nombre, t.Tem_Descripcion, app.FN_Temario_InicioEfectivo(t.Tem_Anio, t.Sem_Id, t.Tem_FechaInicio) AS Tem_FechaInicio,
           app.FN_Temario_Semana(app.FN_Temario_InicioEfectivo(t.Tem_Anio, t.Sem_Id, t.Tem_FechaInicio), @Hoy) AS SemanaActual,
           ISNULL(tc.Temas, 0) AS Temas, ISNULL(tc.Semanas, 0) AS Semanas,
           ISNULL(ag.Secciones, 0) AS Secciones,
           -- Solo un temario publicado tiene avance esperado (un borrador o una revisión abierta muestran 0).
           CASE WHEN t.Tem_Estado = 3 THEN ISNULL(ag.AvancePct, 0) ELSE 0 END AS AvancePct,
           CASE WHEN t.Tem_Estado = 3 THEN ISNULL(ag.Atrasadas, 0) ELSE 0 END AS SeccionesAtrasadas,
           v.EsMio, v.PuedeEditar, v.PuedeSupervisar,
           t.Tem_IdOrigen, o.Tem_Nombre AS Origen, o.Tem_Anio AS OrigenAnio,
           app.FN_Temario_NombreUsuario(t.Tem_UsuarioRegistra) AS Registra,
           t.Tem_FechaRegistra, t.Tem_FechaModifica,
           -- 106 · revisión y publicación
           CAST(t.Tem_Estado AS int) AS Tem_Estado, app.FN_Temario_EstadoTexto(t.Tem_Estado, t.Tem_NotaRevision) AS EstadoTexto,
           t.Tem_Revision, t.Tem_RevisionDe, t.Tem_NotaCambio, t.Tem_NotaRevision,
           app.FN_Temario_NombreUsuario(t.Tem_EnviadoPor) AS EnviadoPor, t.Tem_FechaEnvio,
           app.FN_Temario_NombreUsuario(t.Tem_PublicadoPor) AS PublicadoPor, t.Tem_FechaPublica,
           ra.Tem_Id AS RevisionAbiertaId, ra.Tem_Revision AS RevisionAbierta,
           vg.Tem_Id AS VigenteId,
           ISNULL(np.Pendientes, 0) AS NotasPendientes
    FROM app.FN_Temarios_Visibles(@Usu_Id) v
    JOIN app.tbTemarios t ON t.Tem_Id = v.Tem_Id
    JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id
    JOIN app.tbCursosNiveles cn ON cn.Cun_Id = t.Cun_Id
    LEFT JOIN app.tbNivelesEducativos n ON n.Niv_Id = cn.Niv_Id
    LEFT JOIN app.tbCursos c ON c.Cur_Id = t.Cur_Id
    LEFT JOIN app.tbSemestres s ON s.Sem_Id = t.Sem_Id
    LEFT JOIN app.tbTemarios o ON o.Tem_Id = t.Tem_IdOrigen
    OUTER APPLY (SELECT COUNT(*) AS Temas, MAX(x.Tet_Semana) AS Semanas
                 FROM app.tbTemarioTemas x WHERE x.Tem_Id = t.Tem_Id AND x.Tet_EsEliminado = 0) tc
    OUTER APPLY (SELECT COUNT(*) AS Secciones,
                        CAST(ROUND(AVG(CASE WHEN g.Total = 0 THEN 0.0 ELSE g.Dados * 100.0 / g.Total END), 0) AS int) AS AvancePct,
                        SUM(CASE WHEN g.Atrasados > 0 THEN 1 ELSE 0 END) AS Atrasadas
                 FROM app.FN_Temario_AvanceGrupos(t.Tem_Id, @Hoy) g) ag
    OUTER APPLY (SELECT TOP (1) r.Tem_Id, r.Tem_Revision FROM app.tbTemarios r
                 WHERE r.Tem_RevisionDe = t.Tem_Id AND r.Tem_EsEliminado = 0 AND r.Tem_Estado IN (1, 2)) ra
    OUTER APPLY (SELECT TOP (1) p.Tem_Id FROM app.tbTemarios p
                 WHERE t.Tem_Estado = 4 AND p.Tem_EsEliminado = 0 AND p.Tem_Estado = 3
                   AND p.Mat_Id = t.Mat_Id AND p.Cun_Id = t.Cun_Id AND p.Tem_CurClave = t.Tem_CurClave
                   AND p.Sem_Id = t.Sem_Id AND p.Tem_Anio = t.Tem_Anio) vg
    OUTER APPLY (SELECT COUNT(*) AS Pendientes FROM app.tbTemarioNotasClase nc
                 WHERE nc.Tem_Id = t.Tem_Id AND nc.Tnc_EsEliminado = 0 AND nc.Tnc_Estado = 'enviada') np;
GO

-- Aviso dentro del sistema (campana) para un usuario; no avisa a quien hizo el cambio.
CREATE OR ALTER PROCEDURE app.PR_Temario_Avisar
    @Usu_Destino int,
    @Titulo      nvarchar(100),
    @Mensaje     nvarchar(500),
    @Url         varchar(200),
    @Usuario     int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Usu_Destino IS NULL OR @Usu_Destino = ISNULL(@Usuario, 0) RETURN;
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras();
    INSERT INTO app.tbNotificaciones (Usu_Id, Not_Titulo, Not_Mensaje, Not_Tipo, Not_EsLeida, Not_UrlDestino,
                                      Not_FechaEnvio, Not_EsEliminado, Not_UsuarioRegistra, Not_FechaRegistra)
    SELECT u.Usu_Id, LEFT(@Titulo, 100), LEFT(@Mensaje, 500), 'I', 0, @Url, @Ahora, 0, ISNULL(@Usuario, u.Usu_Id), @Ahora
    FROM seguridad.tbUsuarios u
    WHERE u.Usu_Id = @Usu_Destino AND ISNULL(u.Usu_EsActivo, 1) = 1 AND ISNULL(u.Usu_EsEliminado, 0) = 0;
END
GO

/* ---------------------------------------------------------------- 5 · Lecturas que cambian */

-- Biblioteca: los temarios que la persona puede leer, sin los reemplazados (esos se ven en el historial).
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_List
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    SELECT *
    FROM app.FN_Temarios_Detalle(@Usu_Id, @Hoy)
    WHERE Tem_Estado <> 4
    ORDER BY Tem_Anio DESC, Sem_Id DESC, Niv_Id, Cun_Orden, Materia, Tem_Revision;
END
GO

-- Resumen de Dirección: solo los temarios publicados cuentan para el avance esperado.
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Resumen
    @Usu_Id int,
    @Anio   int = NULL,
    @Sem_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temario_Permisos(@Usu_Id) WHERE Supervisar = 1) RETURN;
    SET @Anio = ISNULL(@Anio, app.FN_Temario_AnioActual());

    SELECT t.Tem_Id, t.Tem_Nombre, t.Mat_Id, app.FN_Temario_Texto(m.Mat_Nombre) AS Materia,
           cn.Niv_Id, app.FN_Temario_Texto(n.Niv_Descripcion) AS Nivel,
           t.Cun_Id, app.FN_Temario_Texto(cn.Cun_Descripcion) AS Grado, ISNULL(cn.Cun_Orden, cn.Cun_Id) AS Cun_Orden,
           g.Cur_Id, app.FN_Temario_Texto(c.Cur_Nombre) AS Curso,
           g.Sec_Id, app.FN_Temario_Texto(s.Sec_Descripcion) AS Seccion,
           g.Mda_Id, app.FN_Temario_Texto(md.Mda_Descripcion) AS Jornada,
           t.Sem_Id, t.Tem_Anio,
           g.Total, g.Dados, g.Parciales, g.Omitidos, g.Esperados, g.Atrasados, g.SemanaActual,
           CASE WHEN g.Total = 0 THEN 0 ELSE CAST(ROUND(g.Dados * 100.0 / g.Total, 0) AS int) END AS Pct,
           app.FN_Temario_Semaforo(g.Total, g.SemanaActual, g.Atrasados) AS Semaforo,
           ult.UltimaFecha, ISNULL(d.Docentes, N'') AS Docentes
    FROM app.tbTemarios t
    CROSS APPLY app.FN_Temario_AvanceGrupos(t.Tem_Id, @Hoy) g
    JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id
    JOIN app.tbCursosNiveles cn ON cn.Cun_Id = t.Cun_Id
    LEFT JOIN app.tbNivelesEducativos n ON n.Niv_Id = cn.Niv_Id
    LEFT JOIN app.tbCursos c ON c.Cur_Id = g.Cur_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = g.Sec_Id
    LEFT JOIN app.tbModalidades md ON md.Mda_Id = g.Mda_Id
    OUTER APPLY (SELECT MAX(av.Tav_Fecha) AS UltimaFecha
                 FROM app.tbTemarioAvance av
                 JOIN app.tbTemarioTemas x ON x.Tet_Id = av.Tet_Id AND x.Tet_EsEliminado = 0 AND x.Tem_Id = t.Tem_Id
                 WHERE av.Cur_Id = g.Cur_Id AND av.Sec_Id = g.Sec_Id AND av.Mda_Id = g.Mda_Id) ult
    OUTER APPLY (SELECT STRING_AGG(z.Nombre, N', ') WITHIN GROUP (ORDER BY z.Nombre) AS Docentes
                 FROM (SELECT DISTINCT CONCAT_WS(N' ', p.Per_PrimerNombre, p.Per_ApellidoPaterno) AS Nombre
                       FROM app.tbHorarios h
                       JOIN app.tbEmpleados e ON e.Emp_Id = h.Emp_Id
                       JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
                       WHERE h.Mat_Id = t.Mat_Id AND h.Cun_Id = t.Cun_Id AND h.Hor_Año = t.Tem_Anio
                         AND h.Cur_Id = g.Cur_Id AND h.Sec_Id = g.Sec_Id AND h.Mda_Id = g.Mda_Id
                         AND ISNULL(h.Hor_EsEliminado, 0) = 0) z) d
    WHERE t.Tem_EsEliminado = 0
      AND t.Tem_Estado = 3
      AND t.Tem_Anio = @Anio
      AND (@Sem_Id IS NULL OR t.Sem_Id = @Sem_Id)
    ORDER BY g.Atrasados DESC, CASE WHEN g.Total = 0 THEN 0 ELSE g.Dados * 100.0 / g.Total END, cn.Niv_Id, Cun_Orden, Materia;
END
GO

-- Materias del horario sin temario (un borrador o uno en revisión ya cuenta como "tiene temario").
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_SinTemario
    @Usu_Id int,
    @Anio   int = NULL,
    @Sem_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temario_Permisos(@Usu_Id) WHERE Supervisar = 1) RETURN;
    SET @Anio = ISNULL(@Anio, app.FN_Temario_AnioActual());

    DECLARE @Semestres TABLE (Sem_Id int PRIMARY KEY);
    INSERT INTO @Semestres SELECT Sem_Id FROM app.tbSemestres WHERE ISNULL(Sem_EsEliminado, 0) = 0 AND (@Sem_Id IS NULL OR Sem_Id = @Sem_Id);

    WITH h AS (
        SELECT DISTINCT h.Mat_Id, h.Cun_Id, h.Cur_Id, h.Sec_Id, h.Mda_Id, h.Sem_Id
        FROM app.tbHorarios h
        WHERE h.Hor_Año = @Anio AND ISNULL(h.Hor_EsEliminado, 0) = 0
          AND h.Mat_Id IS NOT NULL AND h.Cun_Id IS NOT NULL AND h.Cur_Id IS NOT NULL AND h.Sec_Id IS NOT NULL AND h.Mda_Id IS NOT NULL
    ),
    porSemestre AS (
        SELECT s.Sem_Id, h.Mat_Id, h.Cun_Id, h.Cur_Id, h.Sec_Id, h.Mda_Id
        FROM @Semestres s
        JOIN h ON h.Sem_Id = s.Sem_Id OR NOT EXISTS (SELECT 1 FROM h x WHERE x.Sem_Id = s.Sem_Id)
    )
    SELECT ps.Sem_Id, CONCAT(app.FN_Temario_Texto(se.Sem_Descripcion), N' semestre') AS Semestre,
           ps.Mat_Id, app.FN_Temario_Texto(m.Mat_Nombre) AS Materia,
           cn.Niv_Id, app.FN_Temario_Texto(n.Niv_Descripcion) AS Nivel,
           ps.Cun_Id, app.FN_Temario_Texto(cn.Cun_Descripcion) AS Grado, ISNULL(cn.Cun_Orden, cn.Cun_Id) AS Cun_Orden,
           COUNT(DISTINCT CONCAT(ps.Cur_Id, '-', ps.Sec_Id, '-', ps.Mda_Id)) AS Secciones
    FROM porSemestre ps
    JOIN app.tbMaterias m ON m.Mat_Id = ps.Mat_Id
    JOIN app.tbCursosNiveles cn ON cn.Cun_Id = ps.Cun_Id
    LEFT JOIN app.tbNivelesEducativos n ON n.Niv_Id = cn.Niv_Id
    LEFT JOIN app.tbSemestres se ON se.Sem_Id = ps.Sem_Id
    WHERE NOT EXISTS (SELECT 1 FROM app.tbTemarios t
                      WHERE t.Tem_EsEliminado = 0 AND t.Tem_Estado <> 4 AND t.Mat_Id = ps.Mat_Id AND t.Cun_Id = ps.Cun_Id
                        AND t.Sem_Id = ps.Sem_Id AND t.Tem_Anio = @Anio
                        AND (t.Cur_Id IS NULL OR t.Cur_Id = ps.Cur_Id))
    GROUP BY ps.Sem_Id, se.Sem_Descripcion, ps.Mat_Id, m.Mat_Nombre, cn.Niv_Id, n.Niv_Descripcion, ps.Cun_Id, cn.Cun_Descripcion, cn.Cun_Orden, cn.Cun_Id
    ORDER BY ps.Sem_Id, cn.Niv_Id, ISNULL(cn.Cun_Orden, cn.Cun_Id), app.FN_Temario_Texto(m.Mat_Nombre);
END
GO

-- Temas del temario PUBLICADO de un horario para una semana ("Plan de clases").
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_TemasDeHorario
    @Hor_Id int,
    @Semana int,
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Emp_Id int, @Supervisar bit, @Ver bit;
    SELECT @Emp_Id = Emp_Id, @Supervisar = Supervisar, @Ver = Ver FROM app.FN_Temario_Permisos(@Usu_Id);
    IF @Emp_Id IS NULL AND ISNULL(@Supervisar, 0) = 0 RETURN;

    SELECT TOP (20) x.Tet_Id, x.Tem_Id, t.Tem_Nombre, x.Tet_Semana, x.Tet_Orden, x.Tet_Titulo, x.Tet_Objetivos, x.Tet_Contenido, x.Tet_Recursos
    FROM app.tbHorarios h
    JOIN app.tbTemarios t
      ON t.Tem_EsEliminado = 0 AND t.Tem_Estado = 3 AND t.Mat_Id = h.Mat_Id AND t.Cun_Id = h.Cun_Id AND t.Tem_Anio = h.Hor_Año
     AND t.Sem_Id = h.Sem_Id AND (t.Cur_Id IS NULL OR t.Cur_Id = h.Cur_Id)
    JOIN app.tbTemarioTemas x ON x.Tem_Id = t.Tem_Id AND x.Tet_EsEliminado = 0 AND x.Tet_Semana = @Semana
    WHERE h.Hor_Id = @Hor_Id
      AND ISNULL(h.Hor_EsEliminado, 0) = 0
      AND (@Supervisar = 1 OR h.Emp_Id = @Emp_Id OR (@Ver = 1 AND EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usu_Id) v WHERE v.Tem_Id = t.Tem_Id)))
    ORDER BY x.Tet_Orden, x.Tet_Id;
END
GO

/* ---------------------------------------------------------------- 6 · Escrituras que cambian */

-- Reglas comunes al crear un temario; un temario reemplazado ya no ocupa su lugar.
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Validar
    @Mat_Id          int,
    @Cun_Id          int,
    @Cur_Id          int,
    @Sem_Id          int,
    @Tem_Anio        int,
    @Tem_Nombre      nvarchar(150),
    @Tem_Descripcion nvarchar(max),
    @Tem_FechaInicio date,
    @Usuario         int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Emp_Id int, @Editar bit, @Supervisar bit;
    SELECT @Emp_Id = Emp_Id, @Editar = Editar, @Supervisar = Supervisar FROM app.FN_Temario_Permisos(@Usuario);

    IF ISNULL(@Editar, 0) = 0
        THROW 50040, N'No tiene permiso para crear temarios.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbMaterias WHERE Mat_Id = @Mat_Id AND ISNULL(Mat_EsEliminado, 0) = 0)
        THROW 50041, N'Elija la materia.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbCursosNiveles WHERE Cun_Id = @Cun_Id AND ISNULL(Cun_EsEliminado, 0) = 0)
        THROW 50042, N'Elija el grado.', 1;
    IF @Cur_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbCursos c JOIN app.tbCursosNiveles cn ON cn.Cun_Id = @Cun_Id
                                           WHERE c.Cur_Id = @Cur_Id AND ISNULL(c.Cur_EsEliminado, 0) = 0 AND c.Niv_Id = cn.Niv_Id)
        THROW 50043, N'El curso elegido no es del nivel de ese grado.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbSemestres WHERE Sem_Id = @Sem_Id AND ISNULL(Sem_EsEliminado, 0) = 0)
        THROW 50044, N'Elija el semestre.', 1;
    IF @Tem_Anio IS NULL OR @Tem_Anio NOT BETWEEN 2000 AND 2100
        THROW 50045, N'Indique el año del temario.', 1;
    IF LTRIM(RTRIM(ISNULL(@Tem_Nombre, N''))) = N''
        THROW 50046, N'Escriba el nombre del temario.', 1;
    IF LEN(@Tem_Nombre) > 150
        THROW 50046, N'El nombre admite hasta 150 caracteres.', 1;
    IF LEN(@Tem_Descripcion) > 2000
        THROW 50047, N'La descripción admite hasta 2000 caracteres.', 1;
    IF @Tem_FechaInicio IS NULL
        THROW 50048, N'Indique cuándo empiezan las clases del semestre.', 1;
    IF YEAR(@Tem_FechaInicio) <> @Tem_Anio
        THROW 50048, N'El inicio de clases debe ser una fecha del mismo año del temario.', 1;
    IF @Supervisar = 0 AND app.FN_Temario_Imparte(@Emp_Id, @Mat_Id, @Cun_Id, @Cur_Id, @Tem_Anio) = 0
        THROW 50049, N'Solo puede crear temarios de las materias que imparte en ese grado.', 1;
    IF EXISTS (SELECT 1 FROM app.tbTemarios WITH (UPDLOCK, HOLDLOCK)
               WHERE Tem_EsEliminado = 0 AND Tem_Estado <> 4 AND Mat_Id = @Mat_Id AND Cun_Id = @Cun_Id AND Sem_Id = @Sem_Id AND Tem_Anio = @Tem_Anio
                 AND (Cur_Id IS NULL OR @Cur_Id IS NULL OR Cur_Id = @Cur_Id))
        THROW 50050, N'Ya existe un temario de esa materia para ese grado, semestre y año. Ábralo desde la biblioteca o cópielo a otro semestre.', 1;
END
GO

-- Crear un temario vacío (queda en borrador). Devuelve su Id.
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Crear
    @Mat_Id          int,
    @Cun_Id          int,
    @Cur_Id          int = NULL,
    @Sem_Id          int,
    @Tem_Anio        int,
    @Tem_Nombre      nvarchar(150),
    @Tem_Descripcion nvarchar(max) = NULL,
    @Tem_FechaInicio date,
    @Usuario         int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tem_Nombre = LTRIM(RTRIM(ISNULL(@Tem_Nombre, N'')));
    SET @Tem_FechaInicio = app.FN_Temario_InicioEfectivo(@Tem_Anio, @Sem_Id, @Tem_FechaInicio);
    SET @Tem_Descripcion = NULLIF(LTRIM(RTRIM(@Tem_Descripcion)), N'');
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras(), @Tem_Id int;

    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC app.PR_tbTemarios_Validar @Mat_Id, @Cun_Id, @Cur_Id, @Sem_Id, @Tem_Anio, @Tem_Nombre, @Tem_Descripcion, @Tem_FechaInicio, @Usuario;

        INSERT INTO app.tbTemarios (Mat_Id, Cun_Id, Cur_Id, Sem_Id, Tem_Anio, Tem_Nombre, Tem_Descripcion, Tem_FechaInicio,
                                    Tem_Estado, Tem_UsuarioRegistra, Tem_FechaRegistra)
        VALUES (@Mat_Id, @Cun_Id, @Cur_Id, @Sem_Id, @Tem_Anio, @Tem_Nombre, @Tem_Descripcion, @Tem_FechaInicio, 1, @Usuario, @Ahora);
        SET @Tem_Id = CAST(SCOPE_IDENTITY() AS int);
        INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Usuario, Teh_Fecha) VALUES (@Tem_Id, 'creado', @Usuario, @Ahora);
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Tem_Id AS Id, @Tem_Id AS Tem_Id, 0 AS Cantidad;
END
GO

-- Cambiar nombre, descripción e inicio de clases (solo en borrador).
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Editar
    @Tem_Id          int,
    @Tem_Nombre      nvarchar(150),
    @Tem_Descripcion nvarchar(max) = NULL,
    @Tem_FechaInicio date,
    @Usuario         int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tem_Nombre = LTRIM(RTRIM(ISNULL(@Tem_Nombre, N'')));
    SET @Tem_Descripcion = NULLIF(LTRIM(RTRIM(@Tem_Descripcion)), N'');
    SELECT @Tem_FechaInicio = app.FN_Temario_InicioEfectivo(Tem_Anio, Sem_Id, @Tem_FechaInicio) FROM app.tbTemarios WHERE Tem_Id = @Tem_Id;

    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id AND PuedeEditar = 1)
        THROW 50051, N'No puede editar este temario: solo los de las materias que imparte.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 1
        THROW 50067, N'Solo se cambia un temario en borrador. Para cambiar uno publicado, abra una revisión.', 1;
    IF @Tem_Nombre = N''
        THROW 50046, N'Escriba el nombre del temario.', 1;
    IF LEN(@Tem_Nombre) > 150
        THROW 50046, N'El nombre admite hasta 150 caracteres.', 1;
    IF LEN(@Tem_Descripcion) > 2000
        THROW 50047, N'La descripción admite hasta 2000 caracteres.', 1;
    IF @Tem_FechaInicio IS NULL
        THROW 50048, N'Indique cuándo empiezan las clases del semestre.', 1;
    IF YEAR(@Tem_FechaInicio) <> (SELECT Tem_Anio FROM app.tbTemarios WHERE Tem_Id = @Tem_Id)
        THROW 50048, N'El inicio de clases debe ser una fecha del mismo año del temario.', 1;

    UPDATE app.tbTemarios
    SET Tem_Nombre = @Tem_Nombre, Tem_Descripcion = @Tem_Descripcion, Tem_FechaInicio = @Tem_FechaInicio,
        Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = app.FN_AhoraHonduras()
    WHERE Tem_Id = @Tem_Id AND Tem_EsEliminado = 0;

    SELECT @Tem_Id AS Id, @Tem_Id AS Tem_Id, 0 AS Cantidad;
END
GO

-- Quitar un temario: solo un borrador (también una revisión sin publicar). El publicado sigue vigente.
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Eliminar
    @Tem_Id  int,
    @Usuario int
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id AND PuedeEditar = 1)
        THROW 50051, N'No puede quitar este temario: solo los de las materias que imparte.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 1
        THROW 50069, N'Solo se puede quitar un temario en borrador. Si está en revisión, retírelo primero.', 1;

    UPDATE app.tbTemarios
    SET Tem_EsEliminado = 1, Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = app.FN_AhoraHonduras()
    WHERE Tem_Id = @Tem_Id AND Tem_EsEliminado = 0;

    SELECT @Tem_Id AS Id, @Tem_Id AS Tem_Id, 0 AS Cantidad;
END
GO

-- Copiar los temas de un temario: sin destino crea un borrador nuevo; con destino (en borrador) agrega los temas al final.
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Copiar
    @Tem_IdOrigen    int,
    @Tem_IdDestino   int = NULL,
    @Sem_Id          int = NULL,
    @Tem_Anio        int = NULL,
    @Tem_Nombre      nvarchar(150) = NULL,
    @Tem_FechaInicio date = NULL,
    @Usuario         int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tem_Nombre = LTRIM(RTRIM(ISNULL(@Tem_Nombre, N'')));
    IF @Tem_IdDestino IS NULL SET @Tem_FechaInicio = app.FN_Temario_InicioEfectivo(@Tem_Anio, @Sem_Id, @Tem_FechaInicio);
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras(), @Copiados int = 0, @Base int = 0, @Nuevo bit = 0;
    DECLARE @Mat_Id int, @Cun_Id int, @Cur_Id int, @Descripcion nvarchar(2000);

    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_IdOrigen)
        THROW 50052, N'No encontramos el temario que quiere copiar.', 1;
    SELECT @Mat_Id = Mat_Id, @Cun_Id = Cun_Id, @Cur_Id = Cur_Id, @Descripcion = Tem_Descripcion
    FROM app.tbTemarios WHERE Tem_Id = @Tem_IdOrigen;
    IF NOT EXISTS (SELECT 1 FROM app.tbTemarioTemas WHERE Tem_Id = @Tem_IdOrigen AND Tet_EsEliminado = 0)
        THROW 50053, N'El temario de origen todavía no tiene temas para copiar.', 1;

    IF @Tem_IdDestino IS NOT NULL
    BEGIN
        IF @Tem_IdDestino = @Tem_IdOrigen
            THROW 50054, N'Elija un temario distinto para traer los temas.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_IdDestino AND PuedeEditar = 1)
            THROW 50051, N'No puede editar este temario: solo los de las materias que imparte.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbTemarios WHERE Tem_Id = @Tem_IdDestino AND Mat_Id = @Mat_Id)
            THROW 50054, N'Solo se pueden traer temas de un temario de la misma materia.', 1;
        IF app.FN_Temario_Estado(@Tem_IdDestino) <> 1
            THROW 50067, N'Solo se cambia un temario en borrador. Para cambiar uno publicado, abra una revisión.', 1;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Tem_IdDestino IS NULL
        BEGIN
            IF @Tem_Nombre = N''
                SELECT @Tem_Nombre = LEFT(CONCAT(app.FN_Temario_Texto(m.Mat_Nombre), N' · ', app.FN_Temario_Texto(cn.Cun_Descripcion), N' · ',
                                                 app.FN_Temario_Texto(s.Sem_Descripcion), N' semestre ', @Tem_Anio), 150)
                FROM app.tbMaterias m, app.tbCursosNiveles cn, app.tbSemestres s
                WHERE m.Mat_Id = @Mat_Id AND cn.Cun_Id = @Cun_Id AND s.Sem_Id = @Sem_Id;

            EXEC app.PR_tbTemarios_Validar @Mat_Id, @Cun_Id, @Cur_Id, @Sem_Id, @Tem_Anio, @Tem_Nombre, @Descripcion, @Tem_FechaInicio, @Usuario;

            INSERT INTO app.tbTemarios (Mat_Id, Cun_Id, Cur_Id, Sem_Id, Tem_Anio, Tem_Nombre, Tem_Descripcion, Tem_FechaInicio,
                                        Tem_IdOrigen, Tem_Estado, Tem_UsuarioRegistra, Tem_FechaRegistra)
            VALUES (@Mat_Id, @Cun_Id, @Cur_Id, @Sem_Id, @Tem_Anio, @Tem_Nombre, @Descripcion, @Tem_FechaInicio,
                    @Tem_IdOrigen, 1, @Usuario, @Ahora);
            SET @Tem_IdDestino = CAST(SCOPE_IDENTITY() AS int);
            SET @Nuevo = 1;
        END
        ELSE
            SELECT @Base = ISNULL(MAX(Tet_Orden), 0) FROM app.tbTemarioTemas WITH (UPDLOCK, HOLDLOCK) WHERE Tem_Id = @Tem_IdDestino;

        IF (SELECT COUNT(*) FROM app.tbTemarioTemas WHERE Tem_Id = @Tem_IdDestino AND Tet_EsEliminado = 0)
           + (SELECT COUNT(*) FROM app.tbTemarioTemas WHERE Tem_Id = @Tem_IdOrigen AND Tet_EsEliminado = 0) > 300
            THROW 50055, N'Un temario admite hasta 300 temas.', 1;

        INSERT INTO app.tbTemarioTemas (Tem_Id, Tet_Semana, Tet_Orden, Tet_Titulo, Tet_Objetivos, Tet_Contenido, Tet_Recursos,
                                        Tet_IdOrigen, Tet_UsuarioRegistra, Tet_FechaRegistra)
        SELECT @Tem_IdDestino, x.Tet_Semana, @Base + ROW_NUMBER() OVER (ORDER BY x.Tet_Semana, x.Tet_Orden, x.Tet_Id),
               x.Tet_Titulo, x.Tet_Objetivos, x.Tet_Contenido, x.Tet_Recursos, x.Tet_Id, @Usuario, @Ahora
        FROM app.tbTemarioTemas x
        WHERE x.Tem_Id = @Tem_IdOrigen AND x.Tet_EsEliminado = 0;
        SET @Copiados = @@ROWCOUNT;

        IF @Nuevo = 1
            INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Comentario, Teh_Usuario, Teh_Fecha)
            SELECT @Tem_IdDestino, 'creado', LEFT(CONCAT(N'Copiado de «', o.Tem_Nombre, N'» (', o.Tem_Anio, N').'), 2000), @Usuario, @Ahora
            FROM app.tbTemarios o WHERE o.Tem_Id = @Tem_IdOrigen;
        ELSE
            UPDATE app.tbTemarios SET Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora WHERE Tem_Id = @Tem_IdDestino;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Tem_IdDestino AS Id, @Tem_IdDestino AS Tem_Id, @Copiados AS Cantidad;
END
GO

-- Agregar (@Tet_Id = 0) o editar un tema (solo en borrador).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioTemas_Guardar
    @Tet_Id        int = 0,
    @Tem_Id        int,
    @Tet_Semana    int,
    @Tet_Titulo    nvarchar(200),
    @Tet_Objetivos nvarchar(max) = NULL,
    @Tet_Contenido nvarchar(max) = NULL,
    @Tet_Recursos  nvarchar(max) = NULL,
    @Usuario       int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tet_Titulo = LTRIM(RTRIM(ISNULL(@Tet_Titulo, N'')));
    SET @Tet_Objetivos = NULLIF(LTRIM(RTRIM(@Tet_Objetivos)), N'');
    SET @Tet_Contenido = NULLIF(LTRIM(RTRIM(@Tet_Contenido)), N'');
    SET @Tet_Recursos = NULLIF(LTRIM(RTRIM(@Tet_Recursos)), N'');
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras(), @SemanaAntes int;

    IF ISNULL(@Tet_Id, 0) > 0
    BEGIN
        SELECT @Tem_Id = Tem_Id, @SemanaAntes = Tet_Semana FROM app.tbTemarioTemas WHERE Tet_Id = @Tet_Id AND Tet_EsEliminado = 0;
        IF @SemanaAntes IS NULL
            THROW 50056, N'Ese tema ya no existe: recargue la página.', 1;
    END
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id AND PuedeEditar = 1)
        THROW 50051, N'No puede editar este temario: solo los de las materias que imparte.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 1
        THROW 50067, N'Solo se cambia un temario en borrador. Para cambiar uno publicado, abra una revisión.', 1;
    IF @Tet_Semana IS NULL OR @Tet_Semana NOT BETWEEN 1 AND 30
        THROW 50057, N'La semana debe ser un número del 1 al 30.', 1;
    IF @Tet_Titulo = N''
        THROW 50058, N'Escriba el título del tema.', 1;
    IF LEN(@Tet_Titulo) > 200
        THROW 50058, N'El título admite hasta 200 caracteres.', 1;
    IF LEN(@Tet_Objetivos) > 2000
        THROW 50059, N'Los objetivos admiten hasta 2000 caracteres.', 1;
    IF LEN(@Tet_Contenido) > 4000
        THROW 50059, N'El contenido admite hasta 4000 caracteres.', 1;
    IF LEN(@Tet_Recursos) > 1000
        THROW 50059, N'Los recursos admiten hasta 1000 caracteres.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @Orden int = (SELECT ISNULL(MAX(Tet_Orden), 0) + 1 FROM app.tbTemarioTemas WITH (UPDLOCK, HOLDLOCK) WHERE Tem_Id = @Tem_Id);

        IF ISNULL(@Tet_Id, 0) = 0
        BEGIN
            IF (SELECT COUNT(*) FROM app.tbTemarioTemas WHERE Tem_Id = @Tem_Id AND Tet_EsEliminado = 0) >= 300
                THROW 50055, N'Un temario admite hasta 300 temas.', 1;
            INSERT INTO app.tbTemarioTemas (Tem_Id, Tet_Semana, Tet_Orden, Tet_Titulo, Tet_Objetivos, Tet_Contenido, Tet_Recursos,
                                            Tet_UsuarioRegistra, Tet_FechaRegistra)
            VALUES (@Tem_Id, @Tet_Semana, @Orden, @Tet_Titulo, @Tet_Objetivos, @Tet_Contenido, @Tet_Recursos, @Usuario, @Ahora);
            SET @Tet_Id = CAST(SCOPE_IDENTITY() AS int);
        END
        ELSE
            UPDATE app.tbTemarioTemas
            SET Tet_Semana = @Tet_Semana,
                Tet_Orden = CASE WHEN @Tet_Semana <> @SemanaAntes THEN @Orden ELSE Tet_Orden END,
                Tet_Titulo = @Tet_Titulo, Tet_Objetivos = @Tet_Objetivos, Tet_Contenido = @Tet_Contenido, Tet_Recursos = @Tet_Recursos,
                Tet_UsuarioModifica = @Usuario, Tet_FechaModifica = @Ahora
            WHERE Tet_Id = @Tet_Id;

        UPDATE app.tbTemarios SET Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora WHERE Tem_Id = @Tem_Id;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Tet_Id AS Id, @Tem_Id AS Tem_Id, 0 AS Cantidad;
END
GO

-- Subir o bajar un tema dentro de su semana (solo en borrador).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioTemas_Mover
    @Tet_Id    int,
    @Direccion varchar(6),
    @Usuario   int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Tem_Id int, @Semana int, @Orden int, @Vecino int, @OrdenVecino int;
    SELECT @Tem_Id = Tem_Id, @Semana = Tet_Semana, @Orden = Tet_Orden FROM app.tbTemarioTemas WHERE Tet_Id = @Tet_Id AND Tet_EsEliminado = 0;

    IF @Tem_Id IS NULL
        THROW 50056, N'Ese tema ya no existe: recargue la página.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id AND PuedeEditar = 1)
        THROW 50051, N'No puede editar este temario: solo los de las materias que imparte.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 1
        THROW 50067, N'Solo se cambia un temario en borrador. Para cambiar uno publicado, abra una revisión.', 1;
    IF @Direccion NOT IN ('arriba', 'abajo')
        THROW 50060, N'Indique si el tema sube o baja.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;
        IF @Direccion = 'arriba'
            SELECT TOP (1) @Vecino = Tet_Id, @OrdenVecino = Tet_Orden FROM app.tbTemarioTemas WITH (UPDLOCK)
            WHERE Tem_Id = @Tem_Id AND Tet_Semana = @Semana AND Tet_EsEliminado = 0 AND Tet_Orden < @Orden
            ORDER BY Tet_Orden DESC;
        ELSE
            SELECT TOP (1) @Vecino = Tet_Id, @OrdenVecino = Tet_Orden FROM app.tbTemarioTemas WITH (UPDLOCK)
            WHERE Tem_Id = @Tem_Id AND Tet_Semana = @Semana AND Tet_EsEliminado = 0 AND Tet_Orden > @Orden
            ORDER BY Tet_Orden;

        IF @Vecino IS NOT NULL
        BEGIN
            UPDATE app.tbTemarioTemas SET Tet_Orden = @OrdenVecino, Tet_UsuarioModifica = @Usuario, Tet_FechaModifica = app.FN_AhoraHonduras() WHERE Tet_Id = @Tet_Id;
            UPDATE app.tbTemarioTemas SET Tet_Orden = @Orden WHERE Tet_Id = @Vecino;
        END
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Tet_Id AS Id, @Tem_Id AS Tem_Id, CASE WHEN @Vecino IS NULL THEN 0 ELSE 1 END AS Cantidad;
END
GO

-- Quitar un tema (solo en borrador; borrado lógico).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioTemas_Quitar
    @Tet_Id  int,
    @Usuario int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Tem_Id int = (SELECT Tem_Id FROM app.tbTemarioTemas WHERE Tet_Id = @Tet_Id AND Tet_EsEliminado = 0);
    IF @Tem_Id IS NULL
        THROW 50056, N'Ese tema ya no existe: recargue la página.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id AND PuedeEditar = 1)
        THROW 50051, N'No puede editar este temario: solo los de las materias que imparte.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 1
        THROW 50067, N'Solo se cambia un temario en borrador. Para cambiar uno publicado, abra una revisión.', 1;

    UPDATE app.tbTemarioTemas
    SET Tet_EsEliminado = 1, Tet_UsuarioModifica = @Usuario, Tet_FechaModifica = app.FN_AhoraHonduras()
    WHERE Tet_Id = @Tet_Id;

    SELECT @Tet_Id AS Id, @Tem_Id AS Tem_Id, (SELECT COUNT(*) FROM app.tbTemarioAvance WHERE Tet_Id = @Tet_Id) AS Cantidad;
END
GO

-- Marcar el avance de un tema en una sección (solo en temarios publicados).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioAvance_Marcar
    @Tet_Id     int,
    @Cur_Id     int,
    @Sec_Id     int,
    @Mda_Id     int,
    @Tav_Estado varchar(10),
    @Tav_Fecha  date = NULL,
    @Tav_Nota   nvarchar(max) = NULL,
    @Usuario    int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tav_Nota = NULLIF(LTRIM(RTRIM(@Tav_Nota)), N'');
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras(), @Tem_Id int, @Inicio date, @Anio int, @Tav_Id int;
    SELECT @Tem_Id = t.Tem_Id, @Inicio = app.FN_Temario_InicioEfectivo(t.Tem_Anio, t.Sem_Id, t.Tem_FechaInicio), @Anio = t.Tem_Anio
    FROM app.tbTemarioTemas x JOIN app.tbTemarios t ON t.Tem_Id = x.Tem_Id AND t.Tem_EsEliminado = 0
    WHERE x.Tet_Id = @Tet_Id AND x.Tet_EsEliminado = 0;

    IF @Tem_Id IS NULL OR NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id)
        THROW 50061, N'Ese tema ya no existe o no tiene acceso a su temario.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 3
        THROW 50068, N'El avance se marca solo en temarios publicados.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temario_Grupos(@Tem_Id) WHERE Cur_Id = @Cur_Id AND Sec_Id = @Sec_Id AND Mda_Id = @Mda_Id)
        THROW 50062, N'Esa sección no lleva esta materia en el horario del año.', 1;
    IF app.FN_Temario_PuedeMarcar(@Usuario, @Tem_Id, @Cur_Id, @Sec_Id, @Mda_Id) = 0
        THROW 50063, N'Solo puede marcar el avance de las secciones a las que da esta materia.', 1;
    IF @Tav_Estado IS NULL OR @Tav_Estado NOT IN ('dado', 'parcial', 'omitido')
        THROW 50064, N'Elija si el tema se dio, se dio en parte o se omitió.', 1;
    IF @Tav_Estado = 'omitido'
        SET @Tav_Fecha = NULL;
    ELSE
    BEGIN
        IF @Tav_Fecha IS NULL
            THROW 50065, N'Indique la fecha en que se dio el tema.', 1;
        IF @Tav_Fecha > CAST(@Ahora AS date)
            THROW 50065, N'La fecha no puede ser futura.', 1;
        IF @Tav_Fecha < @Inicio
            THROW 50065, N'La fecha no puede ser antes del inicio de clases del temario.', 1;
        IF YEAR(@Tav_Fecha) <> @Anio
            THROW 50065, N'La fecha debe ser del año del temario.', 1;
    END
    IF LEN(@Tav_Nota) > 1000
        THROW 50066, N'La nota de clase admite hasta 1000 caracteres.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Tav_Id = Tav_Id FROM app.tbTemarioAvance WITH (UPDLOCK, HOLDLOCK)
        WHERE Tet_Id = @Tet_Id AND Cur_Id = @Cur_Id AND Sec_Id = @Sec_Id AND Mda_Id = @Mda_Id;

        IF @Tav_Id IS NULL
        BEGIN
            INSERT INTO app.tbTemarioAvance (Tet_Id, Cur_Id, Sec_Id, Mda_Id, Tav_Estado, Tav_Fecha, Tav_Nota, Tav_UsuarioRegistra, Tav_FechaRegistra)
            VALUES (@Tet_Id, @Cur_Id, @Sec_Id, @Mda_Id, @Tav_Estado, @Tav_Fecha, @Tav_Nota, @Usuario, @Ahora);
            SET @Tav_Id = CAST(SCOPE_IDENTITY() AS int);
        END
        ELSE
            UPDATE app.tbTemarioAvance
            SET Tav_Estado = @Tav_Estado, Tav_Fecha = @Tav_Fecha, Tav_Nota = @Tav_Nota,
                Tav_UsuarioModifica = @Usuario, Tav_FechaModifica = @Ahora
            WHERE Tav_Id = @Tav_Id;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Tav_Id AS Id, @Tem_Id AS Tem_Id, 1 AS Cantidad;
END
GO

-- Quitar la marca de avance de un tema en una sección (solo en temarios publicados).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioAvance_Quitar
    @Tet_Id  int,
    @Cur_Id  int,
    @Sec_Id  int,
    @Mda_Id  int,
    @Usuario int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Tem_Id int = (SELECT x.Tem_Id FROM app.tbTemarioTemas x JOIN app.tbTemarios t ON t.Tem_Id = x.Tem_Id AND t.Tem_EsEliminado = 0
                           WHERE x.Tet_Id = @Tet_Id AND x.Tet_EsEliminado = 0);
    IF @Tem_Id IS NULL OR NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id)
        THROW 50061, N'Ese tema ya no existe o no tiene acceso a su temario.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 3
        THROW 50068, N'El avance se marca solo en temarios publicados.', 1;
    IF app.FN_Temario_PuedeMarcar(@Usuario, @Tem_Id, @Cur_Id, @Sec_Id, @Mda_Id) = 0
        THROW 50063, N'Solo puede marcar el avance de las secciones a las que da esta materia.', 1;

    DELETE FROM app.tbTemarioAvance WHERE Tet_Id = @Tet_Id AND Cur_Id = @Cur_Id AND Sec_Id = @Sec_Id AND Mda_Id = @Mda_Id;
    DECLARE @Quitadas int = @@ROWCOUNT;

    SELECT @Tet_Id AS Id, @Tem_Id AS Tem_Id, @Quitadas AS Cantidad;
END
GO

/* ---------------------------------------------------------------- 7 · Flujo de revisión */

-- @Accion: enviar · retirar · publicar · devolver (con @Comentario) · revisar (abre una revisión; @Comentario = qué cambia).
-- Devuelve el temario resultante (con «revisar», la revisión nueva).
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_Flujo
    @Tem_Id     int,
    @Accion     varchar(10),
    @Comentario nvarchar(max) = NULL,
    @Usuario    int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Comentario = NULLIF(LTRIM(RTRIM(@Comentario)), N'');
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras(), @Editar bit, @Revisar bit, @Estado tinyint, @RevisionDe int,
            @Autor int, @Nombre nvarchar(150), @Resultado int = @Tem_Id, @Cantidad int = 0, @Url varchar(200);

    SELECT @Editar = v.PuedeEditar, @Revisar = v.PuedeSupervisar FROM app.FN_Temarios_Visibles(@Usuario) v WHERE v.Tem_Id = @Tem_Id;
    IF @Editar IS NULL
        THROW 50070, N'No encontramos el temario o no tiene acceso a él.', 1;
    IF @Accion IS NULL OR @Accion NOT IN ('enviar', 'retirar', 'publicar', 'devolver', 'revisar')
        THROW 50071, N'Acción desconocida.', 1;
    IF LEN(@Comentario) > 2000
        THROW 50072, N'El comentario admite hasta 2000 caracteres.', 1;
    IF @Accion = 'revisar' AND LEN(@Comentario) > 1000
        THROW 50072, N'Qué cambia y por qué admite hasta 1000 caracteres.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Estado = Tem_Estado, @RevisionDe = Tem_RevisionDe, @Autor = Tem_EnviadoPor, @Nombre = Tem_Nombre
        FROM app.tbTemarios WITH (UPDLOCK, HOLDLOCK) WHERE Tem_Id = @Tem_Id AND Tem_EsEliminado = 0;

        IF @Accion IN ('enviar', 'retirar', 'revisar') AND @Editar = 0
            THROW 50073, N'Solo quien da la materia (o Coordinación) puede hacer este cambio.', 1;
        IF @Accion IN ('publicar', 'devolver') AND @Revisar = 0
            THROW 50076, N'Solo Coordinación o Dirección revisa y publica temarios.', 1;

        IF @Accion = 'enviar'
        BEGIN
            IF @Estado <> 1
                THROW 50074, N'Solo un temario en borrador se puede enviar a revisión.', 1;
            IF NOT EXISTS (SELECT 1 FROM app.tbTemarioTemas WHERE Tem_Id = @Tem_Id AND Tet_EsEliminado = 0)
                THROW 50075, N'Agregue al menos un tema antes de enviar el temario a revisión.', 1;
            UPDATE app.tbTemarios SET Tem_Estado = 2, Tem_EnviadoPor = @Usuario, Tem_FechaEnvio = @Ahora,
                                      Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora
            WHERE Tem_Id = @Tem_Id;
            INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Comentario, Teh_Usuario, Teh_Fecha) VALUES (@Tem_Id, 'enviado', @Comentario, @Usuario, @Ahora);
        END
        ELSE IF @Accion = 'retirar'
        BEGIN
            IF @Estado <> 2
                THROW 50074, N'Este temario no está esperando revisión.', 1;
            UPDATE app.tbTemarios SET Tem_Estado = 1, Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora WHERE Tem_Id = @Tem_Id;
            INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Usuario, Teh_Fecha) VALUES (@Tem_Id, 'retirado', @Usuario, @Ahora);
        END
        ELSE IF @Accion = 'devolver'
        BEGIN
            IF @Estado <> 2
                THROW 50074, N'Solo un temario en revisión se puede devolver.', 1;
            IF @Comentario IS NULL
                THROW 50077, N'Escriba qué hay que cambiar antes de devolver el temario.', 1;
            UPDATE app.tbTemarios SET Tem_Estado = 1, Tem_NotaRevision = @Comentario, Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora
            WHERE Tem_Id = @Tem_Id;
            INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Comentario, Teh_Usuario, Teh_Fecha) VALUES (@Tem_Id, 'devuelto', @Comentario, @Usuario, @Ahora);
        END
        ELSE IF @Accion = 'publicar'
        BEGIN
            IF @Estado NOT IN (1, 2)
                THROW 50074, N'Solo un temario en borrador o en revisión se puede publicar.', 1;
            IF NOT EXISTS (SELECT 1 FROM app.tbTemarioTemas WHERE Tem_Id = @Tem_Id AND Tet_EsEliminado = 0)
                THROW 50075, N'Agregue al menos un tema antes de publicar el temario.', 1;
            IF @RevisionDe IS NOT NULL
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM app.tbTemarios WITH (UPDLOCK, HOLDLOCK) WHERE Tem_Id = @RevisionDe AND Tem_EsEliminado = 0 AND Tem_Estado = 3)
                    THROW 50079, N'El temario que esta revisión reemplaza ya no es el publicado. Quite esta revisión y revise el temario vigente.', 1;
                -- El anterior queda reemplazado; su avance y sus notas de clase pasan a los temas copiados.
                UPDATE app.tbTemarios SET Tem_Estado = 4, Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora WHERE Tem_Id = @RevisionDe;
                INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Usuario, Teh_Fecha) VALUES (@RevisionDe, 'reemplazado', @Usuario, @Ahora);

                DECLARE @Mapa TABLE (Viejo int PRIMARY KEY, Nuevo int NOT NULL);
                INSERT INTO @Mapa (Viejo, Nuevo)
                SELECT n.Tet_IdOrigen, MIN(n.Tet_Id)
                FROM app.tbTemarioTemas n JOIN app.tbTemarioTemas v ON v.Tet_Id = n.Tet_IdOrigen AND v.Tem_Id = @RevisionDe
                WHERE n.Tem_Id = @Tem_Id AND n.Tet_EsEliminado = 0
                GROUP BY n.Tet_IdOrigen;

                UPDATE av SET Tet_Id = m.Nuevo
                FROM app.tbTemarioAvance av JOIN @Mapa m ON m.Viejo = av.Tet_Id;
                SET @Cantidad = @@ROWCOUNT;

                UPDATE nc SET Tem_Id = @Tem_Id, Tet_Id = m.Nuevo, Tnc_FechaModifica = @Ahora
                FROM app.tbTemarioNotasClase nc LEFT JOIN @Mapa m ON m.Viejo = nc.Tet_Id
                WHERE nc.Tem_Id = @RevisionDe;
            END
            UPDATE app.tbTemarios SET Tem_Estado = 3, Tem_PublicadoPor = @Usuario, Tem_FechaPublica = @Ahora, Tem_NotaRevision = NULL,
                                      Tem_UsuarioModifica = @Usuario, Tem_FechaModifica = @Ahora
            WHERE Tem_Id = @Tem_Id;
            INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Comentario, Teh_Usuario, Teh_Fecha) VALUES (@Tem_Id, 'publicado', @Comentario, @Usuario, @Ahora);
        END
        ELSE IF @Accion = 'revisar'
        BEGIN
            IF @Estado <> 3
                THROW 50074, N'Solo un temario publicado se puede revisar.', 1;
            IF EXISTS (SELECT 1 FROM app.tbTemarios WHERE Tem_RevisionDe = @Tem_Id AND Tem_EsEliminado = 0 AND Tem_Estado IN (1, 2))
                THROW 50078, N'Ya hay una revisión de este temario en borrador o en revisión. Termínela primero.', 1;

            INSERT INTO app.tbTemarios (Mat_Id, Cun_Id, Cur_Id, Sem_Id, Tem_Anio, Tem_Nombre, Tem_Descripcion, Tem_FechaInicio, Tem_IdOrigen,
                                        Tem_Estado, Tem_Revision, Tem_RevisionDe, Tem_NotaCambio, Tem_UsuarioRegistra, Tem_FechaRegistra)
            SELECT Mat_Id, Cun_Id, Cur_Id, Sem_Id, Tem_Anio, Tem_Nombre, Tem_Descripcion, Tem_FechaInicio, Tem_IdOrigen,
                   1, Tem_Revision + 1, Tem_Id, @Comentario, @Usuario, @Ahora
            FROM app.tbTemarios WHERE Tem_Id = @Tem_Id;
            SET @Resultado = CAST(SCOPE_IDENTITY() AS int);

            INSERT INTO app.tbTemarioTemas (Tem_Id, Tet_Semana, Tet_Orden, Tet_Titulo, Tet_Objetivos, Tet_Contenido, Tet_Recursos,
                                            Tet_IdOrigen, Tet_UsuarioRegistra, Tet_FechaRegistra)
            SELECT @Resultado, x.Tet_Semana, x.Tet_Orden, x.Tet_Titulo, x.Tet_Objetivos, x.Tet_Contenido, x.Tet_Recursos, x.Tet_Id, @Usuario, @Ahora
            FROM app.tbTemarioTemas x WHERE x.Tem_Id = @Tem_Id AND x.Tet_EsEliminado = 0;
            SET @Cantidad = @@ROWCOUNT;

            INSERT INTO app.tbTemarioHistorial (Tem_Id, Teh_Accion, Teh_Comentario, Teh_Usuario, Teh_Fecha) VALUES (@Resultado, 'revision', @Comentario, @Usuario, @Ahora);
        END
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    -- Aviso al autor (quien lo envió) cuando lo publican o lo devuelven.
    SET @Url = CONCAT('/temarios/temario/', @Tem_Id);
    IF @Accion = 'publicar'
        EXEC app.PR_Temario_Avisar @Autor, N'Temario publicado', @Nombre, @Url, @Usuario;
    ELSE IF @Accion = 'devolver'
    BEGIN
        DECLARE @Texto nvarchar(500) = LEFT(CONCAT(@Nombre, N': ', @Comentario), 500);
        EXEC app.PR_Temario_Avisar @Autor, N'Temario devuelto con cambios', @Texto, @Url, @Usuario;
    END

    SELECT @Resultado AS Id, @Resultado AS Tem_Id, @Cantidad AS Cantidad;
END
GO

-- Historial de la línea del temario (todas sus revisiones: misma materia, grado, curso, semestre y año).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioHistorial_List
    @Tem_Id int,
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usu_Id) v WHERE v.Tem_Id = @Tem_Id) RETURN;

    SELECT h.Teh_Id, h.Tem_Id, t.Tem_Revision, CAST(t.Tem_Estado AS int) AS Tem_Estado,
           app.FN_Temario_EstadoTexto(t.Tem_Estado, t.Tem_NotaRevision) AS EstadoTexto,
           CAST(t.Tem_EsEliminado AS bit) AS Quitado,
           h.Teh_Accion,
           CASE h.Teh_Accion WHEN 'creado' THEN N'Creó el borrador' WHEN 'enviado' THEN N'Envió a revisión'
                             WHEN 'retirado' THEN N'Retiró de revisión' WHEN 'devuelto' THEN N'Devolvió con comentarios'
                             WHEN 'publicado' THEN N'Publicó' WHEN 'revision' THEN N'Abrió una revisión'
                             WHEN 'reemplazado' THEN N'Quedó reemplazado' ELSE h.Teh_Accion END AS AccionTexto,
           h.Teh_Comentario, app.FN_Temario_NombreUsuario(h.Teh_Usuario) AS Usuario, h.Teh_Fecha
    FROM app.tbTemarios a
    JOIN app.tbTemarios t ON t.Mat_Id = a.Mat_Id AND t.Cun_Id = a.Cun_Id AND t.Tem_CurClave = a.Tem_CurClave
                         AND t.Sem_Id = a.Sem_Id AND t.Tem_Anio = a.Tem_Anio
    JOIN app.tbTemarioHistorial h ON h.Tem_Id = t.Tem_Id
    WHERE a.Tem_Id = @Tem_Id
    ORDER BY h.Teh_Fecha DESC, h.Teh_Id DESC;
END
GO

-- Bandeja del revisor: temarios en revisión (el más antiguo primero) y temarios publicados con notas de clase enviadas.
CREATE OR ALTER PROCEDURE app.PR_tbTemarios_PorRevisar
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temario_Permisos(@Usu_Id) WHERE Supervisar = 1) RETURN;

    SELECT x.Tipo, x.Tem_Id, t.Tem_Revision, t.Tem_Nombre, app.FN_Temario_Texto(m.Mat_Nombre) AS Materia,
           app.FN_Temario_Texto(cn.Cun_Descripcion) AS Grado, app.FN_Temario_Texto(c.Cur_Nombre) AS Curso,
           CONCAT(app.FN_Temario_Texto(s.Sem_Descripcion), N' semestre') AS Semestre, t.Tem_Anio,
           x.Quien, x.Fecha, x.Pendientes
    FROM (
        SELECT 'temario' AS Tipo, t.Tem_Id, app.FN_Temario_NombreUsuario(t.Tem_EnviadoPor) AS Quien, t.Tem_FechaEnvio AS Fecha, 1 AS Pendientes
        FROM app.tbTemarios t
        WHERE t.Tem_EsEliminado = 0 AND t.Tem_Estado = 2
        UNION ALL
        SELECT 'notas', nc.Tem_Id,
               CASE WHEN COUNT(DISTINCT nc.Usu_Id) = 1 THEN app.FN_Temario_NombreUsuario(MIN(nc.Usu_Id))
                    ELSE CONCAT(COUNT(DISTINCT nc.Usu_Id), N' docentes') END,
               MIN(nc.Tnc_FechaEnvio), COUNT(*)
        FROM app.tbTemarioNotasClase nc
        JOIN app.tbTemarios t ON t.Tem_Id = nc.Tem_Id AND t.Tem_EsEliminado = 0 AND t.Tem_Estado = 3
        WHERE nc.Tnc_EsEliminado = 0 AND nc.Tnc_Estado = 'enviada' AND nc.Usu_Id <> @Usu_Id
        GROUP BY nc.Tem_Id
    ) x
    JOIN app.tbTemarios t ON t.Tem_Id = x.Tem_Id
    JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id
    JOIN app.tbCursosNiveles cn ON cn.Cun_Id = t.Cun_Id
    LEFT JOIN app.tbCursos c ON c.Cur_Id = t.Cur_Id
    LEFT JOIN app.tbSemestres s ON s.Sem_Id = t.Sem_Id
    ORDER BY CASE x.Tipo WHEN 'temario' THEN 0 ELSE 1 END, x.Fecha;
END
GO

/* ---------------------------------------------------------------- 8 · Notas de clase */

-- Notas de clase de un temario legible, con lo que la persona puede hacer en cada una.
CREATE OR ALTER PROCEDURE app.PR_tbTemarioNotasClase_List
    @Tem_Id int,
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Supervisar bit;
    SELECT @Supervisar = v.PuedeSupervisar FROM app.FN_Temarios_Visibles(@Usu_Id) v WHERE v.Tem_Id = @Tem_Id;
    IF @Supervisar IS NULL RETURN;
    DECLARE @Publicado bit = CASE WHEN app.FN_Temario_Estado(@Tem_Id) = 3 THEN 1 ELSE 0 END;

    SELECT nc.Tnc_Id, nc.Tem_Id, nc.Tet_Id, x.Tet_Titulo, x.Tet_Semana AS TemaSemana,
           nc.Cur_Id, nc.Sec_Id, nc.Mda_Id, app.FN_Temario_Texto(c.Cur_Nombre) AS Curso,
           app.FN_Temario_Texto(s.Sec_Descripcion) AS Seccion, app.FN_Temario_Texto(md.Mda_Descripcion) AS Jornada,
           nc.Tnc_Semana, nc.Tnc_Objetivos, nc.Tnc_Actividades, nc.Tnc_Tareas, nc.Tnc_Observaciones,
           nc.Tnc_Estado, CASE nc.Tnc_Estado WHEN 'borrador' THEN N'Borrador' WHEN 'enviada' THEN N'Por revisar'
                                             WHEN 'aprobada' THEN N'Revisada' WHEN 'devuelta' THEN N'Devuelta' END AS EstadoTexto,
           nc.Tnc_FechaEnvio, nc.Tnc_FechaRevision, nc.Tnc_ComentarioRevision,
           nc.Usu_Id, app.FN_Temario_NombreUsuario(nc.Usu_Id) AS Autor, app.FN_Temario_NombreUsuario(nc.Tnc_RevisadoPor) AS RevisadoPor,
           CAST(CASE WHEN nc.Usu_Id = @Usu_Id THEN 1 ELSE 0 END AS bit) AS EsMia,
           CAST(CASE WHEN @Publicado = 1 AND nc.Usu_Id = @Usu_Id AND nc.Tnc_Estado IN ('borrador', 'devuelta') THEN 1 ELSE 0 END AS bit) AS PuedeEditar,
           CAST(CASE WHEN @Publicado = 1 AND @Supervisar = 1 AND nc.Usu_Id <> @Usu_Id AND nc.Tnc_Estado = 'enviada' THEN 1 ELSE 0 END AS bit) AS PuedeRevisar,
           ISNULL(nc.Tnc_FechaModifica, nc.Tnc_FechaRegistra) AS FechaCambio
    FROM app.tbTemarioNotasClase nc
    LEFT JOIN app.tbTemarioTemas x ON x.Tet_Id = nc.Tet_Id
    LEFT JOIN app.tbCursos c ON c.Cur_Id = nc.Cur_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = nc.Sec_Id
    LEFT JOIN app.tbModalidades md ON md.Mda_Id = nc.Mda_Id
    WHERE nc.Tem_Id = @Tem_Id AND nc.Tnc_EsEliminado = 0
    ORDER BY nc.Tnc_Semana DESC, nc.Tnc_Id DESC;
END
GO

-- Escribir (@Tnc_Id = 0) o cambiar una nota de clase propia (en borrador o devuelta) de un temario publicado.
CREATE OR ALTER PROCEDURE app.PR_tbTemarioNotasClase_Guardar
    @Tnc_Id            int = 0,
    @Tem_Id            int,
    @Cur_Id            int,
    @Sec_Id            int,
    @Mda_Id            int,
    @Tnc_Semana        int,
    @Tet_Id            int = NULL,
    @Tnc_Objetivos     nvarchar(max),
    @Tnc_Actividades   nvarchar(max),
    @Tnc_Tareas        nvarchar(max) = NULL,
    @Tnc_Observaciones nvarchar(max) = NULL,
    @Usuario           int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tnc_Objetivos = NULLIF(LTRIM(RTRIM(@Tnc_Objetivos)), N'');
    SET @Tnc_Actividades = NULLIF(LTRIM(RTRIM(@Tnc_Actividades)), N'');
    SET @Tnc_Tareas = NULLIF(LTRIM(RTRIM(@Tnc_Tareas)), N'');
    SET @Tnc_Observaciones = NULLIF(LTRIM(RTRIM(@Tnc_Observaciones)), N'');
    IF @Tet_Id <= 0 SET @Tet_Id = NULL;
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras();

    IF ISNULL(@Tnc_Id, 0) > 0
    BEGIN
        -- Al cambiar una nota, el temario y la sección son los de la nota (lo que mande el navegador no cuenta).
        DECLARE @Autor int, @EstadoNota varchar(10);
        SELECT @Tem_Id = Tem_Id, @Cur_Id = Cur_Id, @Sec_Id = Sec_Id, @Mda_Id = Mda_Id, @Autor = Usu_Id, @EstadoNota = Tnc_Estado
        FROM app.tbTemarioNotasClase WHERE Tnc_Id = @Tnc_Id AND Tnc_EsEliminado = 0;
        IF @Autor IS NULL
            THROW 50090, N'Esa nota de clase ya no existe: recargue la página.', 1;
        IF @Autor <> @Usuario OR @EstadoNota NOT IN ('borrador', 'devuelta')
            THROW 50088, N'Esta nota ya no se puede cambiar: solo su autor la cambia mientras esté en borrador o devuelta.', 1;
    END
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temarios_Visibles(@Usuario) WHERE Tem_Id = @Tem_Id)
        THROW 50070, N'No encontramos el temario o no tiene acceso a él.', 1;
    IF app.FN_Temario_Estado(@Tem_Id) <> 3
        THROW 50080, N'Las notas de clase se escriben sobre el temario publicado.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.FN_Temario_Grupos(@Tem_Id) WHERE Cur_Id = @Cur_Id AND Sec_Id = @Sec_Id AND Mda_Id = @Mda_Id)
        THROW 50081, N'Esa sección no lleva esta materia en el horario del año.', 1;
    IF app.FN_Temario_PuedeMarcar(@Usuario, @Tem_Id, @Cur_Id, @Sec_Id, @Mda_Id) = 0
        THROW 50082, N'Solo puede escribir notas de clase de las secciones a las que da esta materia.', 1;
    IF @Tnc_Semana IS NULL OR @Tnc_Semana NOT BETWEEN 1 AND 30
        THROW 50083, N'La semana debe ser un número del 1 al 30.', 1;
    IF @Tet_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbTemarioTemas WHERE Tet_Id = @Tet_Id AND Tem_Id = @Tem_Id AND Tet_EsEliminado = 0)
        THROW 50084, N'Ese tema no está en el temario publicado.', 1;
    IF @Tnc_Objetivos IS NULL
        THROW 50085, N'Escriba los objetivos de la semana.', 1;
    IF LEN(@Tnc_Objetivos) > 2000
        THROW 50085, N'Los objetivos admiten hasta 2000 caracteres.', 1;
    IF @Tnc_Actividades IS NULL
        THROW 50086, N'Escriba qué se hizo en clase.', 1;
    IF LEN(@Tnc_Actividades) > 4000
        THROW 50086, N'Lo que se hizo en clase admite hasta 4000 caracteres.', 1;
    IF LEN(@Tnc_Tareas) > 2000
        THROW 50087, N'Las tareas admiten hasta 2000 caracteres.', 1;
    IF LEN(@Tnc_Observaciones) > 2000
        THROW 50087, N'Las observaciones admiten hasta 2000 caracteres.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;
        IF EXISTS (SELECT 1 FROM app.tbTemarioNotasClase WITH (UPDLOCK, HOLDLOCK)
                   WHERE Tem_Id = @Tem_Id AND Cur_Id = @Cur_Id AND Sec_Id = @Sec_Id AND Mda_Id = @Mda_Id AND Usu_Id = @Usuario
                     AND Tnc_Semana = @Tnc_Semana AND Tnc_EsEliminado = 0 AND Tnc_Id <> ISNULL(@Tnc_Id, 0))
        BEGIN
            DECLARE @Msg nvarchar(200) = CONCAT(N'Ya tiene una nota de la semana ', @Tnc_Semana, N' para esta sección. Cambie esa nota.');
            THROW 50089, @Msg, 1;
        END

        IF ISNULL(@Tnc_Id, 0) = 0
        BEGIN
            INSERT INTO app.tbTemarioNotasClase (Tem_Id, Tet_Id, Cur_Id, Sec_Id, Mda_Id, Tnc_Semana, Usu_Id, Tnc_Objetivos, Tnc_Actividades,
                                                 Tnc_Tareas, Tnc_Observaciones, Tnc_Estado, Tnc_FechaRegistra)
            VALUES (@Tem_Id, @Tet_Id, @Cur_Id, @Sec_Id, @Mda_Id, @Tnc_Semana, @Usuario, @Tnc_Objetivos, @Tnc_Actividades,
                    @Tnc_Tareas, @Tnc_Observaciones, 'borrador', @Ahora);
            SET @Tnc_Id = CAST(SCOPE_IDENTITY() AS int);
        END
        ELSE
            UPDATE app.tbTemarioNotasClase
            SET Tet_Id = @Tet_Id, Tnc_Semana = @Tnc_Semana, Tnc_Objetivos = @Tnc_Objetivos, Tnc_Actividades = @Tnc_Actividades,
                Tnc_Tareas = @Tnc_Tareas, Tnc_Observaciones = @Tnc_Observaciones, Tnc_FechaModifica = @Ahora
            WHERE Tnc_Id = @Tnc_Id;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Tnc_Id AS Id, @Tem_Id AS Tem_Id, 0 AS Cantidad;
END
GO

-- @Accion: enviar · quitar (el autor, en borrador o devuelta) · aprobar · devolver (el revisor; nunca su propia nota).
CREATE OR ALTER PROCEDURE app.PR_tbTemarioNotasClase_Accion
    @Tnc_Id     int,
    @Accion     varchar(10),
    @Comentario nvarchar(max) = NULL,
    @Usuario    int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Comentario = NULLIF(LTRIM(RTRIM(@Comentario)), N'');
    DECLARE @Ahora datetime2(0) = app.FN_AhoraHonduras(), @Tem_Id int, @Autor int, @Estado varchar(10), @Semana int,
            @Supervisar bit, @Materia nvarchar(150), @Url varchar(200), @Texto nvarchar(500);

    SELECT @Tem_Id = Tem_Id, @Autor = Usu_Id, @Estado = Tnc_Estado, @Semana = Tnc_Semana
    FROM app.tbTemarioNotasClase WHERE Tnc_Id = @Tnc_Id AND Tnc_EsEliminado = 0;
    IF @Tem_Id IS NULL
        THROW 50090, N'Esa nota de clase ya no existe: recargue la página.', 1;
    SELECT @Supervisar = v.PuedeSupervisar FROM app.FN_Temarios_Visibles(@Usuario) v WHERE v.Tem_Id = @Tem_Id;
    IF @Supervisar IS NULL
        THROW 50070, N'No encontramos el temario o no tiene acceso a él.', 1;
    IF @Accion IS NULL OR @Accion NOT IN ('enviar', 'quitar', 'aprobar', 'devolver')
        THROW 50093, N'Acción desconocida.', 1;
    IF LEN(@Comentario) > 2000
        THROW 50072, N'El comentario admite hasta 2000 caracteres.', 1;

    IF @Accion IN ('enviar', 'quitar')
    BEGIN
        IF @Autor <> @Usuario OR @Estado NOT IN ('borrador', 'devuelta')
            THROW 50088, N'Esta nota ya no se puede cambiar: solo su autor la cambia mientras esté en borrador o devuelta.', 1;
        IF @Accion = 'enviar' AND app.FN_Temario_Estado(@Tem_Id) <> 3
            THROW 50080, N'Las notas de clase se escriben sobre el temario publicado.', 1;
    END
    ELSE
    BEGIN
        IF @Supervisar = 0
            THROW 50091, N'Solo Coordinación o Dirección revisa las notas de clase.', 1;
        IF @Autor = @Usuario
            THROW 50091, N'Nadie revisa su propia nota de clase.', 1;
        IF @Estado <> 'enviada'
            THROW 50091, N'Esta nota no está esperando revisión.', 1;
        IF @Accion = 'devolver' AND @Comentario IS NULL
            THROW 50092, N'Escriba qué hay que cambiar antes de devolver la nota.', 1;
    END

    UPDATE app.tbTemarioNotasClase
    SET Tnc_Estado = CASE @Accion WHEN 'enviar' THEN 'enviada' WHEN 'aprobar' THEN 'aprobada' WHEN 'devolver' THEN 'devuelta' ELSE Tnc_Estado END,
        Tnc_EsEliminado = CASE WHEN @Accion = 'quitar' THEN 1 ELSE 0 END,
        Tnc_FechaEnvio = CASE WHEN @Accion = 'enviar' THEN @Ahora ELSE Tnc_FechaEnvio END,
        Tnc_RevisadoPor = CASE WHEN @Accion IN ('aprobar', 'devolver') THEN @Usuario ELSE Tnc_RevisadoPor END,
        Tnc_FechaRevision = CASE WHEN @Accion IN ('aprobar', 'devolver') THEN @Ahora ELSE Tnc_FechaRevision END,
        Tnc_ComentarioRevision = CASE WHEN @Accion IN ('aprobar', 'devolver') THEN @Comentario ELSE Tnc_ComentarioRevision END,
        Tnc_FechaModifica = @Ahora
    WHERE Tnc_Id = @Tnc_Id;

    IF @Accion IN ('aprobar', 'devolver')
    BEGIN
        SELECT @Materia = app.FN_Temario_Texto(m.Mat_Nombre) FROM app.tbTemarios t JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id WHERE t.Tem_Id = @Tem_Id;
        SET @Url = CONCAT('/temarios/temario/', @Tem_Id, '?tab=notas');
        SET @Texto = LEFT(CONCAT(@Materia, N' · semana ', @Semana, CASE WHEN @Comentario IS NULL THEN N'' ELSE CONCAT(N': ', @Comentario) END), 500);
        IF @Accion = 'aprobar'
            EXEC app.PR_Temario_Avisar @Autor, N'Nota de clase revisada', @Texto, @Url, @Usuario;
        ELSE
            EXEC app.PR_Temario_Avisar @Autor, N'Nota de clase devuelta con cambios', @Texto, @Url, @Usuario;
    END

    SELECT @Tnc_Id AS Id, @Tem_Id AS Tem_Id, 1 AS Cantidad;
END
GO

/* ---------------------------------------------------------------- 9 · Portal de padres */

-- Temarios publicados del año activo de las materias que lleva la sección del hijo, tema por tema, con el
-- avance de su sección. Sin filas si el alumno no es hijo del encargado de la cuenta.
CREATE OR ALTER PROCEDURE app.PR_Temario_Portal
    @Usu_Id int,
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Usu_Id IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 RETURN;

    DECLARE @Cun_Id int, @Sec_Id int, @Mda_Id int, @Cur_Id int;
    SELECT @Cun_Id = a.Cun_Id, @Sec_Id = a.Sec_Id, @Mda_Id = a.Mda_Id, @Cur_Id = a.Cur_Id FROM app.tbAlumnos a WHERE a.Alu_Id = @Alu_Id;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @Anio int = ISNULL(app.FN_AnioActivoAnio(), app.FN_Temario_AnioActual());
    DECLARE @SemActual int = app.fn_SemestreActivo(@Hoy);

    SELECT t.Tem_Id, app.FN_Temario_Texto(m.Mat_Nombre) AS Materia, t.Tem_Nombre, t.Tem_Descripcion,
           t.Sem_Id, CONCAT(app.FN_Temario_Texto(s.Sem_Descripcion), N' semestre') AS Semestre, t.Tem_Anio,
           CAST(CASE WHEN t.Sem_Id = @SemActual THEN 1 ELSE 0 END AS bit) AS EsSemestreActual,
           app.FN_Temario_InicioEfectivo(t.Tem_Anio, t.Sem_Id, t.Tem_FechaInicio) AS Inicio,
           g.SemanaActual, g.Total, g.Dados, g.Parciales, g.Omitidos, g.Esperados, g.Atrasados,
           app.FN_Temario_Semaforo(g.Total, g.SemanaActual, g.Atrasados) AS Semaforo,
           ISNULL(d.Docentes, N'') AS Docentes,
           x.Tet_Id, x.Tet_Semana, x.Tet_Orden, x.Tet_Titulo, x.Tet_Objetivos,
           av.Tav_Estado, av.Tav_Fecha
    FROM app.tbTemarios t
    CROSS APPLY (SELECT * FROM app.FN_Temario_AvanceGrupos(t.Tem_Id, @Hoy) z
                 WHERE z.Cur_Id = @Cur_Id AND z.Sec_Id = @Sec_Id AND z.Mda_Id = @Mda_Id) g
    JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id
    LEFT JOIN app.tbSemestres s ON s.Sem_Id = t.Sem_Id
    JOIN app.tbTemarioTemas x ON x.Tem_Id = t.Tem_Id AND x.Tet_EsEliminado = 0
    LEFT JOIN app.tbTemarioAvance av ON av.Tet_Id = x.Tet_Id AND av.Cur_Id = @Cur_Id AND av.Sec_Id = @Sec_Id AND av.Mda_Id = @Mda_Id
    OUTER APPLY (SELECT STRING_AGG(z.Nombre, N', ') WITHIN GROUP (ORDER BY z.Nombre) AS Docentes
                 FROM (SELECT DISTINCT app.FN_Portal_NombrePersona(e.Per_Id) AS Nombre
                       FROM app.tbHorarios h
                       JOIN app.tbEmpleados e ON e.Emp_Id = h.Emp_Id
                       WHERE h.Mat_Id = t.Mat_Id AND h.Cun_Id = t.Cun_Id AND h.Hor_Año = t.Tem_Anio
                         AND h.Cur_Id = @Cur_Id AND h.Sec_Id = @Sec_Id AND h.Mda_Id = @Mda_Id
                         AND ISNULL(h.Hor_EsEliminado, 0) = 0) z) d
    WHERE t.Tem_EsEliminado = 0 AND t.Tem_Estado = 3
      AND t.Tem_Anio = @Anio AND t.Cun_Id = @Cun_Id
      AND (t.Cur_Id IS NULL OR t.Cur_Id = @Cur_Id)
    ORDER BY CASE WHEN t.Sem_Id = @SemActual THEN 0 ELSE 1 END, t.Sem_Id DESC, app.FN_Temario_Texto(m.Mat_Nombre), x.Tet_Semana, x.Tet_Orden, x.Tet_Id;
END
GO
