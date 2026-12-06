# Configurar KeyAuth para External Blazed X

La app valida claves de licencia con la **Client API** de KeyAuth. No requiere un backend propio ni una Seller API Key/owner secret. El Owner ID y el nombre de aplicación se consideran identificadores públicos; nunca agregues secretos de propietario a una app distribuida.

## Valores que debes editar

Abre `ThreeOneOSFive/helpers/KeyAuthLicense.swift` si necesitas cambiar los valores en `KeyAuthConfiguration`. El nombre de aplicación y Owner ID ya están cargados con los datos compartidos para este proyecto.

- `applicationName`: el nombre exacto de la aplicación que registraste en KeyAuth.
- `ownerID`: el Owner ID de esa aplicación.
- `applicationVersion`: la versión que espera tu configuración de KeyAuth. Usa una versión permitida/actual según el panel.

La versión quedó como `1.0` porque no se proporcionó otra. Confirma que coincida con la versión/configuración de tu aplicación KeyAuth y ajústala si es necesario. No pongas aquí tu *owner secret*, token vendedor ni una clave privada.

## Cómo funciona

1. La pantalla de acceso muestra el encabezado y los colores de la app. El botón con icono de libro pega la clave que copiaste.
2. La app inicializa una sesión KeyAuth y después valida la clave de licencia.
3. Al validar correctamente, guarda la clave en el Llavero de iOS con acceso limitado a este dispositivo.
4. En aperturas posteriores vuelve a validar con KeyAuth. Si la licencia ya no es válida o no hay conexión, no permite entrar con una autorización guardada sin verificar.
5. En **Configuración → Estado de licencia** se muestra la expiración y los días restantes cuando KeyAuth devuelve la fecha de vencimiento.

De acuerdo con KeyAuth, el primer uso de una licencia sin usar registra un usuario para esa licencia. Revisa las opciones de licencia y autenticación en tu panel antes de entregar claves. La integración utiliza las rutas HTTPS de la Client API documentadas por KeyAuth.

## Compilar

Abre `ThreeOneOSFive.xcodeproj` en Xcode, configura el perfil de firma iOS y compila el target `SupportPatch`. Esta copia fue preparada en un entorno Linux, así que no se pudo ejecutar una compilación de Xcode/iOS aquí. Antes de distribuir, confirma en Xcode que los valores de KeyAuth sean correctos y prueba con una clave de prueba.
