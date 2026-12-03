namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Un elemento fijo del horario con sus textos (script 100). Minutos del día: 540 = 9:00.</summary>
    public class PR_tbHorarioElementosResult
    {
        public int Hel_Id { get; set; }
        public int Ani_Id { get; set; }
        public int Anio { get; set; }
        public string Hel_Nombre { get; set; }
        public string Hel_Tipo { get; set; }
        public string Hel_Dias { get; set; }
        public string DiasTexto { get; set; }
        public string Hel_HoraInicio { get; set; }
        public string Hel_HoraFin { get; set; }
        public int MinInicio { get; set; }
        public int MinFin { get; set; }
        public string Hel_Alcance { get; set; }
        public int? Niv_Id { get; set; }
        public int? Sea_Id { get; set; }
        public int? Mda_Id { get; set; }
        public string Hel_Color { get; set; }
        public string Hel_Icono { get; set; }
        public bool Hel_Activo { get; set; }
        public string AlcanceTexto { get; set; }
        public string TurnoTexto { get; set; }
        /// <summary>Clases del año que hoy quedan encima del elemento.</summary>
        public int ClasesEnChoque { get; set; }
    }

    /// <summary>Opción de un desplegable (año, nivel, grado, modalidad, sección o turno). Marca = año activo.</summary>
    public class PR_tbHorarioElementos_OpcionResult
    {
        public int Id { get; set; }
        public string Texto { get; set; }
        public bool Marca { get; set; }
    }

    /// <summary>Sección del año (para saber a cuáles les toca cada elemento).</summary>
    public class PR_tbHorarioElementos_SeccionResult
    {
        public int Sea_Id { get; set; }
        public int Niv_Id { get; set; }
        public int Cun_Id { get; set; }
        public int Sec_Id { get; set; }
        public int Mda_Id { get; set; }
    }

    /// <summary>Elemento fijo con el que choca una clase.</summary>
    public class PR_tbHorarioElementos_ChoqueResult
    {
        public int Hel_Id { get; set; }
        public string Hel_Nombre { get; set; }
        public string Hel_HoraInicio { get; set; }
        public string Hel_HoraFin { get; set; }
    }

    /// <summary>Clase del horario que quedaría encima de un elemento fijo (todavía sin guardar).</summary>
    public class PR_tbHorarioElementos_AfectadaResult
    {
        public int Hor_Id { get; set; }
        public string? Dia { get; set; }
        public string? HoraInicio { get; set; }
        public string? HoraFin { get; set; }
        public string? Materia { get; set; }
        public string? Docente { get; set; }
        public string? Grado { get; set; }
        public string? Seccion { get; set; }
        public string? Turno { get; set; }
        public int Total { get; set; }
    }

    public class PR_tbHorarioElementos_EscrituraResult
    {
        public int Id { get; set; }
        public int ClasesEnChoque { get; set; }
    }

    /// <summary>Una franja del horario del hijo: clase o elemento fijo (Tipo = clase | elemento).</summary>
    public class PR_Portal_HorarioResult
    {
        public string Tipo { get; set; }
        public int Dia_Id { get; set; }
        public int MinInicio { get; set; }
        public int MinFin { get; set; }
        public string Titulo { get; set; }
        public string Detalle { get; set; }
        public string Aula { get; set; }
        public string Color { get; set; }
        public string Icono { get; set; }
        /// <summary>Solo elementos: recreo | almuerzo | formacion | acto | otro.</summary>
        public string Subtipo { get; set; }
    }
}
