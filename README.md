# Visión AI

**Asistente de voz en español diseñado para facilitar la interacción con el teléfono a personas con baja visión.**

Con Visión AI puedes preguntar la hora o la fecha y escuchar un texto que escribas o pegues en la aplicación. Cada respuesta aparece en pantalla y se reproduce en voz alta.

## Pruébalo con tu voz

Pulsa **Hablar con Visión AI** y di un comando. También puedes activar **«Oye Visión»** para decir la frase y el comando juntos, o decir la frase primero y esperar a que la app te escuche.

| Puedes decir | Qué hace |
| --- | --- |
| «Oye Visión, ¿qué hora es?» | Te dice la hora del dispositivo. |
| «Oye Visión, ¿qué día es hoy?» | Te dice la fecha. |
| «Oye Visión, lee el texto» | Lee el contenido del campo **Texto para leer**. |
| «Oye Visión, ayuda» | Enumera los comandos disponibles. |

La escucha por frase de activación se pausa cuando la aplicación pasa a segundo plano. Puedes desactivar **«Oye Visión»** o pulsar **Detener** desde la pantalla principal.

## Ejecutar en local

Necesitas **Flutter con Dart 3.13.3 o posterior dentro de la serie 3.x**. Para probar los comandos de voz, usa un teléfono con micrófono y concede los permisos que solicite la aplicación.

```bash
git clone https://github.com/yeisonpabon/visionasistente.git
cd visionasistente
flutter pub get
flutter run
```

## Cómo funciona

La app usa `speech_to_text` para transcribir lo que dices, reglas en Dart para reconocer el comando y `flutter_tts` para leer la respuesta. La interfaz incluye etiquetas de accesibilidad en los controles de voz y anuncia los cambios de estado a los lectores de pantalla. [Implementación](lib/main.dart)

## Pruebas

```bash
flutter test
```

La suite comprueba que «Oye Visión» funcione sola o seguida de un comando, y que una palabra parecida como «visionario» no active el asistente. [Pruebas de activación](test/activation_phrase_test.dart)
