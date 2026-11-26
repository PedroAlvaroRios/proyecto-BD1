package org.proyectobd1.vista;

import java.awt.BorderLayout;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.Font;
import java.awt.event.WindowAdapter;
import java.awt.event.WindowEvent;
import java.io.IOException;
import java.nio.file.Path;
import java.sql.SQLException;
import java.util.List;
import javax.swing.JButton;
import javax.swing.JFrame;
import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.JPanel;
import javax.swing.JPasswordField;
import javax.swing.JScrollPane;
import javax.swing.JSplitPane;
import javax.swing.JTabbedPane;
import javax.swing.JTable;
import javax.swing.JTextArea;
import javax.swing.SwingUtilities;
import javax.swing.SwingWorker;
import javax.swing.table.DefaultTableModel;
import org.proyectobd1.modelo.ConsultaSql;
import org.proyectobd1.modelo.ConsultasModelo;
import org.proyectobd1.modelo.ResultadoSql;

public final class ConsultasWindow {
    private final JFrame frame = new JFrame("Mini Mundo Almacén - WMS");
    private final JLabel estadoConexion = new JLabel("Desconectado");
    private final JTabbedPane pestanasConsultas = new JTabbedPane();
    private ConsultasModelo modelo;

    private ConsultasWindow(List<ConsultaSql> consultas) {
        frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
        frame.setMinimumSize(new Dimension(1000, 680));
        frame.addWindowListener(new WindowAdapter() {
            @Override
            public void windowClosing(WindowEvent event) {
                cerrarConexion();
            }
        });

        JButton botonConectar = new JButton("Conectar / reconectar");
        botonConectar.addActionListener(event -> conectar());
        JPanel barra = new JPanel(new FlowLayout(FlowLayout.LEFT));
        barra.add(botonConectar);
        barra.add(estadoConexion);

        for (ConsultaSql consulta : consultas) {
            pestanasConsultas.addTab(consulta.titulo(), crearPestana(consulta));
        }

        frame.add(barra, BorderLayout.NORTH);
        frame.add(pestanasConsultas, BorderLayout.CENTER);
        frame.setLocationByPlatform(true);
    }

    public static void main(String[] args) {
        SwingUtilities.invokeLater(() -> {
            try {
                Path archivo = ConsultasModelo.buscarArchivoConsultas();
                ConsultasWindow ventana =
                        new ConsultasWindow(ConsultasModelo.cargarConsultas(archivo));
                ventana.frame.setVisible(true);
                ventana.conectar();
            } catch (IOException exception) {
                JOptionPane.showMessageDialog(
                        null,
                        "No se pudieron cargar las consultas: " + exception.getMessage(),
                        "Error al iniciar",
                        JOptionPane.ERROR_MESSAGE);
            }
        });
    }

    private JPanel crearPestana(ConsultaSql consulta) {
        JPanel panel = new JPanel(new BorderLayout(8, 8));
        JTextArea textoSql = new JTextArea(consulta.sql());
        textoSql.setEditable(false);
        textoSql.setFont(new Font(Font.MONOSPACED, Font.PLAIN, 13));
        textoSql.setLineWrap(false);
        JTabbedPane resultados = new JTabbedPane();

        JButton botonEjecutar = new JButton("Ejecutar consulta");
        botonEjecutar.addActionListener(event -> ejecutar(consulta, resultados, botonEjecutar));
        JPanel controles = new JPanel(new FlowLayout(FlowLayout.LEFT));
        controles.add(botonEjecutar);

        JSplitPane divisor = new JSplitPane(
                JSplitPane.VERTICAL_SPLIT,
                new JScrollPane(textoSql),
                resultados);
        divisor.setResizeWeight(0.45);
        panel.add(controles, BorderLayout.NORTH);
        panel.add(divisor, BorderLayout.CENTER);
        return panel;
    }

