/*
PGA MVC R44 - diagnostico de solo lectura.
Ejecutar en la base de PGA con permisos de lectura de metadatos/DMV.
No ejecuta PA de escritura, no toca tablas, no cambia configuracion.
Las DMV pueden estar vacias despues de reiniciar o limpiar la cache.
*/
SET NOCOUNT ON;
DECLARE @P TABLE (Nombre sysname NOT NULL PRIMARY KEY, Modulo nvarchar(80));
INSERT @P VALUES
(N'PA_DAOAsistencia_ObtenerAsistenciaPorId', N'Asistencia detalle'),
(N'PA_DAOAsistencia_BuscarAsistenciasPorCriterios', N'Asistencia listado'),
(N'PA_DAOAsistencia_ObtenerComboMotivoAsistencia', N'Asistencia catalogo'),
(N'PA_DAOAsistencia_ObtenerMotivoAsistenciaPorId', N'Asistencia servicio motivo'),
(N'PA_DAO_ObtenerTipoServicio', N'Asistencia servicios'),
(N'PA_DAOAsistencia_ObtenerDatosReparador', N'Taller asignado'),
(N'PA_DAOAsistencia_ObtenerContactosReparador', N'Correos taller'),
(N'PA_DAOAtencionCliente_ObtenerContactosReparador', N'Popup contacto taller'),
(N'PA_DAOAsistencia_ObtenerIdIncidenciaPorNumero', N'Acceder a incidencia'),
(N'PA_DAOAsistencia_ObtenerPerjuicioIncidencia', N'Resolver asistencia: consulta'),
(N'PA_DAOAsistencia_ObtenerDatosEnvioEmail', N'Aviso entrada'),
(N'PA_DAOAsistencia_ObtenerDatosVehiculoEmail', N'Aviso entrada'),
(N'PA_DAOAperturaExpress_ObtenerDatosVehiculo', N'Cabecera vehiculo / logo / permiso'),
(N'PA_DAOAtencionCliente_ObtenerProyectosVehiculo', N'Atencion cliente'),
(N'PA_DAOAperturaExpress_ObtenerDisposiciones', N'Disposiciones'),
(N'PA_DAOAtencionCliente_ObtenerHistorialTalleres', N'Historial talleres'),
(N'PA_DAOAtencionCliente_ObtenerServiciosBansacar', N'Atencion cliente servicios'),
(N'PA_DAOVehiculo_ObtenerServiciosBansacarDP', N'Logotipo chapa'),
(N'PA_DAOVehiculo_ObtenerServiciosBansacarMAN', N'Logotipo mecanica'),
(N'PA_DAOAtencionCliente_ObtenerExpedientesAbiertos', N'Expedientes abiertos'),
(N'PA_ENT_ObtenerReparador', N'Buscador MVC y validacion de taller'),
(N'PA_DAOReparador_BuscarReparadoresCriteriosPGA', N'Buscador ASP original (comparar)'),
(N'PA_DAOReparador_BuscarReparadoresCriteriosPGANoOficial', N'Buscador ASP original (comparar)'),
(N'PA_DAOCitaPrevia_BuscarCitaPreviaPorCriterios', N'Cita previa listado'),
(N'PA_DAOCitaPrevia_ObtenerCitaPreviaPorId', N'Cita previa detalle'),
(N'PA_DAOCitaPrevia_ObtenerDatosVehiculo', N'Alta cita'),
(N'PA_DAOCitaPrevia_ObtenerDocumentacionCitaWeb', N'Documentacion cita web'),
(N'PA_DAOCitaPrevia_ObtenerReparadorUnicoDG', N'ASP relacion talleres'),
(N'PA_DAOCitaPrevia_ObtenerDatosReparador', N'ASP taller cita'),
(N'PA_DAOCitaPrevia_ObtenerAgendaMensualReparador', N'ASP agenda taller'),
(N'PA_DAOSeguimientoReparacion_ObtenerSeguimientoReparacionExpediente', N'Seguimiento reparacion'),
(N'MP_ObtenerDAOIncidenciaPrincipalAutos', N'Ficha incidencia');

/* 1. Definiciones y existencia. Si es NULL, revisar permisos VIEW DEFINITION. */
SELECT p.Modulo, p.Nombre, SCHEMA_NAME(o.schema_id) AS Esquema,
       o.type_desc, OBJECT_DEFINITION(o.object_id) AS Definicion
FROM @P p LEFT JOIN sys.objects o ON o.name=p.Nombre AND o.type IN ('P','PC')
ORDER BY p.Modulo, p.Nombre;

/* 2. Contrato exacto, para preparar EXEC con parametros reales sin inventarlos. */
SELECT p.Modulo, p.Nombre, pa.parameter_id, pa.name AS Parametro,
       TYPE_NAME(pa.user_type_id) AS Tipo, pa.max_length, pa.precision, pa.scale, pa.is_output
FROM @P p JOIN sys.objects o ON o.name=p.Nombre AND o.type IN ('P','PC')
JOIN sys.parameters pa ON pa.object_id=o.object_id
ORDER BY p.Modulo,p.Nombre,pa.parameter_id;

/* 3. Rendimiento acumulado de los PA en cache (no confundir con una sola peticion).
   Requiere VIEW SERVER STATE / VIEW SERVER PERFORMANCE STATE segun version. */
BEGIN TRY
    SELECT p.Modulo, p.Nombre, SUM(s.execution_count) Ejecuciones,
           CONVERT(decimal(18,2),SUM(CONVERT(decimal(38,2),s.total_elapsed_time))/NULLIF(SUM(s.execution_count),0)/1000.0) AS Media_ms,
           CONVERT(decimal(18,2),MAX(s.max_elapsed_time)/1000.0) Max_ms,
           SUM(s.total_logical_reads) Lecturas, MAX(s.last_execution_time) UltimaEjecucion
    FROM @P p JOIN sys.objects o ON o.name=p.Nombre AND o.type IN ('P','PC')
    JOIN sys.dm_exec_procedure_stats s ON s.object_id=o.object_id AND s.database_id=DB_ID()
    GROUP BY p.Modulo,p.Nombre
    ORDER BY Media_ms DESC;
END TRY
BEGIN CATCH
    SELECT ERROR_MESSAGE() AS DiagnosticoDMV;
END CATCH;

/* 4. Ejemplos manuales de solo lectura: introducir matricula/registro de prueba
   antes de descomentar. Consultar primero los parametros de #2.
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
EXEC dbo.PA_DAOAsistencia_ObtenerAsistenciaPorId @IdAsistencia = 0;
EXEC dbo.PA_DAOAperturaExpress_ObtenerDatosVehiculo @Matricula = 'PRUEBA';
EXEC dbo.PA_DAOAperturaExpress_ObtenerDisposiciones @Matricula = 'PRUEBA';
EXEC dbo.PA_DAOAtencionCliente_ObtenerHistorialTalleres @Matricula = 'PRUEBA';
EXEC dbo.PA_DAOAtencionCliente_ObtenerExpedientesAbiertos @Matricula = 'PRUEBA';
SET STATISTICS TIME OFF;
SET STATISTICS IO OFF;
*/
