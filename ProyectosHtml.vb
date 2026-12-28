Option Strict On
Imports System
Imports System.Data
Imports System.Globalization
Imports System.Text
Imports System.Web
Imports System.Web.Mvc

Namespace Models
    Public NotInheritable Class ProyectosHtml
        Private Sub New()
        End Sub

        Private Shared Function T(k As String) As String
            Return PgaTexto.Obtener("Proyectos", k)
        End Function

        Private Shared Function E(s As String) As String
            Return HttpUtility.HtmlEncode(If(s, ""))
        End Function

        Private Shared Function A(s As String) As String
            Return HttpUtility.HtmlAttributeEncode(If(s, ""))
        End Function

        Private Shared Function Hidden(n As String, v As String) As String
            Return "<input type='hidden' name='" & A(n) & "' value='" & A(v) & "' />"
        End Function

        Private Shared Function Input(n As String, clave As String, v As String, Optional max As Integer = 50) As String
            Return "<label><span>" & E(T(clave)) & "</span><input type='text' name='" & A(n) & "' maxlength='" & max.ToString(CultureInfo.InvariantCulture) & "' value='" & A(v) & "' /></label>"
        End Function

        Public Shared Function CampoFicha(c As CampoAutorizacion, editar As Boolean, traducir As Func(Of String, String)) As String
            If c.Tipo = "flag" Then
                Dim control As New TagBuilder("input")
                control.MergeAttribute("type", "checkbox")
                control.MergeAttribute("name", c.Nombre)
                control.MergeAttribute("value", "1")
                If c.Valor = "1" Then control.MergeAttribute("checked", "checked")
                If Not editar OrElse c.Valor = "" Then control.MergeAttribute("disabled", "disabled")
                Dim marca As String = If(editar AndAlso c.Valor <> "", Hidden("cfgflag_" & c.Nombre, "1"), "")
                Return "<label class='pga-structure-check'>" & marca & control.ToString(TagRenderMode.SelfClosing) & "<span>" & E(traducir(c.Clave)) & "</span></label>"
            End If
            If editar AndAlso c.Tipo <> "readonly" Then Return AutorizacionHtml.RenderCampo(c, True, traducir)
            Dim valor As String = c.Valor
            For Each opcion As SelectListItem In c.Opciones
                If opcion.Value = c.Valor Then valor = opcion.Text
            Next
            If c.Tipo = "date" Then
                Dim fecha As DateTime
                If DateTime.TryParseExact(valor, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, fecha) Then valor = fecha.ToString("dd/MM/yyyy", CultureInfo.InvariantCulture)
            End If
            Return "<label><span>" & E(traducir(c.Clave)) & "</span><input type='text' readonly value='" & A(valor) & "' /></label>"
        End Function

        Public Shared Function Grid(m As ProyectosViewModel, b As ProyectoBloque, url As UrlHelper, token As String, Optional paginar As Boolean = False) As String
            Dim html As New StringBuilder()
            html.Append("<section class='pga-frame'><div class='pga-frame-toolbar'><h2>").Append(E(If(paginar, T("Results"), T(b.Clave)))).Append("</h2><div class='pga-auth-grid-tools'>")
            If b.Accion = "Relacion" AndAlso m.PuedeEditar Then
                Dim alta As String = url.Action("EditarRelacion", "Proyectos", New With {.id = m.Registro, .parte = b.Clave})
                html.Append("<a class='pga-icon-button pga-auth-toolbar-icon' href='").Append(A(alta)).Append("' title='").Append(A(T("New") & " · " & T(b.Clave))).Append("' aria-label='").Append(A(T("New") & " · " & T(b.Clave))).Append("'>+</a>")
            End If
            html.Append("<span class='pga-auth-count'>").Append(E(T("Total"))).Append(": ").Append(b.Datos.Rows.Count).Append("</span></div></div>")
            If b.ErrorConsulta Then
                html.Append("<p role='alert'>").Append(E(T("SearchError"))).Append("</p></section>")
                Return html.ToString()
            End If
            If b.Datos.Rows.Count = 0 Then
                html.Append("<p>").Append(E(T("NoData"))).Append("</p></section>")
                Return html.ToString()
            End If
            Dim enlace As Boolean = b.Accion = "Ficha" OrElse b.Accion = "Riesgo"
            Dim acciones As Boolean = True
            Dim mocAdd As Boolean = m.PuedeEditar AndAlso b.Accion = "MocAdd"
            If mocAdd Then
                html.Append("<form method='post' data-pga-loading-form action='").Append(A(url.Action("GuardarMOC", "Proyectos"))).Append("'>").Append(token).Append(Hidden("matricula", m.Matricula))
            End If
            html.Append("<div class='pga-table-scroll'><table class='pga-grid'><thead><tr>")
            For Each c As String In b.Columnas
                html.Append("<th scope='col'>").Append(E(T(c))).Append("</th>")
            Next
            If acciones Then html.Append("<th scope='col'>").Append(E(T("Actions"))).Append("</th>")
            html.Append("</tr></thead><tbody>")
            Dim inicio As Integer = If(paginar, (m.Pagina - 1) * 20, 0)
            Dim fin As Integer = If(paginar, Math.Min(m.Pagina * 20, b.Datos.Rows.Count), b.Datos.Rows.Count)
            For i As Integer = inicio To fin - 1
                Dim fila As DataRow = b.Datos.Rows(i)
                html.Append("<tr>")
                For Each c As String In b.Columnas
                    html.Append("<td>").Append(E(ProyectosViewModel.Valor(fila, c))).Append("</td>")
                Next
                If acciones Then
                    html.Append("<td class='pga-grid-action-cell'>")
                    Dim registro As Integer
                    If Integer.TryParse(ProyectosViewModel.Valor(fila, b.ClaveRegistro), registro) AndAlso registro > 0 Then
                        Dim id As String = registro.ToString(CultureInfo.InvariantCulture)
                        Dim editar As String = "pga-grid-action pga-grid-edit"
                        Dim titulo As String = A(T("Edit"))
                        If enlace Then
                            Dim abrir As String = If(m.PuedeEditar, T("OpenRecord"), T("ViewRecord"))
                            html.Append("<a class='").Append(editar).Append("' href='").Append(A(url.Action(b.Accion, "Proyectos", New With {.id = registro}))).Append("' title='").Append(A(abrir)).Append("' aria-label='").Append(A(abrir)).Append("'>&#9998;</a>")
                        ElseIf b.Accion = "Relacion" AndAlso m.PuedeEditar Then
                            Dim editarUrl As String = url.Action("EditarRelacion", "Proyectos", New With {.id = m.Registro, .parte = b.Clave, .registro = registro})
                            html.Append("<a class='").Append(editar).Append("' href='").Append(A(editarUrl)).Append("' title='").Append(titulo).Append("'>&#9998;</a>")
                            html.Append("<form class='pga-related-delete' method='post' action='").Append(A(url.Action("BajaRelacion", "Proyectos", New With {.id = m.Registro}))).Append("'>")
                            html.Append(token).Append(Hidden("registro", id)).Append(Hidden("parte", b.Clave))
                            html.Append("<button type='submit' data-pga-baja-detalle class='pga-grid-action pga-grid-danger' title='").Append(A(T("Delete"))).Append("'>&#215;</button></form>")
                        ElseIf mocAdd Then
                            html.Append("<input type='checkbox' name='servicios' value='").Append(id).Append("' aria-label='").Append(A(T("Select") & " " & id)).Append("' />")
                        ElseIf m.PuedeEditar AndAlso b.Accion = "MocDelete" Then
                            html.Append("<form method='post' data-pga-loading-form action='").Append(A(url.Action("GuardarMOC", "Proyectos"))).Append("'>").Append(token).Append(Hidden("matricula", m.Matricula)).Append(Hidden("servicios", id)).Append(Hidden("eliminar", "true"))
                            html.Append("<details><summary class='pga-grid-action pga-grid-danger' title='").Append(A(T("Delete"))).Append("' aria-label='").Append(A(T("Delete"))).Append("'>&#215;</summary><p>").Append(E(T("ConfirmMocDelete"))).Append("</p><button class='pga-dialog-primary' type='submit'>").Append(E(T("Confirm"))).Append("</button></details></form>")
                        ElseIf m.PuedeEditar AndAlso b.Accion = "CodigoEntidad" Then
                            Dim campo As String = If(m.Tab = "reparadores", "CodigoReparadorCliente", "CodigoColaboradorCliente")
                            If b.Datos.Columns.Contains(campo) Then
                                html.Append("<details><summary class='").Append(editar).Append("' title='").Append(titulo).Append("' aria-label='").Append(titulo).Append("'>&#9998;</summary>")
                                html.Append("<form method='post' data-pga-loading-form action='").Append(A(url.Action("GuardarCodigo", "Proyectos"))).Append("'>").Append(token).Append(Hidden("id", m.Registro.ToString(CultureInfo.InvariantCulture))).Append(Hidden("tab", m.Tab)).Append(Hidden("registro", id)).Append(Input("codigo", campo, ProyectosViewModel.Valor(fila, campo), 30)).Append("<button class='pga-dialog-primary' type='submit'>").Append(E(T("Save"))).Append("</button></form></details>")
                            End If
                        ElseIf m.PuedeEditar AndAlso b.Accion = "EditarCuenta" Then
                            If b.Datos.Columns.Contains("CuentaContable") AndAlso b.Datos.Columns.Contains("CuentaContableOracle") Then
                                html.Append("<details><summary class='").Append(editar).Append("' title='").Append(titulo).Append("' aria-label='").Append(titulo).Append("'>&#9998;</summary><form method='post' data-pga-loading-form action='").Append(A(url.Action("GuardarCuenta", "Proyectos"))).Append("'>").Append(token).Append(Hidden("id", m.Registro.ToString(CultureInfo.InvariantCulture))).Append(Hidden("registro", id)).Append(Input("cuenta", "CuentaContable", ProyectosViewModel.Valor(fila, "CuentaContable"))).Append(Input("oracle", "CuentaContableOracle", ProyectosViewModel.Valor(fila, "CuentaContableOracle"))).Append("<button class='pga-dialog-primary' type='submit'>").Append(E(T("Save"))).Append("</button></form></details>")
                            End If
                        ElseIf m.PuedeEditar AndAlso b.Accion = "EditarVehiculo" Then
                            If b.Datos.Columns.Contains("Version") AndAlso b.Datos.Columns.Contains("NumeroBastidor") AndAlso b.Datos.Columns.Contains("NumeroMotor") AndAlso b.Datos.Columns.Contains("CentroCoste") Then
                                html.Append("<details><summary class='").Append(editar).Append("' title='").Append(titulo).Append("' aria-label='").Append(titulo).Append("'>&#9998;</summary><form method='post' data-pga-loading-form action='").Append(A(url.Action("GuardarVehiculo", "Proyectos"))).Append("'>").Append(token).Append(Hidden("id", m.Registro.ToString(CultureInfo.InvariantCulture))).Append(Hidden("vehiculo", id))
                                html.Append(Input("version", "Version", ProyectosViewModel.Valor(fila, "Version"))).Append(Input("bastidor", "NumeroBastidor", ProyectosViewModel.Valor(fila, "NumeroBastidor"))).Append(Input("motor", "NumeroMotor", ProyectosViewModel.Valor(fila, "NumeroMotor"))).Append(Input("centro", "CentroCoste", ProyectosViewModel.Valor(fila, "CentroCoste"))).Append("<button class='pga-dialog-primary' type='submit'>").Append(E(T("Save"))).Append("</button></form></details>")
                            End If
                        End If
                    End If
                    If Not enlace AndAlso Not mocAdd AndAlso Not (m.PuedeEditar AndAlso b.Accion = "Relacion") Then
                        Dim detalle As New StringBuilder()
                        For Each columna As String In b.Columnas
                            detalle.Append(T(columna)).Append(": ").Append(ProyectosViewModel.Valor(fila, columna)).AppendLine()
                        Next
                        html.Append("<button type='button' class='pga-grid-action' data-pga-caption='").Append(A(T(b.Clave))).Append("' data-pga-view='").Append(A(detalle.ToString())).Append("' title='").Append(A(T("ViewRecord"))).Append("' aria-label='").Append(A(T("ViewRecord"))).Append("'><svg viewBox='0 0 24 24' width='15' height='15' fill='none' stroke='currentColor' stroke-width='2'><circle cx='10' cy='10' r='6'/><path d='M15 15l6 6'/></svg></button>")
                    End If
                    html.Append("</td>")
                End If
                html.Append("</tr>")
            Next
            html.Append("</tbody></table></div>")
            If mocAdd Then
                html.Append("<div class='pga-actions'><button type='submit' class='pga-dialog-primary'>").Append(E(T("AddMoc"))).Append("</button></div></form>")
            End If
            If paginar Then
                Dim total As Integer = Math.Max(1, CInt(Math.Ceiling(b.Datos.Rows.Count / 20.0)))
                Dim valores As New System.Web.Routing.RouteValueDictionary From {{"id", m.Pantalla}, {"buscar", True}}
                For Each c As CampoAutorizacion In m.Filtros
                    valores(c.Nombre) = c.Valor
                Next
                html.Append("<nav class='pga-grid-pager' aria-label='").Append(A(T("Pagination"))).Append("'>")
                If m.Pagina > 1 Then
                    valores("pagina") = m.Pagina - 1
                    html.Append("<a href='").Append(A(url.Action("Index", "Proyectos", valores))).Append("'>").Append(E(T("Previous"))).Append("</a>")
                End If
                html.Append("<span>").Append(m.Pagina).Append(" / ").Append(total).Append("</span>")
                If m.Pagina < total Then
                    valores("pagina") = m.Pagina + 1
                    html.Append("<a href='").Append(A(url.Action("Index", "Proyectos", valores))).Append("'>").Append(E(T("Next"))).Append("</a>")
                End If
                html.Append("</nav>")
            End If
            html.Append("</section>")
            Return html.ToString()
        End Function
    End Class
End Namespace
