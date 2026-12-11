# Uvillas: acceso, Gemini y uso sin conexión

Los cambios se aplican al mismo proyecto de Android Studio:

`C:\Users\guamb\StudioProjects\Nueva carpeta\uvillas\uvillas`

**APK actual: `Uvillas-Firebase-debug.apk`.** Esta versión ya incorpora la conexión con Firebase. Instálala sobre la versión anterior para conservar los datos. Si entra directamente al modo sin cuenta, abre **Cuenta → Ingresar o crear una cuenta** para acceder con correo o Google.

## Qué cambia en la aplicación

- Pantalla de **Ingresar** y **Registrarme**, con correo y contraseña.
- Acceso y creación de cuenta mediante **Continuar con Google**.
- Recuperación de contraseña por correo.
- Botón **Continuar sin conexión**, visible en la pantalla de acceso.
- Pestaña **Cuenta**, para consultar el acceso actual, cambiar el modo de conexión y cerrar sesión.

La elección de acceso sin cuenta se recuerda en este dispositivo. Las cuentas de Firebase también conservan la sesión entre aperturas, según la [documentación de persistencia de Firebase](https://firebase.google.com/docs/auth/flutter/start#persisting_authentication_state). Iniciar sesión o registrarse por primera vez requiere conexión.

## Usarla sin iniciar sesión

1. Abre Uvillas y pulsa **Continuar sin conexión**.
2. Usa cámara, galería y los modelos de hojas, frutos y tallos normalmente.
3. Al volver a abrir, la app conserva esa elección y entra al análisis.

En **Cuenta → Modo sin conexión** puedes pausar o permitir las consultas a Gemini. También puedes permitirlas cuando usas la app sin cuenta: no necesitas Firebase para consultar Gemini con tu clave configurada.

Con el modo sin conexión activado, la aplicación no inicia consultas a Gemini y mantiene disponibles las descripciones generales y los informes ya guardados. Los tres modelos TFLite siguen ejecutándose en el dispositivo.

El historial es local. Cada cuenta tiene su propio historial en este dispositivo. Los análisis anteriores a esta integración se conservan en el acceso sin cuenta; no se asignan automáticamente a una cuenta nueva. No se incorporó sincronización del historial en la nube.

## Dónde poner la clave de Gemini

Abre **`config/keys.json`** dentro del proyecto. En la vista **Project** de Android Studio verás la carpeta `config` junto a `lib` y `android`.

```json
{
  "GEMINI_API_KEY": "PEGA_AQUI_TU_CLAVE"
}
```

Reemplaza solamente el texto entre comillas. Conserva una clave válida que ya aparezca allí. Este archivo está excluido de Git y no se declara como un recurso de imágenes de la app.

La configuración **main.dart** de Android Studio queda preparada con estos argumentos adicionales:

```text
--dart-define-from-file=config/keys.json --no-pub
```

Se conservan los demás argumentos que ya tenías. Una clave anterior de Gemini en los argumentos de ejecución se traslada al archivo local para tener un solo lugar de configuración.

Después de cambiar la clave, **detén y vuelve a ejecutar** la app: la recarga en caliente no actualiza los valores compilados. En **Cuenta**, desactiva **Modo sin conexión** para permitir las consultas.

Para ejecutar desde PowerShell, estando dentro del proyecto:

```powershell
flutter run --no-pub --dart-define-from-file=config/keys.json
```

La configuración se lee desde `lib/config/app_config.dart`. Para distribuir públicamente la app, una clave compilada en el cliente puede extraerse; las consultas de producción deben pasar por un servidor que proteja esa clave.

## Activar correo y Google con Firebase

**Firebase ya está preparado en la nube.** El proyecto es **Uvillas AI** (`uvillas-ai`), en el plan gratuito Spark. Se registró **Uvillas Android**, con paquete `com.example.uvillas`, y se añadieron las huellas SHA-1 y SHA-256 del certificado de esta APK. Correo/contraseña y Google ya están habilitados.

**La vinculación está completada.** El archivo actualizado `google-services.json` que proporcionaste está incorporado en `android/app/google-services.json`. La APK se recompiló y se verificó que contiene el identificador de Firebase, el cliente OAuth web y los tres modelos. Su firma coincide con las huellas registradas en Firebase. La entrega anterior `Uvillas-Login-Offline-debug.apk` corresponde a la versión previa a esta vinculación; utiliza la APK actual.

Los pasos siguientes documentan la configuración de Firebase y sirven para futuras reconstrucciones; todos los pasos ya se realizaron para esta APK:

1. Abre la [consola de Firebase](https://console.firebase.google.com/) con tu cuenta de Google y crea un proyecto para Uvillas.
2. Añade una app **Android** con el identificador exacto **`com.example.uvillas`**.
3. Añade las huellas **SHA-1 y SHA-256** del certificado con el que ejecutas la app. Para obtenerlas, abre la terminal del proyecto y ejecuta:

   ```powershell
   $env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.12.101-hotspot"
   cd android
   .\gradlew.bat signingReport
   cd ..
   ```

4. En **Authentication → Sign-in method**, habilita **Correo electrónico/contraseña** y **Google**. Configura el correo de soporte que solicita Google.
5. Descarga el archivo Android actualizado **`google-services.json`** y colócalo exactamente en **`android/app/google-services.json`**. Si lo descargaste antes de habilitar Google o añadir las huellas, vuelve a descargarlo.
6. Comprueba que corresponda al paquete `com.example.uvillas` y que incluya el cliente OAuth web que Google genera al habilitar ese proveedor. La [documentación del complemento de Google](https://pub.dev/packages/google_sign_in_android#integration) explica los requisitos del archivo y de las huellas.
7. Detén la app y vuelve a compilarla. En el emulador utiliza una imagen con **Google Play**, o prueba en un teléfono con servicios de Google.

El proyecto aplica el complemento de Google Services cuando encuentra ese archivo. No se incluyeron identificadores ni credenciales inventadas. La autenticación se implementa con los servicios oficiales de [Firebase para correo y contraseña](https://firebase.google.com/docs/auth/flutter/password-auth) y [Firebase para Google](https://firebase.google.com/docs/auth/flutter/federated-auth#google).

Si después de añadir el archivo sigues entrando directamente sin cuenta, abre **Cuenta → Ingresar o crear una cuenta**. Al cerrar una sesión de cuenta se vuelve a la pantalla de acceso, sin borrar el historial guardado.

## Android Studio y dependencias

Se añadieron `firebase_core`, `firebase_auth`, `google_sign_in` y `shared_preferences`. Los paquetes se prepararon en la caché local. Se mantiene `--no-pub` para que el botón Ejecutar no repita la consulta de paquetes por internet.

Para compilar esta versión se requiere Android 7.0 o posterior. Se añadió `android/gradle/gradle-daemon-jvm.properties` para que Gradle utilice Java 21, ya instalado en el equipo, en lugar del Java 25 incluido en Android Studio. Esta selección se limita al proyecto y sigue el mecanismo de [criterios de JVM de Gradle](https://docs.gradle.org/current/userguide/gradle_daemon.html#sec:daemon_jvm_criteria). Se actualizó Kotlin a 2.4.21 y se migró su configuración de compilador para admitir las bibliotecas de autenticación de Firebase; la [tabla oficial de compatibilidad](https://kotlinlang.org/docs/gradle-configure-project.html) contempla la versión de Gradle de este proyecto.

## Validación y límites

El análisis de código terminó sin errores. Las 30 pruebas automatizadas comprueban formularios, registro, Google mediante un servicio simulado, restauración de sesión, acceso sin Firebase, separación de historiales, bloqueo de Gemini offline y las funciones de análisis anteriores.

Se compiló correctamente una APK Android de depuración con Firebase y los tres modelos. Contra el proyecto real de Firebase se comprobaron el registro por correo, el inicio de sesión, el rechazo de una contraseña incorrecta, la actualización del nombre y la renovación de sesión. La cuenta temporal creada exclusivamente para estas comprobaciones se eliminó al terminar. El informe está en `Verificacion-Firebase-Uvillas.json`.

Google está habilitado en la consola, su cliente OAuth está incluido en la APK y el certificado coincide con el registrado. No había un dispositivo Android conectado para comprobar el selector de cuenta Google en un teléfono. Esa primera entrada se realiza al instalar la APK.

Gemini mantiene sus pruebas simuladas; no se enviaron consultas con tu clave durante esta integración. La APK incluye el valor local configurado en `config/keys.json`. Si ese valor es un ejemplo o una clave no válida, reemplázalo por la clave real de Gemini y recompila. El archivo de Firebase y la clave de Gemini son configuraciones distintas.

El respaldo anterior a estos cambios está en `backups/autenticacion_20261030_071504` dentro del proyecto.

La APK final entregada es `Uvillas-Firebase-debug.apk`. Es una compilación de depuración para instalar y probar directamente. El modo sin conexión y la restauración automática de sesión siguen disponibles.
