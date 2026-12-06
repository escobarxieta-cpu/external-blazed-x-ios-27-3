# Configurar KeyAuth para External Blazed X

La app valida claves de licencia con la **Client API** de KeyAuth. No requiere un backend propio ni una Seller API Key/owner secret. El Owner ID y el nombre de aplicación se consideran identificadores públicos; nunca agregues secretos de propietario a una app distribuida.

## Valores que debes editar

Abre `ThreeOneOSFive/helpers/KeyAuthLicense.swift` si necesitas cambiar los valores en `KeyAuthConfiguration`. El nombre de aplicación y Owner ID ya están cargados con los datos compartidos para este proyecto.

- `applicationName`: el nombre exacto de la aplicación que registraste en KeyAuth.
- `ownerID`: el Owner ID de esa aplicación.
- `applicationVersion`: la versión que espera tu configuración de KeyAuth. Usa una versión permitida/actual según el panel.

La versión configurada es `1.0`, según lo confirmado por el propietario. No pongas aquí tu *owner secret*, token vendedor ni una clave privada.

## Cómo funciona

1. La pantalla de acceso (en español) aparece antes de la selección de idioma, muestra el encabezado y los colores de la app, y el botón con icono de libro pega la clave que copiaste.
2. La app inicializa una sesión KeyAuth y después valida la clave de licencia.
3. Al validar correctamente, guarda la clave en el Llavero de iOS con acceso limitado a este dispositivo.
4. En aperturas posteriores vuelve a validar con KeyAuth. Si la licencia ya no es válida o no hay conexión, no permite entrar con una autorización guardada sin verificar.
5. En **Configuración → Estado de licencia** se muestra la expiración y los días restantes cuando KeyAuth devuelve la fecha de vencimiento.

De acuerdo con KeyAuth, el primer uso de una licencia sin usar registra un usuario para esa licencia. Revisa las opciones de licencia y autenticación en tu panel antes de entregar claves. La integración usa POST HTTPS a la Client API 1.3.

## Diagnóstico de `KeyAuth_Invalid`

Se probó el endpoint de inicialización con versión `1.0`, Owner ID `OTVqN4DP7i` y el nombre configurado, sin enviar ninguna clave de licencia. KeyAuth devolvió `KeyAuth_Invalid`. El cliente de ejemplo de KeyAuth interpreta esa respuesta como que la aplicación no existe. Esto ocurre antes de comprobar la clave, así que no es un rechazo de la licencia ni una discrepancia de versión. Confirma en el dashboard el nombre exacto de la aplicación y que ese nombre esté asociado a ese Owner ID. La versión no reconocida se reporta aparte como `invalidver`.

## Compilar

El workflow `.github/workflows/build.yml` compila el target `SupportPatch` para simulador y dispositivo, y crea un IPA sin firma. La compilación no autentica una licencia de KeyAuth; prueba una clave real solo después de confirmar nombre de aplicación y Owner ID en el dashboard. Para distribución, el IPA también necesita firma iOS.
