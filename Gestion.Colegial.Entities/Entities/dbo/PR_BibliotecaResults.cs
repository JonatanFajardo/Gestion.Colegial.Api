namespace Gestion.Colegial.Entities.Entities
{
    /// <summary>Reglas de préstamo (script 098).</summary>
    public class PR_Biblioteca_ReglasResult
    {
        public int Brg_DiasAlumno { get; set; }
        public int Brg_DiasEmpleado { get; set; }
        public int Brg_RenovacionesAlumno { get; set; }
        public int Brg_RenovacionesEmpleado { get; set; }
        public int Brg_MaxAlumno { get; set; }
        public int Brg_MaxEmpleado { get; set; }
        public int Brg_DiasApartado { get; set; }
        public decimal Brg_MultaDia { get; set; }
        public decimal? Brg_TopeMulta { get; set; }
        public DateTime? Brg_FechaModifica { get; set; }
        public string? ModificadoPor { get; set; }
        public DateTime? FinAnioEscolar { get; set; }
    }

    /// <summary>Indicadores de la biblioteca.</summary>
    public class PR_Biblioteca_ResumenResult
    {
        public int Titulos { get; set; }
        public int Ejemplares { get; set; }
        public int EnEstante { get; set; }
        public int Prestados { get; set; }
        public int Atrasados { get; set; }
        public int Apartados { get; set; }
        public int EnEspera { get; set; }
        public int MultasPendientes { get; set; }
        public decimal MontoMultasPendientes { get; set; }
        public int FueraDeServicio { get; set; }
    }

    /// <summary>Un título del catálogo con el conteo de sus ejemplares.</summary>
    public class PR_Biblioteca_TitulosResult
    {
        public int Bti_Id { get; set; }
        public string? Bti_Titulo { get; set; }
        public string? Bti_Autores { get; set; }
        public string? Bti_Isbn { get; set; }
        public string? Bti_Editorial { get; set; }
        public int? Bti_AnioPublicacion { get; set; }
        public int? Mat_Id { get; set; }
        public string? Materia { get; set; }
        public string? Bti_Categoria { get; set; }
        public string? Bti_Tipo { get; set; }
        public string? Bti_Resumen { get; set; }
        public int Ejemplares { get; set; }
        public int Disponibles { get; set; }
        public int Prestados { get; set; }
        public int Reservados { get; set; }
        public int FueraDeServicio { get; set; }
        public int EnEspera { get; set; }
        public int VecesPrestado { get; set; }
        public string? Codigos { get; set; }
    }

    /// <summary>Un ejemplar con quién lo tiene y hasta cuándo.</summary>
    public class PR_Biblioteca_EjemplaresResult
    {
        public int Bej_Id { get; set; }
        public int Bti_Id { get; set; }
        public string? Bti_Titulo { get; set; }
        public string? Bti_Autores { get; set; }
        public string? Bti_Tipo { get; set; }
        public string? Bej_Codigo { get; set; }
        public string? Bej_Estado { get; set; }
        public string? EstadoActual { get; set; }
        public string? Bej_Ubicacion { get; set; }
        public string? Bej_Nota { get; set; }
        public int? Bpr_Id { get; set; }
        public string? TipoLector { get; set; }
        public string? Lector { get; set; }
        public string? LectorDetalle { get; set; }
        public DateTime? FechaPrestamo { get; set; }
        public DateTime? FechaVence { get; set; }
        public int DiasAtraso { get; set; }
        public string? ApartadoPara { get; set; }
        public DateTime? ApartadoHasta { get; set; }
    }

    /// <summary>Lo que el mostrador sabe de un ejemplar escaneado.</summary>
    public class PR_Biblioteca_EjemplarPorCodigoResult
    {
        public int Bej_Id { get; set; }
        public int Bti_Id { get; set; }
        public string? Bti_Titulo { get; set; }
        public string? Bti_Autores { get; set; }
        public string? Bti_Tipo { get; set; }
        public string? Bej_Codigo { get; set; }
        public string? Bej_Estado { get; set; }
        public string? EstadoActual { get; set; }
        public string? Bej_Ubicacion { get; set; }
        public int? Bpr_Id { get; set; }
        public string? TipoLector { get; set; }
        public int? LectorId { get; set; }
        public string? Lector { get; set; }
        public string? LectorDetalle { get; set; }
        public DateTime? FechaPrestamo { get; set; }
        public DateTime? FechaVence { get; set; }
        public int? Renovaciones { get; set; }
        public int DiasAtraso { get; set; }
        public string? MotivoNoRenovar { get; set; }
        public int? Bre_IdApartado { get; set; }
        public string? ApartadoTipo { get; set; }
        public int? ApartadoLectorId { get; set; }
        public string? ApartadoPara { get; set; }
        public string? ApartadoDetalle { get; set; }
        public DateTime? ApartadoHasta { get; set; }
        public int EnEspera { get; set; }
    }

    /// <summary>Alumno o empleado activo que puede llevarse un libro.</summary>
    public class PR_Biblioteca_LectoresResult
    {
        public string? Tipo { get; set; }
        public int Id { get; set; }
        public string? Nombre { get; set; }
        public string? Identidad { get; set; }
        public string? Codigo { get; set; }
        public string? Detalle { get; set; }
        public int PrestamosAbiertos { get; set; }
        public int PrestamosBiblioteca { get; set; }
        public int Atrasados { get; set; }
        public int Maximo { get; set; }
        public int MultasPendientes { get; set; }
    }

    /// <summary>Un préstamo (abierto o devuelto).</summary>
    public class PR_Biblioteca_PrestamosResult
    {
        public int Bpr_Id { get; set; }
        public int Bej_Id { get; set; }
        public string? Bej_Codigo { get; set; }
        public int Bti_Id { get; set; }
        public string? Bti_Titulo { get; set; }
        public string? Bti_Tipo { get; set; }
        public string? TipoLector { get; set; }
        public int? LectorId { get; set; }
        public string? Lector { get; set; }
        public string? LectorDetalle { get; set; }
        public DateTime FechaPrestamo { get; set; }
        public DateTime FechaVence { get; set; }
        public int Renovaciones { get; set; }
        public DateTime? FechaDevolucion { get; set; }
        public string? EstadoDevolucion { get; set; }
        public int DiasAtraso { get; set; }
        public decimal Multa { get; set; }
        public string? MultaEstado { get; set; }
        public string? MotivoNoRenovar { get; set; }
        public string? SeccionPrestamo { get; set; }
    }

    /// <summary>Una multa por atraso.</summary>
    public class PR_Biblioteca_MultasResult
    {
        public int Bpr_Id { get; set; }
        public string? Bti_Titulo { get; set; }
        public string? Bej_Codigo { get; set; }
        public string? TipoLector { get; set; }
        public int? LectorId { get; set; }
        public string? Lector { get; set; }
        public string? LectorDetalle { get; set; }
        public DateTime FechaVence { get; set; }
        public DateTime? FechaDevolucion { get; set; }
        public int DiasAtraso { get; set; }
        public decimal Multa { get; set; }
        public string? MultaEstado { get; set; }
        public string? MultaMotivo { get; set; }
        public int? Cco_Id { get; set; }
        public DateTime? MultaFecha { get; set; }
        public string? DecididoPor { get; set; }
    }

    /// <summary>Una reserva abierta (apartada o en espera) con su lugar en la cola.</summary>
    public class PR_Biblioteca_ReservasResult
    {
        public int Bre_Id { get; set; }
        public int Bti_Id { get; set; }
        public string? Bti_Titulo { get; set; }
        public string? Bti_Autores { get; set; }
        public string? Bre_Estado { get; set; }
        public string? TipoLector { get; set; }
        public int? LectorId { get; set; }
        public string? Lector { get; set; }
        public string? LectorDetalle { get; set; }
        public DateTime FechaReserva { get; set; }
        public int? Bej_Id { get; set; }
        public string? Bej_Codigo { get; set; }
        public DateTime? ApartadoHasta { get; set; }
        public int? Posicion { get; set; }
        public DateTime? ProximaDevolucion { get; set; }
    }

    public class PR_Biblioteca_MateriaResult
    {
        public int Mat_Id { get; set; }
        public string? Mat_Nombre { get; set; }
    }

    public class PR_Biblioteca_NivelResult
    {
        public int Niv_Id { get; set; }
        public string? Niv_Descripcion { get; set; }
    }

    public class PR_Biblioteca_GradoResult
    {
        public int Cun_Id { get; set; }
        public string? Cun_Descripcion { get; set; }
        public int? Cun_Orden { get; set; }
    }

    public class PR_Biblioteca_SeccionResult
    {
        public int Sea_Id { get; set; }
        public string? Sea_Nombre { get; set; }
        public int Alumnos { get; set; }
    }

    public class PR_Biblioteca_SeccionPreviaResult
    {
        public int Alumnos { get; set; }
        public int YaLoTienen { get; set; }
        public int Disponibles { get; set; }
    }

    /// <summary>Préstamos y reservas de un alumno (ficha y portal).</summary>
    public class PR_Biblioteca_AlumnoResult
    {
        public string? Tipo { get; set; }
        public int Id { get; set; }
        public string? Titulo { get; set; }
        public string? TipoTitulo { get; set; }
        public string? Codigo { get; set; }
        public DateTime Fecha { get; set; }
        public DateTime? FechaLimite { get; set; }
        public DateTime? FechaDevolucion { get; set; }
        public int DiasAtraso { get; set; }
        public decimal Multa { get; set; }
        public string? MultaEstado { get; set; }
        public string? EstadoReserva { get; set; }
        public int? Posicion { get; set; }
    }

    public class PR_Biblioteca_ReporteAtrasadosResult
    {
        public string? Titulo { get; set; }
        public string? Codigo { get; set; }
        public string? Lector { get; set; }
        public string? TipoLector { get; set; }
        public string? Detalle { get; set; }
        public DateTime FechaPrestamo { get; set; }
        public DateTime FechaVence { get; set; }
        public int DiasAtraso { get; set; }
        public decimal MultaAlDia { get; set; }
    }

    public class PR_Biblioteca_ReporteMasPrestadosResult
    {
        public string? Titulo { get; set; }
        public string? Autores { get; set; }
        public string? Tipo { get; set; }
        public string? Materia { get; set; }
        public int Prestamos { get; set; }
        public int Lectores { get; set; }
        public int Ejemplares { get; set; }
    }

    /// <summary>Respuesta de toda escritura de la biblioteca.</summary>
    public class PR_Biblioteca_EscrituraResult
    {
        public int Id { get; set; }
        public string? Estado { get; set; }
        public string? Detalle { get; set; }
        public decimal? Monto { get; set; }
        public DateTime? Fecha { get; set; }
        public int? Cantidad { get; set; }
    }
}