    private void conectar() {
        String host = System.getenv().getOrDefault("DB_HOST", "localhost");
        String puerto = System.getenv().getOrDefault("DB_PORT", "3306");
        String baseDatos = System.getenv().getOrDefault("DB_NAME", "mini_mundo_almacen");
        String usuario = System.getenv().getOrDefault("DB_USER", "root");
        String claveEntorno = System.getenv("DB_PASSWORD");
        char[] clave;

        if (claveEntorno == null || claveEntorno.isBlank()) {
            JPasswordField campoClave = new JPasswordField(24);
            int opcion = JOptionPane.showConfirmDialog(
                    frame,
                    new Object[] {"Contraseña de MySQL para " + usuario + ":", campoClave},
                    "Conectar a MySQL",
                    JOptionPane.OK_CANCEL_OPTION,
                    JOptionPane.PLAIN_MESSAGE);
            if (opcion != JOptionPane.OK_OPTION) {
                return;
            }
            clave = campoClave.getPassword();
        } else {
            clave = claveEntorno.toCharArray();
        }

        cerrarConexion();
        estadoConexion.setText("Conectando...");
        new SwingWorker<ConsultasModelo, Void>() {
            @Override
            protected ConsultasModelo doInBackground() throws SQLException {
                return ConsultasModelo.conectar(host, puerto, baseDatos, usuario, clave);
            }

            @Override
            protected void done() {
                java.util.Arrays.fill(clave, '\0');
                try {
                    ConsultasModelo nuevoModelo = get();
                    modelo = nuevoModelo;
                    estadoConexion.setText(
                            "Conectado: " + usuario + "@" + host + "/" + baseDatos);
                } catch (Exception exception) {
                    estadoConexion.setText("Desconectado");
                    Throwable causa = exception.getCause() == null
                            ? exception : exception.getCause();
                    JOptionPane.showMessageDialog(
                            frame,
                            "No se pudo conectar a MySQL: " + causa.getMessage(),
                            "Error de conexión",
                            JOptionPane.ERROR_MESSAGE);
                }
            }
        }.execute();
    }

    private void ejecutar(ConsultaSql consulta, JTabbedPane resultados, JButton boton) {
        if (modelo == null) {
            JOptionPane.showMessageDialog(
                    frame,
                    "Conéctate a MySQL antes de ejecutar consultas.",
                    "Sin conexión",
                    JOptionPane.WARNING_MESSAGE);
            return;
        }

        boton.setEnabled(false);
        estadoConexion.setText("Ejecutando: " + consulta.titulo());
        ConsultasModelo modeloActual = modelo;
        new SwingWorker<List<ResultadoSql>, Void>() {
            @Override
            protected List<ResultadoSql> doInBackground() throws SQLException {
                return modeloActual.ejecutar(consulta);
            }

            @Override
            protected void done() {
                boton.setEnabled(true);
                try {
                    mostrarResultados(resultados, get());
                    estadoConexion.setText("Conectado");
                } catch (Exception exception) {
                    estadoConexion.setText("Error en la consulta");
                    Throwable causa = exception.getCause() == null
                            ? exception : exception.getCause();
                    JOptionPane.showMessageDialog(
                            frame,
                            "Falló la pestaña \"" + consulta.titulo()
                                    + "\": " + causa.getMessage(),
                            "Error al ejecutar",
                            JOptionPane.ERROR_MESSAGE);
                }
            }
        }.execute();
    }

    private void mostrarResultados(
            JTabbedPane pestanaResultados, List<ResultadoSql> resultados) {
        pestanaResultados.removeAll();
        int numero = 0;
        for (ResultadoSql resultado : resultados) {
            numero++;
            if (resultado.tieneFilas()) {
                pestanaResultados.addTab(
                        resultado.titulo(),
                        new JScrollPane(crearTabla(resultado)));
            } else {
                JTextArea mensaje = new JTextArea(
                        "Consulta ejecutada. Filas afectadas: " + resultado.filasAfectadas());
                mensaje.setEditable(false);
                pestanaResultados.addTab(
                        resultado.titulo().isBlank() ? "Ejecución " + numero : resultado.titulo(),
                        new JScrollPane(mensaje));
            }
        }
        if (resultados.isEmpty()) {
            JTextArea mensaje = new JTextArea("La consulta no devolvió resultados.");
            mensaje.setEditable(false);
            pestanaResultados.addTab("Resultado", new JScrollPane(mensaje));
        }
    }

    private JTable crearTabla(ResultadoSql resultado) {
        DefaultTableModel datos = new DefaultTableModel(
                resultado.columnas().toArray(), 0) {
            @Override
            public boolean isCellEditable(int fila, int columna) {
                return false;
            }
        };
        for (List<Object> fila : resultado.filas()) {
            datos.addRow(fila.toArray());
        }
        return new JTable(datos);
    }

    private void cerrarConexion() {
        if (modelo == null) {
            return;
        }
        try {
            modelo.close();
            modelo = null;
        } catch (SQLException exception) {
            JOptionPane.showMessageDialog(
                    frame,
                    "No se pudo cerrar la conexión: " + exception.getMessage(),
                    "Error al cerrar",
                    JOptionPane.ERROR_MESSAGE);
        }
    }
}
