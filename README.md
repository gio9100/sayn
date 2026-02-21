# SAYNC — Sistema de Asistencia y Notificación CBTIS 52

SAYNC es una aplicación integral desarrollada en **Flutter** para el **CBTIS 52**, diseñada para modernizar y facilitar el control de asistencia de los alumnos mediante biometría facial y comunicación directa con los padres de familia.

---

## 🚀 Características Principales

1.  **Biometría Facial**: Identificación de alumnos en milisegundos usando **Google ML Kit** y el detector de rostros.
2.  **Modo Kiosco**: Pantalla dedicada exclusiva para el acceso de alumnos con retroalimentación visual en tiempo real.
3.  **Notificaciones Automáticas**: Envío de avisos automáticos por **WhatsApp** a los padres cuando un alumno llega o cuando falta.
4.  **Portal Administrativo**: Gestión de alumnos, carreras, usuarios y reportes de inasistencias en tiempo real.
5.  **Portal de Padres**: Espacio exclusivo para que los padres consulten el historial de asistencia y estadísticas de sus hijos.
6.  **Justificaciones**: Sistema para que el administrativo pueda justificar faltas pasadas con evidencia fotográfica.

---

## 🏗️ Arquitectura del Proyecto

El código está organizado de forma limpia y modular:

-   `lib/models/`: Clases de datos (`Student`, `Attendance`, `Parent`).
-   `lib/screens/`: Todas las pantallas de la interfaz de usuario.
-   `lib/services/`: Lógica pesada, conexión a Base de Datos SQLite y lógica de Biometría.
-   `lib/utils/`: Herramientas auxiliares para la cámara y manejo de imágenes.
-   `assets/`: Iconos, logotipos y fuentes oficiales (Poppins).

---

## 📊 Base de Datos (SQLite)

La aplicación utiliza una base de datos local (v7) con las siguientes tablas:

### 1. `students` (Alumnos)
- `id` (PK): Matrícula institucional.
- `name`: Nombre completo.
- `specialty`: Carrera técnica.
- `semester`: Semestre (1-6).
- `parentPhone`: Teléfono para notificaciones.
- `faceFeatures`: Vector de características biométricas (JSON).

### 2. `attendance` (Asistencias)
- `studentId`: Llave foránea al alumno.
- `timestamp`: Fecha y hora exacta.
- `status`: ASISTENCIA, FALTA o JUSTIFICADO.
- `notes`: Justificación o detalles adicionales.

### 3. `parents` (Padres de Familia)
- `id`: Autoincremental.
- `name`: Nombre del padre.
- `phone`: Usuario para login.
- `password`: Contraseña de acceso.

### 4. `parent_student` (Vínculos)
Relación muchos-a-muchos entre padres y alumnos para que un padre pueda ver a varios hijos y viceversa.

---

## 🛠️ Tecnologías Usadas

-   **Flutter & Dart**: Framework principal.
-   **sqflite**: Base de Datos local (soporta Windows vía FFI).
-   **google_mlkit_face_detection**: Motor de inteligencia artificial para biometría.
-   **camera**: Control de hardware de video.
-   **url_launcher**: Integración con WhatsApp.
-   **flutter_native_splash**: Pantalla de carga profesional.

---

## 👨‍💻 Cómo Empezar

1.  Clona el repositorio.
2.  Ejecuta `flutter pub get` para instalar dependencias.
3.  Asegúrate de tener un dispositivo conectado o emulador.
4.  Corre la app con `flutter run`.

### Credenciales por Defecto (Admin):
- **Usuario**: `admin`
- **Contraseña**: `admin123`

---

## ✍️ Notas de Desarrollo (Comentarios)
Todo el código fuente ha sido redactado con **comentarios informales y fáciles de leer** para que cualquier desarrollador entienda la lógica del negocio "en lenguaje humano" sin complicaciones técnicas innecesarias.

---
© 2024 SAYNC Project - CBTIS 52
