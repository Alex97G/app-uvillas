# Acceso, cuenta y configuración

La guía actualizada de correo, Google, Gemini y uso sin conexión está en `docs/Acceso-y-configuracion.md`.

# Uvilla AI: Gemini y modelos por muestra

Proyecto actualizado en:

`C:\Users\guamb\StudioProjects\Nueva carpeta\uvillas\uvillas`

La aplicación conserva cámara, galería, análisis en vivo, barra inferior Inicio/Historial y pantalla independiente de resultados. La paleta usa fondos de verde bosque casi negro, acentos verde brillante, rojo para muestras enfermas y dorado para maduración de frutos.

## Activar Gemini

En Android Studio, abre **Run → Edit Configurations**, selecciona la configuración Flutter y agrega en **Additional run args**:

```text
--dart-define=GEMINI_API_KEY=TU_CLAVE
```

Reemplaza `TU_CLAVE` por tu clave. Detén la aplicación y vuelve a ejecutarla; una recarga en caliente no aplica estos argumentos.

Con la clave configurada, al abrir un resultado sin informe guardado se consulta automáticamente Gemini con la fotografía, el tipo de muestra, la categoría y la confianza del modelo local. Sus respuestas completan **Descripción**, **Síntomas**, **Posibles causas** y **Recomendaciones**, y se guardan junto al análisis en el historial. Puedes actualizarlas con el botón de la pantalla de resultados.

Sin la clave o sin conexión, sigue funcionando la clasificación local. Se muestra información general y puedes reintentar la consulta. Gemini no sustituye la categoría ni el porcentaje del modelo TFLite.

El modelo remoto predeterminado es `gemini-3.8-flash`, recomendado actualmente por [Google para proyectos nuevos](https://ai.google.dev/gemini-api/docs/deprecations). Para usar otro modelo compatible que tengas habilitado, agrega también `--dart-define=GEMINI_MODEL=NOMBRE_DEL_MODELO`. La integración solicita los campos mediante [salida estructurada de Gemini](https://ai.google.dev/gemini-api/docs/structured-output).

## Modelos por muestra

Los modelos enviados el 11 de octubre de 2026 ya están instalados: hojas (8 clases), frutos (7 clases) y tallos (4 clases). Cada carpeta está registrada en la aplicación:

| Muestra elegida | Carpeta | Archivos requeridos |
| --- | --- | --- |
| Hoja | `assets/models/hojas/` | `model_unquant.tflite` y `labels.txt` |
| Fruto | `assets/models/frutos/` | `model_unquant.tflite` y `labels.txt` |
| Tallo | `assets/models/tallos/` | `model_unquant.tflite` y `labels.txt` |

Puedes agregarlos uno por uno. Cada muestra usa su modelo específico cuando están presentes ambos archivos. Si todavía no existe ese par, usa el modelo actual de nueve clases en `assets/model/`. Si agregas solamente uno de los dos archivos, la aplicación muestra un error para evitar combinar un modelo con etiquetas incorrectas.

Después de agregar o reemplazar los archivos, ejecuta **Flutter Pub Get**, detén la aplicación y vuelve a ejecutarla. Los archivos se empaquetan al compilar; no basta con una recarga en caliente. La carpeta contiene un `LEEME.txt` de ayuda: conserva ese archivo hasta incorporar tus modelos.

## Formato de los modelos

Exporta modelos de clasificación TFLite **float32** para imágenes RGB. La entrada debe tener forma `[1, alto, ancho, 3]`; la aplicación lee sus dimensiones y ajusta la imagen automáticamente. La salida debe tener forma `[1, número_de_clases]` con probabilidades de clasificación. Los modelos cuantizados int8/uint8 y modelos de detección no están contemplados en esta configuración.

Cada `labels.txt` tiene una clase por línea, en el **mismo orden de salida del modelo**. Admite nombres simples o etiquetas con prefijo numérico, como `0 Hoja Sana`. No reordenes las etiquetas. Cada modelo puede tener un número diferente de clases.

La normalización predeterminada es `(valor_RGB - 127.5) / 127.5`, es decir, de -1 a 1. Si entrenas con otra normalización, cambia `inputMean` y `inputStd` del modelo correspondiente en `lib/config/model_config.dart`. Por ejemplo, para valores entre 0 y 1 usa `inputMean: 0` e `inputStd: 255`. Utiliza los mismos valores empleados durante el entrenamiento.

Para aprovechar los indicadores de estado, usa nombres claros de uvilla como `Hoja Sana`, `Hoja Enferma`, `Tallo Sano`, `Fruto Maduro` o el nombre específico de tu clase. No cambies las etiquetas de un modelo ya exportado sin mantener su correspondencia con las clases.

Cada registro conserva las probabilidades originales y una huella del modelo empleado. Reemplazar modelos no modifica resultados anteriores. Ya se han incluido los tres modelos separados entrenados que enviaste. Los análisis realizados con el modelo combinado anterior conservan sus resultados y muestran un aviso.

## Comprobaciones y respaldo

El análisis de código terminó sin problemas y pasaron **20 pruebas automatizadas**: navegación, historial, etiquetas, normalización, selección por muestra, consultas simuladas a Gemini, presentación de sus secciones y guardado simultáneo de informes y análisis.

Los tres modelos separados se ejecutaron con TensorFlow Lite y produjeron salidas de 8, 7 y 4 probabilidades. Las consultas a Gemini se probaron con respuestas simuladas. Falta verificar una consulta real con tu clave y probar cámara e inferencia en tu teléfono. Las pruebas no evalúan la precisión agrícola de futuros modelos.

La versión anterior a instalar los modelos separados está en `backups/modelos_separados_20261011_212528`. La versión anterior a integrar Gemini está en `backups/gemini_modelos_20261006_085042` dentro del proyecto. El respaldo de la adaptación inicial está en `backups/base_maiz_20261006_081551`.
