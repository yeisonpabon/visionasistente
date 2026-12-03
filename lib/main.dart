import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

String? comandoDespuesDeActivacion(String frase) {
  final normalizada = frase
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll(RegExp(r'[^\w\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final coincidencia = RegExp(r'\boye\s+vision\b').firstMatch(normalizada);

  if (coincidencia == null) return null;
  return normalizada.substring(coincidencia.end).trim();
}

void main() {
  runApp(const VisionAI());
}

class VisionAI extends StatelessWidget {
  const VisionAI({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Visión AI 2.0',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.deepPurple,
      ),
      home: const Asistente(),
    );
  }
}

// ESTADOS DEL ASISTENTE

enum Estado { reposo, escuchando, procesando, hablando }

class Asistente extends StatefulWidget {
  const Asistente({super.key});

  @override
  State<Asistente> createState() => _AsistenteState();
}

class _AsistenteState extends State<Asistente>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final FlutterTts voz = FlutterTts();
  final stt.SpeechToText microfono = stt.SpeechToText();

  final TextEditingController texto = TextEditingController(
    text: 'Bienvenido a Visión AI.',
  );

  late AnimationController animacion;
  late Future<void> vozPreparada;

  Estado estado = Estado.reposo;

  String mensaje = 'Estoy aquí para ayudarte';
  String reconocido = '';
  String respuesta = '';
  String? idioma;

  double intensidad = 0;
  bool disponible = false;
  bool iniciando = false;
  bool comandoProcesado = false;
  bool modoActivacion = false;
  bool esperandoComandoActivado = false;
  bool activacionDetectada = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    animacion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    vozPreparada = configurarVoz();
  }

  void cambiarEstado(Estado nuevo, String informacion) {
    if (!mounted) return;

    setState(() {
      estado = nuevo;
      mensaje = informacion;
    });
  }

  // CONFIGURAR LA VOZ

  Future<void> configurarVoz() async {
    await voz.setLanguage('es-ES');
    await voz.setSpeechRate(0.45);
    await voz.setVolume(1.0);
    await voz.setPitch(1.0);

    voz.setStartHandler(() {
      cambiarEstado(Estado.hablando, 'Hablando contigo...');
    });

    voz.setCompletionHandler(() {
      if (modoActivacion && mounted) {
        cambiarEstado(Estado.reposo, 'Estoy aquí para ayudarte');
        _escuchar(esperandoComando: false);
      } else {
        cambiarEstado(Estado.reposo, 'Estoy aquí para ayudarte');
      }
    });

    voz.setCancelHandler(() {
      if (estado == Estado.hablando) {
        cambiarEstado(Estado.reposo, 'Lectura detenida');
      }
    });

    voz.setErrorHandler((error) {
      cambiarEstado(Estado.reposo, 'No fue posible reproducir la voz');
    });
  }

  // ACTIVAR EL MICRÓFONO

  Future<void> escucharUsuario() async {
    if (iniciando || estado != Estado.reposo) return;

    setState(() => iniciando = true);

    try {
      await vozPreparada;
      await _prepararMicrofono();
      if (!mounted) return;
      if (!disponible) {
        cambiarEstado(Estado.reposo, 'Micrófono no disponible');
        return;
      }
      await _escuchar();
    } catch (error) {
      cambiarEstado(Estado.reposo, 'Revisa los permisos del micrófono');
    } finally {
      if (mounted) {
        setState(() => iniciando = false);
      }
    }
  }

  Future<void> alternarActivacionPorVoz() async {
    if (modoActivacion) {
      setState(() {
        modoActivacion = false;
        activacionDetectada = false;
      });
      await microfono.cancel();
      cambiarEstado(Estado.reposo, 'Activación por voz desactivada');
      return;
    }

    if (iniciando || estado != Estado.reposo) return;

    setState(() {
      iniciando = true;
      modoActivacion = true;
    });

    try {
      await vozPreparada;
      await _prepararMicrofono();
      if (!mounted) return;
      if (!disponible) {
        setState(() => modoActivacion = false);
        cambiarEstado(Estado.reposo, 'Micrófono no disponible');
        return;
      }
      await _escuchar(esperandoComando: false);
    } catch (error) {
      if (mounted) setState(() => modoActivacion = false);
      cambiarEstado(Estado.reposo, 'Revisa los permisos del micrófono');
    } finally {
      if (mounted) setState(() => iniciando = false);
    }
  }

  Future<void> _prepararMicrofono() async {
    if (disponible) return;

    disponible = await microfono.initialize(
      onError: (error) {
        if (!mounted) return;
        if (modoActivacion) {
          setState(() => modoActivacion = false);
        }
        cambiarEstado(Estado.reposo, 'No se pudo reconocer la voz');
      },
      onStatus: (status) {
        if (status != 'done' ||
            !mounted ||
            estado != Estado.escuchando ||
            comandoProcesado) {
          return;
        }

        if (modoActivacion) {
          if (activacionDetectada) {
            activacionDetectada = false;
            _escuchar(esperandoComando: true);
          } else {
            _escuchar(esperandoComando: false);
          }
        } else if (reconocido.trim().isNotEmpty) {
          procesarUnaVez(reconocido);
        } else {
          cambiarEstado(Estado.reposo, 'No escuché ninguna palabra');
        }
      },
    );

    if (!disponible) return;

    final idiomas = await microfono.locales();
    for (final elemento in idiomas) {
      final codigo = elemento.localeId.replaceAll('_', '-').toLowerCase();
      if (codigo.startsWith('es')) {
        idioma = elemento.localeId;
        if (codigo == 'es-co') break;
      }
    }
  }

  Future<void> _escuchar({bool esperandoComando = true}) async {
    if (!mounted || estado == Estado.hablando) return;

    esperandoComandoActivado = esperandoComando;
    activacionDetectada = false;
    setState(() {
      reconocido = '';
      intensidad = 0;
      comandoProcesado = false;
    });

    cambiarEstado(
      Estado.escuchando,
      modoActivacion && !esperandoComando
          ? 'Di «Oye Visión» para activarme'
          : 'Te estoy escuchando...',
    );

    try {
      await microfono.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: idioma,
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
          contextualPhrases: const ['Oye Visión'],
        ),
        onSoundLevelChange: (nivel) {
          if (!mounted) return;
          setState(() {
            intensidad = (nivel.abs() / 20).clamp(0.0, 1.0).toDouble();
          });
        },
        onResult: (resultado) {
          if (!mounted || estado != Estado.escuchando) return;
          setState(() => reconocido = resultado.recognizedWords);

          if (!resultado.finalResult) return;
          if (!modoActivacion || esperandoComandoActivado) {
            procesarUnaVez(reconocido);
            return;
          }

          final comando = comandoDespuesDeActivacion(reconocido);
          if (comando == null) return;
          if (comando.isEmpty) {
            activacionDetectada = true;
            reconocido = '';
            return;
          }
          procesarUnaVez(comando);
        },
      );
    } catch (error) {
      if (modoActivacion && mounted) {
        setState(() => modoActivacion = false);
      }
      cambiarEstado(Estado.reposo, 'No se pudo iniciar el micrófono');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!modoActivacion) return;

    if (state == AppLifecycleState.resumed) {
      _escuchar(esperandoComando: false);
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      microfono.cancel();
      cambiarEstado(Estado.reposo, 'Activación por voz en pausa');
    }
  }

  // EVITAR RESPUESTAS DUPLICADAS

  Future<void> procesarUnaVez(String comando) async {
    if (comandoProcesado || estado != Estado.escuchando) return;

    comandoProcesado = true;

    cambiarEstado(Estado.procesando, 'Procesando tu solicitud...');

    await microfono.stop();

    if (!mounted || estado != Estado.procesando) return;

    await procesarComando(comando);
  }

  // INTERPRETAR LOS COMANDOS DE VOZ

  Future<void> procesarComando(String comando) async {
    String orden = comando.toLowerCase();

    orden = orden
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');

    String resultado;

    if (orden.contains('hola')) {
      resultado = 'Hola, soy Visión AI. ¿En qué puedo ayudarte?';
    } else if (orden.contains('hora')) {
      final ahora = DateTime.now();

      resultado =
          'Son las ${ahora.hour} horas '
          'y ${ahora.minute} minutos.';
    } else if (orden.contains('fecha') || orden.contains('que dia')) {
      final ahora = DateTime.now();

      const meses = [
        'enero',
        'febrero',
        'marzo',
        'abril',
        'mayo',
        'junio',
        'julio',
        'agosto',
        'septiembre',
        'octubre',
        'noviembre',
        'diciembre',
      ];

      resultado =
          'Hoy es ${ahora.day} de '
          '${meses[ahora.month - 1]} '
          'del año ${ahora.year}.';
    } else if (orden.contains('quien eres')) {
      resultado =
          'Soy Visión AI, un asistente diseñado '
          'para facilitar la accesibilidad visual.';
    } else if (orden.contains('lee') || orden.contains('leer')) {
      resultado = texto.text.trim().isEmpty
          ? 'No hay ningún texto para leer.'
          : texto.text;
    } else if (orden.contains('gracias')) {
      resultado = 'Con mucho gusto. Estoy aquí para ayudarte.';
    } else if (orden.contains('ayuda')) {
      resultado =
          'Puedes preguntarme la hora, la fecha, '
          'quién soy, pedirme que lea un texto o decir '
          '«Oye Visión» para activarme.';
    } else {
      resultado =
          'Escuché: $comando. '
          'Todavía no tengo una respuesta programada '
          'para esa solicitud.';
    }

    await hablar(resultado);
  }

  // REPRODUCIR LA RESPUESTA

  Future<void> hablar(String contenido) async {
    if (contenido.trim().isEmpty) return;

    await vozPreparada;

    if (!mounted) return;

    setState(() {
      respuesta = contenido;
    });

    cambiarEstado(Estado.hablando, 'Hablando contigo...');

    try {
      await voz.speak(contenido);
    } catch (error) {
      cambiarEstado(Estado.reposo, 'Error al reproducir la voz');
    }
  }

  // DETENER EL ASISTENTE

  Future<void> detener() async {
    comandoProcesado = true;
    modoActivacion = false;
    activacionDetectada = false;

    cambiarEstado(Estado.reposo, 'Estoy aquí para ayudarte');

    await microfono.cancel();
    await voz.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    animacion.dispose();
    texto.dispose();
    microfono.cancel();
    voz.stop();
    super.dispose();
  }

  // INTERFAZ GRÁFICA

  @override
  Widget build(BuildContext context) {
    final ocupado = estado != Estado.reposo || iniciando;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,

        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.4),
            radius: 1.2,
            colors: [Color(0xFF202650), Color(0xFF080B19)],
          ),
        ),

        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(25),

            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 550),

                child: Column(
                  children: [
                    const SizedBox(height: 15),

                    const Text(
                      'VISIÓN AI',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 6,
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'ASISTENTE DE ACCESIBILIDAD',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        letterSpacing: 3,
                      ),
                    ),

                    // ESFERA INTELIGENTE
                    ExcludeSemantics(
                      child: AnimatedBuilder(
                        animation: animacion,
                        builder: (context, child) {
                          return CustomPaint(
                            size: const Size(280, 280),
                            painter: EsferaPainter(
                              animacion.value,
                              estado,
                              intensidad,
                            ),
                          );
                        },
                      ),
                    ),

                    Semantics(
                      liveRegion: true,
                      child: Text(
                        mensaje,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // TEXTO RECONOCIDO
                    if (reconocido.isNotEmpty)
                      tarjeta('Tú dijiste', reconocido, Icons.person),

                    // RESPUESTA DEL ASISTENTE
                    if (respuesta.isNotEmpty)
                      tarjeta('Visión AI', respuesta, Icons.auto_awesome),

                    const SizedBox(height: 20),

                    // ACTIVACIÓN POR PALABRA CLAVE
                    Semantics(
                      label: modoActivacion
                          ? 'Desactivar la palabra Oye Visión'
                          : 'Activar la palabra Oye Visión',
                      child: OutlinedButton.icon(
                        onPressed: iniciando ? null : alternarActivacionPorVoz,
                        icon: Icon(
                          modoActivacion
                              ? Icons.hearing_disabled
                              : Icons.hearing,
                        ),
                        label: Text(
                          modoActivacion
                              ? 'Desactivar «Oye Visión»'
                              : 'Activar «Oye Visión»',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 55),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    // BOTÓN DEL MICRÓFONO
                    Semantics(
                      label: 'Activar reconocimiento de voz',
                      child: ElevatedButton.icon(
                        onPressed: ocupado ? null : escucharUsuario,

                        icon: const Icon(Icons.mic, size: 32),

                        label: const Text('Hablar con Visión AI'),

                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5945C5),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 65),
                          textStyle: const TextStyle(fontSize: 19),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    // BOTÓN DETENER
                    OutlinedButton.icon(
                      onPressed: detener,
                      icon: const Icon(Icons.stop_circle),
                      label: const Text('Detener'),

                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 55),
                      ),
                    ),

                    const SizedBox(height: 25),

                    // LECTOR DE TEXTO
                    TextField(
                      controller: texto,
                      maxLines: 3,
                      style: const TextStyle(fontSize: 18),

                      decoration: InputDecoration(
                        labelText: 'Texto para leer',
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.07),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    OutlinedButton.icon(
                      onPressed: ocupado ? null : () => hablar(texto.text),

                      icon: const Icon(Icons.volume_up),
                      label: const Text('Leer texto'),

                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 55),
                      ),
                    ),

                    const SizedBox(height: 25),

                    const Text(
                      'TECNOLOGÍA SIN BARRERAS',
                      style: TextStyle(
                        color: Colors.white60,
                        letterSpacing: 2,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget tarjeta(String titulo, String contenido, IconData icono) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: Colors.cyanAccent),
              const SizedBox(width: 10),
              Text(
                titulo,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.cyanAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(contenido, style: const TextStyle(fontSize: 18)),
        ],
      ),
    );
  }
}

