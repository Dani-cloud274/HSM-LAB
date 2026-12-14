# HSM-LAB

**Laboratorio local de firma digital con SoftHSM v2, PKCS#11 y OpenSSL.**

HSM-LAB sigue el recorrido de un archivo firmado desde Debian hasta su verificación en Windows. El par RSA se genera dentro de un token de SoftHSM. La clave privada firma el archivo mediante PKCS#11 y el equipo Windows verifica la firma con la clave pública exportada.

La prueba utiliza la misma firma para comprobar el archivo original y una copia modificada. El original se valida y la copia se rechaza. Un script de PowerShell comprueba ambos resultados en una sola ejecución.

**Estado de la demo.** Flujo probado en el laboratorio el 14 de diciembre de 2026, con verificación manual en Debian y Windows y ejecución del script final en Windows.

[Ejecutar la demo en Windows](#ejecutar-la-demo-en-windows) · [Reproducir la firma en Debian](#reproducir-la-firma-en-debian) · [Resultados comprobados](#resultados-comprobados)

## Qué demuestra

- Generación de un par RSA de 2048 bits dentro de un token de SoftHSM y uso de la clave privada mediante PKCS#11.
- Firma de un archivo con SHA-256 y RSA PKCS#1 v1.5.
- Exportación de la clave pública en formato PEM para verificar la firma con OpenSSL desde Windows. La verificación funciona con los archivos del repositorio y no requiere acceso al token.
- Detección de cambios en el documento firmado y comprobación automatizada de los dos casos en PowerShell.

## Arquitectura

```mermaid
flowchart TD
    A["Debian · OpenSC"] -->|"Solicita la firma por PKCS#11"| B["SoftHSM v2 · Clave privada"]
    B -->|"Devuelve la firma"| C["Archivo, firma y clave pública"]
    C --> D["Windows · PowerShell y OpenSSL"]
    D --> E["Original · Verified OK"]
    D --> F["Copia modificada · Verification failure"]
```

| Componente | Función |
| --- | --- |
| Debian 13 en VirtualBox | Aloja el token y genera la firma del archivo. |
| SoftHSM v2.6.1 | Genera y conserva la clave privada en el token de software. |
| OpenSC | Accede al token mediante `pkcs11-tool` para generar las claves, firmar y exportar la parte pública. |
| Windows y OpenSSL | Comprueban la firma con el archivo, la firma y la clave pública. |
| PowerShell | Comprueba el caso válido y el rechazo esperado en una sola ejecución. |

## Resultados comprobados

| Prueba | Resultado observado |
| --- | --- |
| Archivo original en Debian mediante PKCS#11 | `Signature is valid` |
| Copia modificada en Debian mediante PKCS#11 | `Invalid signature` |
| Archivo original en Windows mediante OpenSSL | **`Verified OK`** |
| Copia modificada en Windows mediante OpenSSL | **`Verification failure`** |
| Script `verificar-demo.ps1` en Windows | **`PRUEBA SUPERADA`** |

![Verificación en Windows. El original se acepta y la copia modificada se rechaza](hsm-lab-verificacion-windows.png)

*La captura muestra cómo OpenSSL acepta el original y rechaza el archivo modificado al comprobar ambos con la misma firma y clave pública.*

## Ejecutar la demo en Windows

Abre PowerShell en la carpeta que contiene `verificar-demo.ps1`, `mensaje.txt`, `mensaje-modificado.txt`, `mensaje.sig` y `firma-demo-publica.pem`. La verificación utiliza los archivos de ejemplo y OpenSSL. Puede ejecutarse con la VM apagada.

```powershell
.\verificar-demo.ps1
```

Por defecto, el script usa el OpenSSL incluido en Git para Windows. Puedes indicar otro ejecutable mediante `-OpenSslPath`. Si la política local impide ejecutar el script, puedes hacer las dos comprobaciones sin ejecutar un `.ps1`:

```powershell
$openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
& $openssl dgst -sha256 -verify firma-demo-publica.pem -signature mensaje.sig mensaje.txt
& $openssl dgst -sha256 -verify firma-demo-publica.pem -signature mensaje.sig mensaje-modificado.txt
```

Una firma cubre los bytes exactos del mensaje. Conserva los archivos de ejemplo tal como están, incluidos sus saltos de línea.

## Reproducir la firma en Debian

Entorno probado con Debian 13 en VirtualBox, SoftHSM 2.6.1 y OpenSC. Los pasos presuponen una cuenta local con `sudo` para instalar los paquetes. Los demás comandos se ejecutan como usuario normal.

```bash
sudo apt update
sudo apt install softhsm2 opensc openssl
```

En una VM de laboratorio nueva, configura un almacenamiento de tokens para el usuario y crea el token. Introduce los PIN de administración y de usuario cuando se soliciten.

```bash
install -d -m 700 "$HOME/.config/softhsm2" "$HOME/.local/share/softhsm2/tokens"
printf 'directories.tokendir = %s\nobjectstore.backend = file\n' \
  "$HOME/.local/share/softhsm2/tokens" \
  > "$HOME/.config/softhsm2/softhsm2.conf"
softhsm2-util --init-token --free --label HSM-LAB
```

Genera un par RSA de 2048 bits dentro del token y firma el archivo mediante SHA-256 con RSA y relleno PKCS#1 v1.5. Ejecuta la generación del par una sola vez por token para conservar una referencia inequívoca al ID `01`.

```bash
modulo=/usr/lib/softhsm/libsofthsm2.so
pkcs11-tool --module "$modulo" --token-label HSM-LAB --login --keypairgen \
  --key-type RSA:2048 --usage-sign --id 01 --label firma-demo

mkdir -p "$HOME/hsm-demo"
cd "$HOME/hsm-demo"
printf '%s\n' 'Primera prueba de firma con HSM-LAB' > mensaje.txt
pkcs11-tool --module "$modulo" --token-label HSM-LAB --login --sign --id 01 \
  --mechanism SHA256-RSA-PKCS --input-file mensaje.txt --output-file mensaje.sig

pkcs11-tool --module "$modulo" --token-label HSM-LAB --read-object \
  --type pubkey --id 01 --output-file firma-demo-publica.der
openssl pkey -pubin -inform DER -in firma-demo-publica.der -out firma-demo-publica.pem
cp mensaje.txt mensaje-modificado.txt
printf '%s\n' 'Contenido añadido después de firmar' >> mensaje-modificado.txt
```

Copia a Windows los dos mensajes, la firma y la clave pública PEM. Si generas otro par, copia juntos la nueva firma y su clave pública correspondiente.

## Archivos del repositorio

| Archivo | Contenido |
| --- | --- |
| `verificar-demo.ps1` | Ejecuta y comprueba los dos casos en Windows. |
| `mensaje.txt` y `mensaje-modificado.txt` | Archivo firmado y copia alterada para la prueba de integridad. |
| `mensaje.sig` | Firma binaria separada del archivo original. |
| `firma-demo-publica.pem` | Clave pública de demostración. |
| `hsm-lab-verificacion-windows.png` | Captura de la verificación desde Windows. |
| `.gitattributes` | Evita cambios de saltos de línea en los mensajes y protege la firma binaria al usar Git. |

## Alcance y límites

SoftHSM es un módulo criptográfico implementado en software. El laboratorio valida la firma mediante PKCS#11 y su verificación desde otro sistema. Las garantías físicas de un HSM y el uso en producción quedan fuera del alcance.

La verificación presupone que se conoce y se confía en la clave pública. Los PIN, la clave privada y el directorio de tokens se conservan en el entorno local y quedan fuera de la entrega.

## Memoria técnica

[Consultar la memoria técnica de HSM-LAB (PDF)](docs/HSM-LAB-Memoria-Tecnica.pdf)
