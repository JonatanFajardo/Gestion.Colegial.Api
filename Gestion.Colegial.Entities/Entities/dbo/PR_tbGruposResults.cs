namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Año lectivo para elegir en Grupos y actividades (script 097).</summary>
    public class PR_Grupos_AniosResult
    {
        public int Ani_Id { get; set; }
        public int Ani_Anio { get; set; }
        public string Ani_Nombre { get; set; }
        public byte Ani_Estado { get; set; }
        public bool EsActivo { get; set; }
    }

    /// <summary>Empleado que puede dirigir un grupo.</summary>
    public class PR_Grupos_EmpleadosResult
    {
        public int Emp_Id { get; set; }
        public string Nombre { get; set; }
        public string Cargo { get; set; }
    }

    /// <summary>
    /// Un grupo en el listado. Nivel: 1 solo ve · 2 gestiona miembros · 3 además edita el grupo.
    /// Gru_Tipo: club | deporte | arte | comite | otro.
    /// </summary>
    public class PR_Grupos_ListResult
    {
        public int Gru_Id { get; set; }
        public int Ani_Id { get; set; }
        public string Gru_Tipo { get; set; }
        public string Gru_Nombre { get; set; }
        public string Gru_Descripcion { get; set; }
        public int? Emp_Id { get; set; }
        public string Responsable { get; set; }
        public string Gru_Horario { get; set; }
        public string Gru_Lugar { get; set; }
        public int? Gru_Cupo { get; set; }
        public bool Gru_Restringido { get; set; }
        public bool Gru_EsActivo { get; set; }
        public bool Gru_ReglaReprobadas { get; set; }
        public decimal? Gru_ReglaPromedioMin { get; set; }
        public bool Gru_ReglaDisciplina { get; set; }
        public int Miembros { get; set; }
        public int NoElegibles { get; set; }
        public byte Nivel { get; set; }
    }

    /// <summary>Un grupo con el parcial que usa la elegibilidad (ParcialTexto vacío = ninguno publicado).</summary>
    public class PR_Grupos_FindResult
    {
        public int Gru_Id { get; set; }
        public int Ani_Id { get; set; }
        public int Ani_Anio { get; set; }
        public byte Ani_Estado { get; set; }
        public string Gru_Tipo { get; set; }
        public string Gru_Nombre { get; set; }
        public string Gru_Descripcion { get; set; }
        public int? Emp_Id { get; set; }
        public string Responsable { get; set; }
        public string Gru_Horario { get; set; }
        public string Gru_Lugar { get; set; }
        public int? Gru_Cupo { get; set; }
        public bool Gru_Restringido { get; set; }
        public bool Gru_EsActivo { get; set; }
        public bool Gru_ReglaReprobadas { get; set; }
        public decimal? Gru_ReglaPromedioMin { get; set; }
        public bool Gru_ReglaDisciplina { get; set; }
        public int Miembros { get; set; }
        public byte Nivel { get; set; }
        public string ParcialTexto { get; set; }
        public decimal NotaMinima { get; set; }
    }

    /// <summary>Miembro de un grupo. Elegible/Motivo solo existen para los activos.</summary>
    public class PR_Grupos_MiembrosResult
    {
        public int Gmi_Id { get; set; }
        public int Alu_Id { get; set; }
        public string Alumno { get; set; }
        public string Identidad { get; set; }
        public string Ubicacion { get; set; }
        public string Gmi_Papel { get; set; }
        public DateTime Gmi_FechaAlta { get; set; }
        public DateTime? Gmi_FechaBaja { get; set; }
        public string Gmi_MotivoBaja { get; set; }
        public bool? Elegible { get; set; }
        public string Motivo { get; set; }
        public int? Reprobadas { get; set; }
        public decimal? Promedio { get; set; }
        public int? CasosAbiertos { get; set; }
        public string Aviso { get; set; }
    }

    public class PR_Grupos_BuscarAlumnosResult
    {
        public int Alu_Id { get; set; }
        public string Alumno { get; set; }
        public string Identidad { get; set; }
        public string Ubicacion { get; set; }
    }

    /// <summary>Grupos de un alumno para la ficha.</summary>
    public class PR_Grupos_DeAlumnoResult
    {
        public int Gru_Id { get; set; }
        public string Gru_Nombre { get; set; }
        public string Gru_Tipo { get; set; }
        public int Ani_Anio { get; set; }
        public string Gmi_Papel { get; set; }
        public DateTime Gmi_FechaAlta { get; set; }
        public DateTime? Gmi_FechaBaja { get; set; }
        public string Responsable { get; set; }
        public string Gru_Horario { get; set; }
        public string Gru_Lugar { get; set; }
        public bool Gru_Restringido { get; set; }
        public bool Gru_EsActivo { get; set; }
        public bool? Elegible { get; set; }
        public string Motivo { get; set; }
    }

    /// <summary>Actividades de un hijo en el portal de padres.</summary>
    public class PR_Grupos_PortalResult
    {
        public int Gru_Id { get; set; }
        public string Gru_Nombre { get; set; }
        public string Gru_Tipo { get; set; }
        public int Ani_Anio { get; set; }
        public string Gmi_Papel { get; set; }
        public DateTime Gmi_FechaAlta { get; set; }
        public DateTime? Gmi_FechaBaja { get; set; }
        public string Responsable { get; set; }
        public string Gru_Horario { get; set; }
        public string Gru_Lugar { get; set; }
        public string Gru_Descripcion { get; set; }
        public bool Gru_EsActivo { get; set; }
    }

    /// <summary>Respuesta de las escrituras. Omitidos solo viene al copiar grupos.</summary>
    public class PR_Grupos_EscrituraResult
    {
        public int Id { get; set; }
        public string Estado { get; set; }
        public int? Omitidos { get; set; }
    }
}