// MOTOR GRÁFICO DE LA ESFERA

class EsferaPainter extends CustomPainter {
  final double tiempo;
  final Estado estado;
  final double intensidad;

  EsferaPainter(this.tiempo, this.estado, this.intensidad);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(size.width / 2, size.height / 2);

    final t = tiempo * 2 * math.pi;

    double amplitud;
    double tono;

    switch (estado) {
      case Estado.escuchando:
        amplitud = 10 + intensidad * 12;
        tono = 195;
        break;

      case Estado.procesando:
        amplitud = 12;
        tono = 275;
        break;

      case Estado.hablando:
        amplitud = 18;
        tono = 165;
        break;

      case Estado.reposo:
        amplitud = 4;
        tono = 235;
        break;
    }

    final radio = size.shortestSide * 0.27 + amplitud * math.sin(t * 5);

    final colorBase = HSVColor.fromAHSV(1, tono, 0.8, 1).toColor();

    // RESPLANDOR

    final brillo = Paint()
      ..shader =
          RadialGradient(
            colors: [
              colorBase.withOpacity(0.45),
              colorBase.withOpacity(0.12),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: centro, radius: size.shortestSide / 2),
          );

    canvas.drawCircle(centro, size.shortestSide / 2, brillo);

    // NÚCLEO

    final nucleo = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withOpacity(0.4),
          colorBase.withOpacity(0.3),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: centro, radius: radio));

    canvas.drawCircle(centro, radio, nucleo);

    // ONDAS LUMINOSAS

    for (int i = 0; i < 28; i++) {
      final path = Path();

      final color = HSVColor.fromAHSV(
        0.6,
        (tono + i * 3 + 20 * math.sin(t)) % 360,
        0.85,
        1,
      ).toColor();

      final pincel = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);

      for (int j = 0; j <= 180; j++) {
        final angulo = j / 180 * 2 * math.pi;

        final onda =
            radio +
            i * 0.65 +
            amplitud * math.sin(angulo * 3 + t * 2 + i * 0.2) +
            5 * math.cos(angulo * 5 - t * 3);

        final x = centro.dx + onda * math.cos(angulo);

        final y = centro.dy + onda * math.sin(angulo);

        if (j == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      path.close();
      canvas.drawPath(path, pincel);
    }
  }

  @override
  bool shouldRepaint(covariant EsferaPainter oldDelegate) {
    return oldDelegate.tiempo != tiempo ||
        oldDelegate.estado != estado ||
        oldDelegate.intensidad != intensidad;
  }
}
